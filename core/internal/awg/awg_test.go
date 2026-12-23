package awg_test

import (
	"context"
	"crypto/ecdh"
	"crypto/rand"
	"encoding/base64"
	"encoding/hex"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/netip"
	"net/url"
	"strings"
	"sync"
	"testing"
	"time"

	"golang.org/x/net/dns/dnsmessage"

	"github.com/amnezia-vpn/amneziawg-go/conn"
	"github.com/amnezia-vpn/amneziawg-go/device"
	box "github.com/sagernet/sing-box"
	"github.com/sagernet/sing-box/option"
	sjson "github.com/sagernet/sing/common/json"

	"github.com/ProAnima/nearspan/core/engine"
	"github.com/ProAnima/nearspan/core/internal/awg/netstack"
)

type keyPair struct{ priv, pub []byte }

func newKeys(t *testing.T) keyPair {
	k, err := ecdh.X25519().GenerateKey(rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	return keyPair{priv: k.Bytes(), pub: k.PublicKey().Bytes()}
}

const obfuscation = "jc=4\njmin=20\njmax=60\ns1=15\ns2=18\nh1=1234567\nh2=2345678\nh3=3456789\nh4=4567890\n"

// startServer runs an AmneziaWG peer on loopback UDP with an HTTP server on
// its tunnel address 10.66.0.1, and returns its UDP port.
func startServer(t *testing.T, server, client keyPair) uint16 {
	return startServerWith(t, server, client, false)
}

// startServerWith: with resolver, the peer also answers DNS on 1.1.1.1:53
// inside the tunnel, every name with 10.66.0.1.
func startServerWith(t *testing.T, server, client keyPair, resolver bool) uint16 {
	locals := []netip.Addr{netip.MustParseAddr("10.66.0.1")}
	if resolver {
		locals = append(locals, netip.MustParseAddr("1.1.1.1"))
	}
	tunDev, tnet, err := netstack.CreateNetTUN(locals, nil, 1420)
	if err != nil {
		t.Fatal(err)
	}
	if resolver {
		pc, err := tnet.ListenUDPAddrPort(netip.MustParseAddrPort("1.1.1.1:53"))
		if err != nil {
			t.Fatal(err)
		}
		t.Cleanup(func() { _ = pc.Close() })
		go answerEverythingWith(pc, [4]byte{10, 66, 0, 1})
	}
	// Not NewDefaultBind: on Windows that one takes the "port unreachable" of
	// an answer to a socket the client has closed for a failed read, and the
	// server receives nothing from then on. Go turns those reports off for its
	// own sockets, and on Linux both binds are the same.
	dev := device.NewDevice(tunDev, conn.NewStdNetBind(), device.NewLogger(device.LogLevelError, "server: "))
	t.Cleanup(dev.Close)
	conf := fmt.Sprintf("private_key=%s\nlisten_port=0\n%spublic_key=%s\nallowed_ip=10.66.0.2/32\n",
		hex.EncodeToString(server.priv), obfuscation, hex.EncodeToString(client.pub))
	if err := dev.IpcSet(conf); err != nil {
		t.Fatal(err)
	}
	if err := dev.Up(); err != nil {
		t.Fatal(err)
	}
	state, err := dev.IpcGet()
	if err != nil {
		t.Fatal(err)
	}
	var port uint16
	for _, line := range strings.Split(state, "\n") {
		if v, ok := strings.CutPrefix(line, "listen_port="); ok {
			fmt.Sscan(v, &port)
		}
	}
	ln, err := tnet.ListenTCPAddrPort(netip.MustParseAddrPort("10.66.0.1:80"))
	if err != nil {
		t.Fatal(err)
	}
	srv := &http.Server{Handler: http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = io.WriteString(w, "hello through amneziawg")
	})}
	go func() { _ = srv.Serve(ln) }()
	t.Cleanup(func() { _ = srv.Close() })
	return port
}

// answerEverythingWith answers every A question with addr, every other
// with no records.
func answerEverythingWith(pc net.PacketConn, addr [4]byte) {
	buf := make([]byte, 1500)
	for {
		n, from, err := pc.ReadFrom(buf)
		if err != nil {
			return
		}
		var p dnsmessage.Parser
		h, err := p.Start(buf[:n])
		if err != nil {
			continue
		}
		q, err := p.Question()
		if err != nil {
			continue
		}
		b := dnsmessage.NewBuilder(nil, dnsmessage.Header{ID: h.ID, Response: true, Authoritative: true})
		_ = b.StartQuestions()
		_ = b.Question(q)
		_ = b.StartAnswers()
		if q.Type == dnsmessage.TypeA {
			_ = b.AResource(dnsmessage.ResourceHeader{Name: q.Name, Class: dnsmessage.ClassINET, TTL: 60},
				dnsmessage.AResource{A: addr})
		}
		if out, err := b.Finish(); err == nil {
			_, _ = pc.WriteTo(out, from)
		}
	}
}

func freePort(t *testing.T) int {
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer ln.Close()
	return ln.Addr().(*net.TCPAddr).Port
}

// startClient runs sing-box with an amneziawg outbound behind a local
// HTTP proxy and returns the proxy's URL.
func startClient(t *testing.T, client, server keyPair, serverPort uint16, h1 string) string {
	proxy, _ := startEngine(t, client, server, serverPort, h1)
	return proxy
}

// startEngine is startClient that also returns how to stop that sing-box.
func startEngine(t *testing.T, client, server keyPair, serverPort uint16, h1 string) (string, func()) {
	s := startBox(t, client, server, serverPort, h1, "")
	return s.proxy, s.stop
}

// singBox is a running sing-box with an amneziawg outbound "awg".
type singBox struct {
	*box.Box
	proxy string
	stop  func()
}

// networkChanged is what sing-box does when the network changes, and when the
// computer goes to sleep and wakes up.
func (s singBox) networkChanged() { s.Network().ResetNetwork(context.Background()) }

// startBox runs one; route is added to the "route" of its config.
func startBox(t *testing.T, client, server keyPair, serverPort uint16, h1, route string) singBox {
	proxyPort := freePort(t)
	config := fmt.Sprintf(`{
	  "log": {"level": "error"},
	  "inbounds": [{"type": "mixed", "tag": "in", "listen": "127.0.0.1", "listen_port": %d}],
	  "outbounds": [
	    {"type": "amneziawg", "tag": "awg", "server": "127.0.0.1", "server_port": %d,
	     "address": ["10.66.0.2/32"], "private_key": %q, "peer_public_key": %q,
	     "amnezia": {"jc": 4, "jmin": 20, "jmax": 60, "s1": 15, "s2": 18,
	                 "h1": %q, "h2": "2345678", "h3": "3456789", "h4": "4567890"}},
	    {"type": "direct", "tag": "direct"}
	  ],
	  "route": {"final": "awg"%s}
	}`, proxyPort, serverPort, base64.StdEncoding.EncodeToString(client.priv), base64.StdEncoding.EncodeToString(server.pub), h1, route)
	ctx, cancel := context.WithCancel(engine.Context(context.Background()))
	t.Cleanup(cancel)
	opts, err := sjson.UnmarshalExtendedContext[option.Options](ctx, []byte(config))
	if err != nil {
		t.Fatal(err)
	}
	instance, err := box.New(box.Options{Context: ctx, Options: opts})
	if err != nil {
		t.Fatal(err)
	}
	if err := instance.Start(); err != nil {
		t.Fatal(err)
	}
	stop := sync.OnceFunc(func() { _ = instance.Close(); cancel() })
	t.Cleanup(stop)
	return singBox{Box: instance, proxy: fmt.Sprintf("http://127.0.0.1:%d", proxyPort), stop: stop}
}

func get(proxy string, timeout time.Duration) (string, error) {
	return getURL(proxy, "http://10.66.0.1/", timeout)
}

func getURL(proxy, target string, timeout time.Duration) (string, error) {
	u, _ := url.Parse(proxy)
	client := &http.Client{Timeout: timeout, Transport: &http.Transport{Proxy: http.ProxyURL(u)}}
	resp, err := client.Get(target)
	if err != nil {
		return "", err
	}
	defer resp.Body.Close()
	body, err := io.ReadAll(resp.Body)
	return string(body), err
}

func TestAmneziaWGCarriesTraffic(t *testing.T) {
	server, client := newKeys(t), newKeys(t)
	port := startServer(t, server, client)
	proxy := startClient(t, client, server, port, "1234567")
	var body string
	var err error
	for range 20 {
		if body, err = get(proxy, 3*time.Second); err == nil {
			break
		}
		time.Sleep(250 * time.Millisecond)
	}
	if err != nil || body != "hello through amneziawg" {
		t.Fatalf("through the tunnel: %q %v", body, err)
	}
}

// With another header the server does not recognise the handshake: the
// obfuscation really applies (plain WireGuard would not reach it either).
func TestAmneziaWGWrongObfuscationGetsNowhere(t *testing.T) {
	server, client := newKeys(t), newKeys(t)
	port := startServer(t, server, client)
	proxy := startClient(t, client, server, port, "7654321")
	if body, err := get(proxy, 4*time.Second); err == nil {
		t.Fatalf("a mismatched H1 must not get through, got %q", body)
	}
}

// A destination given by name is resolved through the tunnel itself, as
// the server of any other route resolves it: the name below exists only for
// the resolver inside the tunnel, and sing-box's own DNS never hears of it.
// (Through sing-box's DNS the lookup went out over the route in use, so a
// check of this route failed whenever that other route did.)
func TestAmneziaWGResolvesNamesThroughItsTunnel(t *testing.T) {
	server, client := newKeys(t), newKeys(t)
	port := startServerWith(t, server, client, true)
	proxy := startClient(t, client, server, port, "1234567")
	var body string
	var err error
	for range 20 {
		if body, err = getURL(proxy, "http://only-inside.nearspan.test/", 3*time.Second); err == nil {
			break
		}
		time.Sleep(250 * time.Millisecond)
	}
	if err != nil || body != "hello through amneziawg" {
		t.Fatalf("a name through the tunnel: %q %v", body, err)
	}
}

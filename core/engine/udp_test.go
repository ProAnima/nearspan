package engine

import (
	"bufio"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/sagernet/sing-box/adapter"
	C "github.com/sagernet/sing-box/constant"
	"github.com/sagernet/sing/common/buf"
	M "github.com/sagernet/sing/common/metadata"

	"github.com/ProAnima/nearspan/core/internal/fakeproxy"
)

// appUDP stands for one UDP "connection" of an application as the VPN
// adapter hands it to sing-box's router (tun.Inbound.NewPacketConnectionEx):
// the packets the application sends, the ones written back to it, and the
// refusal the adapter turns into an ICMP "port unreachable" - which is what
// makes a browser give QUIC up at once and use TCP (HandshakeFailure is
// sing-tun's UDPBackWriter.HandshakeFailure in the real adapter).
type appUDP struct {
	dest    M.Socksaddr
	send    chan []byte
	got     chan []byte
	refused chan error
	closed  chan struct{}

	mu       sync.Mutex
	deadline time.Time
	once     sync.Once
}

func newAppUDP(dest M.Socksaddr) *appUDP {
	return &appUDP{dest: dest, send: make(chan []byte, 8), got: make(chan []byte, 8), refused: make(chan error, 1),
		closed: make(chan struct{})}
}

func (c *appUDP) ReadPacket(buffer *buf.Buffer) (M.Socksaddr, error) {
	c.mu.Lock()
	deadline := c.deadline
	c.mu.Unlock()
	var timeout <-chan time.Time
	if !deadline.IsZero() {
		timer := time.NewTimer(time.Until(deadline))
		defer timer.Stop()
		timeout = timer.C
	}
	select {
	case data := <-c.send:
		_, err := buffer.Write(data)
		return c.dest, err
	case <-timeout:
		return M.Socksaddr{}, os.ErrDeadlineExceeded
	case <-c.closed:
		return M.Socksaddr{}, net.ErrClosed
	}
}

func (c *appUDP) WritePacket(buffer *buf.Buffer, _ M.Socksaddr) error {
	defer buffer.Release()
	select {
	case c.got <- append([]byte(nil), buffer.Bytes()...):
	default:
	}
	return nil
}

func (c *appUDP) Close() error {
	c.once.Do(func() { close(c.closed) })
	return nil
}

func (c *appUDP) LocalAddr() net.Addr {
	return &net.UDPAddr{IP: net.IPv4(172, 29, 214, 2), Port: 50000}
}

func (c *appUDP) SetDeadline(t time.Time) error { return c.SetReadDeadline(t) }

func (c *appUDP) SetReadDeadline(t time.Time) error {
	c.mu.Lock()
	c.deadline = t
	c.mu.Unlock()
	return nil
}

func (c *appUDP) SetWriteDeadline(time.Time) error { return nil }

func (c *appUDP) HandshakeFailure(err error) error {
	select {
	case c.refused <- err:
	default:
	}
	return nil
}

func (c *appUDP) HandshakeSuccess() error { return nil }

// udpOutcome is what became of an application's UDP.
type udpOutcome struct {
	// Answered: the datagram went out and its answer came back.
	Answered bool
	// Refused: sing-box told the adapter to refuse (ICMP unreachable).
	Refused bool
	// After is how long that took (the whole wait when neither happened).
	After time.Duration
	Err   error
}

// sendUDP has an application send one datagram to host:port through the
// engine's routing, exactly as the VPN adapter would hand it over, and waits
// up to wait for what becomes of it.
func sendUDP(t *testing.T, e *Engine, host string, port int, wait time.Duration) udpOutcome {
	t.Helper()
	dest := M.ParseSocksaddrHostPort(host, uint16(port))
	conn := newAppUDP(dest)
	defer conn.Close()
	// A DNS-shaped payload: the responder flips its "response" bit.
	conn.send <- []byte{0x12, 0x34, 0x01, 0x00, 0, 1, 0, 0, 0, 0, 0, 0}
	started := time.Now()
	metadata := adapter.InboundContext{
		Inbound: "tun-in", InboundType: C.TypeTun,
		Source:      M.ParseSocksaddrHostPort("172.29.214.2", 50000),
		Destination: dest,
	}
	e.box.Router().RoutePacketConnectionEx(context.Background(), conn, metadata, nil)
	select {
	case data := <-conn.got:
		return udpOutcome{Answered: len(data) > 2 && data[2]&0x80 != 0, After: time.Since(started)}
	case err := <-conn.refused:
		return udpOutcome{Refused: true, After: time.Since(started), Err: err}
	case <-time.After(wait):
		return udpOutcome{After: time.Since(started)}
	}
}

// udpRig is an engine whose "proxy" selector holds one outbound of every
// kind a bought proxy comes as, each a loopback fake, and a UDP responder
// that stands for a site ("site.test").
type udpRig struct {
	e                             *Engine
	http, noUDP, dropUDP, withUDP *fakeproxy.Proxy
	sitePort, inPort              int
}

func newUDPRig(t *testing.T) *udpRig {
	t.Helper()
	siteAddr, stopSite, err := fakeproxy.NewUDPResponder()
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(stopSite)
	_, sitePortText, _ := net.SplitHostPort(siteAddr)
	var sitePort int
	_, _ = fmt.Sscan(sitePortText, &sitePort)
	// "site.test" is the UDP responder; anything else is where it says.
	toSite := func(target string) string {
		if strings.HasPrefix(target, "site.test:") {
			return siteAddr
		}
		return target
	}
	mk := func(newProxy func(fakeproxy.Options) (*fakeproxy.Proxy, error), mode fakeproxy.UDPMode) *fakeproxy.Proxy {
		p, err := newProxy(fakeproxy.Options{UDP: mode, Redirect: toSite})
		if err != nil {
			t.Fatal(err)
		}
		t.Cleanup(p.Close)
		return p
	}
	r := &udpRig{
		http:     mk(fakeproxy.NewHTTP, 0),
		noUDP:    mk(fakeproxy.NewSOCKS5, fakeproxy.UDPRefuse),
		dropUDP:  mk(fakeproxy.NewSOCKS5, fakeproxy.UDPDrop),
		withUDP:  mk(fakeproxy.NewSOCKS5, fakeproxy.UDPRelay),
		sitePort: sitePort,
		inPort:   freePort(t),
	}
	socks := func(tag string, p *fakeproxy.Proxy, extra map[string]any) map[string]any {
		ob := map[string]any{"type": "socks", "tag": tag, "server": "127.0.0.1", "server_port": p.Port(), "version": "5"}
		for k, v := range extra {
			ob[k] = v
		}
		return ob
	}
	config, _ := json.Marshal(map[string]any{
		"log":      map[string]any{"level": "error"},
		"inbounds": []any{map[string]any{"type": "mixed", "tag": "in", "listen": "127.0.0.1", "listen_port": r.inPort}},
		"outbounds": []any{
			map[string]any{"type": "selector", "tag": "proxy", "default": "http", "interrupt_exist_connections": false,
				"outbounds": []string{"http", "socks-no-udp", "socks-no-udp-tcp", "socks-drop-udp", "socks-udp", "direct"}},
			map[string]any{"type": "http", "tag": "http", "server": "127.0.0.1", "server_port": r.http.Port()},
			socks("socks-no-udp", r.noUDP, nil),
			socks("socks-no-udp-tcp", r.noUDP, map[string]any{"network": "tcp"}),
			socks("socks-drop-udp", r.dropUDP, nil),
			socks("socks-udp", r.withUDP, nil),
			map[string]any{"type": "direct", "tag": "direct"},
		},
		"route": map[string]any{"rules": []any{map[string]any{"action": "sniff"}}, "final": "proxy"},
	})
	e, err := Start(context.Background(), config, []string{"https://probe.invalid/"}, nil)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = e.Close() })
	r.e = e
	return r
}

// What sing-box 1.14 does with an application's UDP when the route in use
// cannot carry it. This is the ground the design stands on (configgen marks
// a TCP-only SOCKS proxy "network": "tcp"), so it is pinned here:
//
//   - an "http" outbound says it carries TCP only, and the router refuses
//     the UDP at once, before anything is sent to the proxy;
//   - a "socks" outbound says it carries UDP whatever its server does. One
//     whose server refuses UDP ASSOCIATE is refused too, but only after a
//     connection and a sign-in to the proxy for every datagram; one whose
//     server accepts the association and carries nothing is never refused:
//     the application waits;
//   - a "socks" outbound marked "network": "tcp" behaves like "http".
//
// The selector reports the network of the route it is on, so all of it
// follows a switch of route with no rule to change.
func TestUDPThroughARouteThatCannotCarryIt(t *testing.T) {
	r := newUDPRig(t)
	const quick = 2 * time.Second

	if err := r.e.Switch("http"); err != nil {
		t.Fatal(err)
	}
	got := sendUDP(t, r.e, "site.test", r.sitePort, quick)
	if !got.Refused || got.After > time.Second || r.http.Sessions() != 0 {
		t.Fatalf("an HTTP proxy: UDP is refused at once, the proxy never hears of it: %+v, %d sessions", got, r.http.Sessions())
	}

	if err := r.e.Switch("socks-no-udp"); err != nil {
		t.Fatal(err)
	}
	got = sendUDP(t, r.e, "site.test", r.sitePort, quick)
	if !got.Refused || r.noUDP.Sessions() != 1 {
		t.Fatalf("SOCKS5 that refuses UDP ASSOCIATE: refused after asking the proxy: %+v, %d sessions", got, r.noUDP.Sessions())
	}

	if err := r.e.Switch("socks-drop-udp"); err != nil {
		t.Fatal(err)
	}
	got = sendUDP(t, r.e, "site.test", r.sitePort, 1500*time.Millisecond)
	if got.Refused || got.Answered {
		t.Fatalf("SOCKS5 that accepts the association and drops the packets: the application is left waiting: %+v", got)
	}

	if err := r.e.Switch("socks-no-udp-tcp"); err != nil {
		t.Fatal(err)
	}
	before := r.noUDP.Sessions()
	got = sendUDP(t, r.e, "site.test", r.sitePort, quick)
	if !got.Refused || got.After > time.Second || r.noUDP.Sessions() != before {
		t.Fatalf(`SOCKS5 marked "network": "tcp": refused at once, the proxy never hears of it: %+v`, got)
	}
}

// When the route changes to one that carries UDP, UDP works again - and
// back - while a TCP connection opened before the switches stays up.
func TestUDPFollowsTheActiveRoute(t *testing.T) {
	r := newUDPRig(t)
	const quick = 2 * time.Second

	// A TCP connection through the HTTP proxy, kept open across the switches.
	echo, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer echo.Close()
	go func() {
		for {
			c, err := echo.Accept()
			if err != nil {
				return
			}
			go func() {
				defer c.Close()
				b := make([]byte, 64)
				for {
					n, err := c.Read(b)
					if err != nil {
						return
					}
					_, _ = c.Write(b[:n])
				}
			}()
		}
	}()
	// An application's TCP connection (through the local inbound, as the
	// adapter's would be routed), opened while the HTTP proxy is in use.
	tcp, err := net.DialTimeout("tcp", fmt.Sprintf("127.0.0.1:%d", r.inPort), 2*time.Second)
	if err != nil {
		t.Fatal(err)
	}
	_, _ = fmt.Fprintf(tcp, "CONNECT %s HTTP/1.1\r\nHost: %s\r\n\r\n", echo.Addr(), echo.Addr())
	reader := bufio.NewReader(tcp)
	if resp, err := http.ReadResponse(reader, nil); err != nil || resp.StatusCode != http.StatusOK {
		t.Fatalf("the TCP connection through the HTTP proxy: %v %v", resp, err)
	}
	defer tcp.Close()
	ping := func(stage string) {
		t.Helper()
		_ = tcp.SetDeadline(time.Now().Add(2 * time.Second))
		if _, err := tcp.Write([]byte("ping")); err != nil {
			t.Fatalf("%s: the TCP connection must stay up: %v", stage, err)
		}
		b := make([]byte, 4)
		if _, err := io.ReadFull(reader, b); err != nil || string(b) != "ping" {
			t.Fatalf("%s: the TCP connection must stay up: %q %v", stage, b, err)
		}
	}
	ping("at the start")
	if asked := r.http.Asked(); len(asked) != 1 || asked[0] != echo.Addr().String() {
		t.Fatalf("it went through the HTTP proxy: %v", asked)
	}

	if err := r.e.Switch("socks-no-udp-tcp"); err != nil {
		t.Fatal(err)
	}
	if got := sendUDP(t, r.e, "site.test", r.sitePort, quick); !got.Refused {
		t.Fatalf("a TCP-only route is active: UDP is refused: %+v", got)
	}
	ping("after a TCP-only route")

	if err := r.e.Switch("socks-udp"); err != nil {
		t.Fatal(err)
	}
	if got := sendUDP(t, r.e, "site.test", r.sitePort, quick); !got.Answered || r.withUDP.Datagrams() != 1 {
		t.Fatalf("a route that carries UDP is active: UDP gets through it: %+v, %d datagrams", got, r.withUDP.Datagrams())
	}
	ping("after a route with UDP")

	if err := r.e.Switch("http"); err != nil {
		t.Fatal(err)
	}
	if got := sendUDP(t, r.e, "site.test", r.sitePort, quick); !got.Refused {
		t.Fatalf("back on a TCP-only route: UDP is refused again: %+v", got)
	}
	ping("after switching back")
}

package engine

import (
	"context"
	"encoding/json"
	"fmt"
	"net"
	"strings"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/internal/fakeproxy"
)

// probeAt points the UDP probes at a loopback responder for one test.
func probeAt(t *testing.T) {
	t.Helper()
	addr, stop, err := fakeproxy.NewUDPResponder()
	if err != nil {
		t.Fatal(err)
	}
	prev := udpProbeTargets
	udpProbeTargets = []string{addr}
	t.Cleanup(func() {
		udpProbeTargets = prev
		stop()
	})
}

func fakeSOCKS(t *testing.T, opts fakeproxy.Options) *fakeproxy.Proxy {
	t.Helper()
	p, err := fakeproxy.NewSOCKS5(opts)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(p.Close)
	return p
}

func socksOutbound(p *fakeproxy.Proxy, username, password string) map[string]any {
	ob := map[string]any{"type": "socks", "server": "127.0.0.1", "server_port": p.Port(), "version": "5"}
	if username != "" {
		ob["username"], ob["password"] = username, password
	}
	return ob
}

// A SOCKS5 proxy that is being added is asked about UDP: an association
// and one small question through its relay. A server that carries UDP says
// yes; one that refuses the association, or accepts it and carries nothing,
// says no; one that cannot be reached leaves it unknown.
func TestProbeSOCKSUDP(t *testing.T) {
	probeAt(t)
	ctx := context.Background()
	const login, password = "buyer", `p@ss:w/ord "#%&?' ё`

	withUDP := fakeSOCKS(t, fakeproxy.Options{Username: login, Password: password})
	if carries, known := ProbeSOCKSUDP(ctx, nil, socksOutbound(withUDP, login, password)); !carries || !known {
		t.Fatalf("a server with a UDP relay: carries=%v known=%v", carries, known)
	}
	if withUDP.Datagrams() == 0 {
		t.Fatal("the answer came through the relay")
	}

	refuses := fakeSOCKS(t, fakeproxy.Options{UDP: fakeproxy.UDPRefuse})
	started := time.Now()
	if carries, known := ProbeSOCKSUDP(ctx, nil, socksOutbound(refuses, "", "")); carries || !known {
		t.Fatalf("a server that refuses UDP ASSOCIATE: carries=%v known=%v", carries, known)
	}
	if took := time.Since(started); took > time.Second {
		t.Fatalf("a refusal is an answer, not a wait: %s", took)
	}

	drops := fakeSOCKS(t, fakeproxy.Options{UDP: fakeproxy.UDPDrop})
	started = time.Now()
	if carries, known := ProbeSOCKSUDP(ctx, nil, socksOutbound(drops, "", "")); carries || !known {
		t.Fatalf("a server that accepts the association and carries nothing: carries=%v known=%v", carries, known)
	}
	if took := time.Since(started); took > udpProbeTimeout+time.Second {
		t.Fatalf("the wait for an answer is short: %s", took)
	}

	// A wrong password: the proxy was reached and gave no UDP.
	if carries, known := ProbeSOCKSUDP(ctx, nil, socksOutbound(withUDP, login, "wrong")); carries || !known {
		t.Fatalf("a refused sign-in: carries=%v known=%v", carries, known)
	}

	gone := fakeSOCKS(t, fakeproxy.Options{})
	port := gone.Port()
	gone.Close()
	dead := map[string]any{"type": "socks", "server": "127.0.0.1", "server_port": port, "version": "5"}
	if carries, known := ProbeSOCKSUDP(ctx, nil, dead); carries || known {
		t.Fatalf("a proxy that cannot be reached says nothing: carries=%v known=%v", carries, known)
	}
	if carries, known := ProbeSOCKSUDP(ctx, nil, map[string]any{"type": "socks", "server": "", "server_port": 0}); carries || known {
		t.Fatalf("no address, nothing asked: carries=%v known=%v", carries, known)
	}
}

// ownProxy is a stored own route for a loopback fake.
func ownProxy(id, label string, outbound map[string]any, udp string) contract.ExtraRoute {
	data, _ := json.Marshal(outbound)
	return contract.ExtraRoute{ID: id, Label: label, Outbound: data, UDP: udp}
}

// generated starts the engine on the config the app really generates for a
// device with no relay and the given own routes, with a loopback inbound in
// place of the VPN adapter (which needs administrator rights).
func generated(t *testing.T, routes ...contract.ExtraRoute) *Engine {
	t.Helper()
	local := contract.DefaultLocalSettings()
	local.ExtraRoutes = routes
	data, err := configgen.Build(configgen.Input{
		Server: contract.Effective(nil, local, "pc"), Local: local, Platform: configgen.Windows,
		StateDir: t.TempDir(), LogLevel: "error",
	})
	if err != nil {
		t.Fatal(err)
	}
	var cfg map[string]any
	if err := json.Unmarshal(data, &cfg); err != nil {
		t.Fatal(err)
	}
	cfg["inbounds"] = []any{map[string]any{"type": "mixed", "tag": "in", "listen": "127.0.0.1", "listen_port": freePort(t)}}
	data, _ = json.Marshal(cfg)
	e, err := Start(context.Background(), data, []string{"https://probe.invalid/"}, nil)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = e.Close() })
	return e
}

// A probe tells a proxy that refuses UDP from one that only stayed silent:
// "Check the exit" stores "no" for the first and nothing for the second.
func TestAskSOCKSUDPTellsARefusalFromSilence(t *testing.T) {
	probeAt(t)
	ctx := context.Background()
	for name, c := range map[string]struct {
		opts fakeproxy.Options
		want UDPAnswer
	}{
		"carries":           {fakeproxy.Options{}, UDPCarries},
		"refuses":           {fakeproxy.Options{UDP: fakeproxy.UDPRefuse}, UDPRefused},
		"takes, then drops": {fakeproxy.Options{UDP: fakeproxy.UDPDrop}, UDPSilent},
	} {
		p := fakeSOCKS(t, c.opts)
		if got := AskSOCKSUDP(ctx, nil, socksOutbound(p, "", "")); got != c.want {
			t.Fatalf("%s: %s, want %s", name, got, c.want)
		}
	}
	gone := fakeSOCKS(t, fakeproxy.Options{})
	dead := socksOutbound(gone, "", "")
	gone.Close()
	if got := AskSOCKSUDP(ctx, nil, dead); got != UDPUnreached {
		t.Fatalf("a proxy that cannot be reached: %s", got)
	}
}

// The config the app generates, run for real, with bought proxies as the
// only routes: while the route in use carries TCP only (an HTTP proxy, a
// SOCKS5 proxy found to carry no UDP) an application's UDP is refused at
// once; on a SOCKS5 proxy known to carry UDP, or not asked yet (stored by
// 0.1.14), it gets through; and each switch of route changes that with
// nothing restarted.
func TestGeneratedConfigRefusesUDPOnATCPOnlyRoute(t *testing.T) {
	siteAddr, stopSite, err := fakeproxy.NewUDPResponder()
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(stopSite)
	_, portText, _ := net.SplitHostPort(siteAddr)
	var sitePort int
	_, _ = fmt.Sscan(portText, &sitePort)
	toSite := func(target string) string {
		if strings.HasPrefix(target, "site.test:") {
			return siteAddr
		}
		return target
	}
	httpProxy, err := fakeproxy.NewHTTP(fakeproxy.Options{Redirect: toSite})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(httpProxy.Close)
	noUDP := fakeSOCKS(t, fakeproxy.Options{Redirect: toSite})
	withUDP := fakeSOCKS(t, fakeproxy.Options{Redirect: toSite})
	unknown := fakeSOCKS(t, fakeproxy.Options{Redirect: toSite})

	const viaHTTP, viaNoUDP, viaUDP, viaUnknown = "u-00000000a1", "u-00000000a2", "u-00000000a3", "u-00000000a4"
	e := generated(t,
		ownProxy(viaHTTP, "HTTP", map[string]any{"type": "http", "server": "127.0.0.1", "server_port": httpProxy.Port()}, ""),
		ownProxy(viaNoUDP, "SOCKS5, found to carry no UDP", socksOutbound(noUDP, "", ""), contract.UDPNo),
		ownProxy(viaUDP, "SOCKS5 with UDP", socksOutbound(withUDP, "", ""), contract.UDPYes),
		ownProxy(viaUnknown, "SOCKS5, not asked yet", socksOutbound(unknown, "", ""), ""),
	)
	if e.Selected() != viaHTTP {
		t.Fatalf("the first own route is the one in use: %q", e.Selected())
	}
	const quick = 2 * time.Second
	got := sendUDP(t, e, "site.test", sitePort, quick)
	if !got.Refused || got.After > time.Second {
		t.Fatalf("on an HTTP proxy UDP is refused at once: %+v", got)
	}
	if err := e.Switch(viaNoUDP); err != nil {
		t.Fatal(err)
	}
	got = sendUDP(t, e, "site.test", sitePort, quick)
	if !got.Refused || got.After > time.Second || noUDP.Sessions() != 0 {
		t.Fatalf("on a SOCKS5 proxy found to carry no UDP it is refused at once, unasked: %+v, %d sessions", got, noUDP.Sessions())
	}
	if err := e.Switch(viaUDP); err != nil {
		t.Fatal(err)
	}
	if got = sendUDP(t, e, "site.test", sitePort, quick); !got.Answered || withUDP.Datagrams() != 1 {
		t.Fatalf("on a SOCKS5 proxy that carries UDP it gets through: %+v, %d datagrams", got, withUDP.Datagrams())
	}
	if err := e.Switch(viaUnknown); err != nil {
		t.Fatal(err)
	}
	if got = sendUDP(t, e, "site.test", sitePort, quick); !got.Answered || unknown.Datagrams() != 1 {
		t.Fatalf("on a SOCKS5 proxy not asked yet it gets through, as in 0.1.14: %+v, %d datagrams", got, unknown.Datagrams())
	}
	if err := e.Switch(viaHTTP); err != nil {
		t.Fatal(err)
	}
	if got = sendUDP(t, e, "site.test", sitePort, quick); !got.Refused {
		t.Fatalf("back on the HTTP proxy it is refused again: %+v", got)
	}

	// "Check the exit" asks the proxy the same question past the VPN, through
	// an outbound of the running engine - whatever the config limits it to.
	probeAt(t)
	ctx := context.Background()
	if got := AskSOCKSUDP(ctx, e.Dialer(configgen.TagDirect), socksOutbound(noUDP, "", "")); got != UDPCarries {
		t.Fatalf("the proxy marked TCP-only turns out to carry UDP: %s", got)
	}
	if e.Dialer(configgen.TagDirect) == nil || e.Dialer("u-0000000000") != nil {
		t.Fatal("an outbound of the config is a dialer; a missing one is nil")
	}
}

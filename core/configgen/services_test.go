package configgen

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"net/url"
	"slices"
	"strings"
	"sync"
	"testing"
	"time"

	box "github.com/sagernet/sing-box"
	"github.com/sagernet/sing-box/include"
	"github.com/sagernet/sing-box/option"
	sjson "github.com/sagernet/sing/common/json"

	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/internal/awg"
	"github.com/ProAnima/nearspan/core/internal/publicdns"
)

const (
	boughtProxy = "u-00000000b1"
	localProxy  = "u-00000000b2"
)

// servicesSet is an own set given the bought proxy, ahead of a relay's set
// that sends all of .com directly.
const servicesSet = "own.services-0a1b2c"

// servicesInput is the usual input plus a bought proxy kept for chosen
// services, an own set and two rules sent through it.
func servicesInput(t *testing.T, p Platform) Input {
	in := input(t, p)
	in.Local.ExtraRoutes = []contract.ExtraRoute{
		{ID: boughtProxy, Label: "US home", Link: "http://user:pass@gate.example.net:7000", Services: true},
	}
	in.Local.OwnRuleSets = []contract.OwnRuleSet{
		{ID: servicesSet, Name: "Services", Action: contract.ActionProxy, Domains: []string{"example.com"}},
	}
	in.Local.RuleSetRoutes = map[string]string{servicesSet: boughtProxy}
	in.Server.RuleSets = append(in.Server.RuleSets, contract.RuleSet{
		ID: "com-direct", Label: "Direct .com", Action: contract.ActionDirect, DefaultEnabled: true,
		DomainSuffixes: []string{"com"},
	})
	in.Local.Rules = append(in.Local.Rules,
		contract.LocalRule{Kind: contract.KindDomain, Value: "ai.example.com", Action: contract.ActionProxy, Route: boughtProxy},
		contract.LocalRule{Kind: contract.KindApp, Value: "Antigravity.exe", Action: contract.ActionProxy, Route: boughtProxy},
	)
	in.Server = contract.Effective(in.Server, in.Local, "pc")
	return in
}

func outboundByTag(t *testing.T, cfg map[string]any, tag string) map[string]any {
	t.Helper()
	for _, o := range cfg["outbounds"].([]any) {
		if ob := o.(map[string]any); ob["tag"] == tag {
			return ob
		}
	}
	return nil
}

// A route kept for chosen services is an outbound of its own, reached
// through the VPN's route, and is in neither the failover ladder nor the
// private network's ways out.
func TestServiceRouteStaysOutOfTheLadder(t *testing.T) {
	for _, p := range []Platform{Windows, Android} {
		data, err := Build(servicesInput(t, p))
		if err != nil {
			t.Fatal(err)
		}
		singBoxAccepts(t, data)
		cfg := decode(t, data)
		ob := outboundByTag(t, cfg, boughtProxy)
		if ob == nil || ob["type"] != "http" || ob["detour"] != TagProxy {
			t.Fatalf("%s: the bought proxy is dialed through the VPN: %v", p, ob)
		}
		if _, has := ob["domain_resolver"]; has {
			t.Fatalf("%s: the VPN's server resolves the proxy's name, not this device: %v", p, ob)
		}
		for _, group := range []string{TagProxy, TagMeshPath} {
			if g := outboundByTag(t, cfg, group); g != nil && slices.Contains(listOf(g["outbounds"]), boughtProxy) {
				t.Fatalf("%s: %s must not hold a route kept for services: %v", p, group, g["outbounds"])
			}
		}
	}
}

// Rules and rule sets that name a route go to that route's outbound, with
// UDP refused first for a plain proxy (QUIC falls back to TCP at once).
func TestRulesBoundToARoute(t *testing.T) {
	data, err := Build(servicesInput(t, Windows))
	if err != nil {
		t.Fatal(err)
	}
	rules := routeRules(t, decode(t, data))
	find := func(key, value string, udp bool) int {
		return slices.IndexFunc(rules, func(r map[string]any) bool {
			return slices.Contains(listOf(r[key]), value) && (r["network"] == "udp") == udp
		})
	}
	for _, c := range []struct{ key, value string }{
		{"domain_suffix", "ai.example.com"}, {"process_name", "Antigravity.exe"}, {"domain_suffix", "example.com"},
	} {
		reject, route := find(c.key, c.value, true), find(c.key, c.value, false)
		if reject < 0 || route < 0 || reject > route {
			t.Fatalf("%s: UDP is refused before the route rule: %d, %d", c.value, reject, route)
		}
		if rules[reject]["action"] != "reject" || rules[route]["outbound"] != boughtProxy {
			t.Fatalf("%s: %v / %v", c.value, rules[reject], rules[route])
		}
	}
	// The own set comes before the relay's: example.com follows the own set.
	if own, com := find("domain_suffix", "example.com", false), find("domain_suffix", "com", false); own < 0 || com < 0 || own > com {
		t.Fatalf("example.com must match the own set first: %d, %d", own, com)
	}
	// And is resolved through the VPN although .com is resolved directly.
	text, _ := json.Marshal(decode(t, data)["dns"].(map[string]any)["rules"])
	remote, direct := strings.Index(string(text), `"server":"dns-remote"`), strings.Index(string(text), `"server":"dns-direct"`)
	if remote < 0 || direct < 0 || remote > direct || !strings.Contains(string(text)[:direct], "example.com") {
		t.Fatalf("example.com resolves through the VPN, ahead of the direct zones: %s", text)
	}
}

// A route that is not a plain proxy carries UDP: nothing is refused.
func TestRuleBoundToAVPNRouteKeepsUDP(t *testing.T) {
	in := input(t, Windows)
	in.Local.Rules = []contract.LocalRule{
		{Kind: contract.KindDomain, Value: "example.org", Action: contract.ActionProxy, Route: "hy2-main"},
	}
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	var seen []map[string]any
	for _, r := range routeRules(t, decode(t, data)) {
		if slices.Contains(listOf(r["domain_suffix"]), "example.org") {
			seen = append(seen, r)
		}
	}
	if len(seen) != 1 || seen[0]["outbound"] != "hy2-main" {
		t.Fatalf("one rule, to the relay's own route: %v", seen)
	}
}

// A rule that names a route which is gone is an ordinary "through the VPN"
// rule: stored settings never stop the VPN from starting.
func TestRuleBoundToAGoneRoute(t *testing.T) {
	in := servicesInput(t, Windows)
	in.Local.ExtraRoutes = nil
	data, err := Build(in)
	if err != nil {
		t.Fatalf("a binding to a route that is gone must not fail the build: %v", err)
	}
	singBoxAccepts(t, data)
	for _, r := range routeRules(t, decode(t, data)) {
		if r["outbound"] == boughtProxy {
			t.Fatalf("no rule may point at a missing outbound: %v", r)
		}
		if slices.Contains(listOf(r["domain_suffix"]), "ai.example.com") && r["outbound"] != TagProxy {
			t.Fatalf("the rule falls back to the VPN: %v", r)
		}
	}
}

// Reached straight from this device when the user says so, and always when
// the proxy is on this computer or the local network.
func TestServiceRouteReachedDirectly(t *testing.T) {
	in := servicesInput(t, Windows)
	in.Local.ExtraRoutes[0].Direct = true
	in.Local.ExtraRoutes = append(in.Local.ExtraRoutes,
		contract.ExtraRoute{ID: localProxy, Label: "Local", Link: "socks5://127.0.0.1:1080", Services: true})
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	cfg := decode(t, data)
	for _, id := range []string{boughtProxy, localProxy} {
		ob := outboundByTag(t, cfg, id)
		if _, chained := ob["detour"]; ob == nil || chained || ob["domain_resolver"] != TagDNSDirect {
			t.Fatalf("%s is dialed directly, its name resolved here: %v", id, ob)
		}
	}
}

// The private-network-only config has no rules, so no use for such routes
// (and no "proxy" selector for them to be dialed through).
func TestMeshOnlyLeavesServiceRoutesOut(t *testing.T) {
	data, err := BuildMesh(servicesInput(t, Windows))
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	if ob := outboundByTag(t, decode(t, data), boughtProxy); ob != nil {
		t.Fatalf("no service routes in the mesh-only config: %v", ob)
	}
}

// connectProxy is an HTTP proxy that remembers what it was asked to reach
// and sends everything to one local address.
type connectProxy struct {
	server *httptest.Server
	to     func(target string) string
	mu     sync.Mutex
	seen   []string
}

func newConnectProxy(t *testing.T, to func(target string) string) *connectProxy {
	p := &connectProxy{to: to}
	p.server = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodConnect {
			http.Error(w, "CONNECT only", http.StatusMethodNotAllowed)
			return
		}
		p.mu.Lock()
		p.seen = append(p.seen, r.Host)
		p.mu.Unlock()
		up, err := net.DialTimeout("tcp", p.to(r.Host), 3*time.Second)
		if err != nil {
			http.Error(w, err.Error(), http.StatusBadGateway)
			return
		}
		defer up.Close()
		down, _, err := w.(http.Hijacker).Hijack()
		if err != nil {
			return
		}
		defer down.Close()
		_, _ = io.WriteString(down, "HTTP/1.1 200 Connection established\r\n\r\n")
		go func() { _, _ = io.Copy(up, down) }()
		_, _ = io.Copy(down, up)
	}))
	t.Cleanup(p.server.Close)
	return p
}

func (p *connectProxy) port() int { return p.server.Listener.Addr().(*net.TCPAddr).Port }

func (p *connectProxy) asked() []string {
	p.mu.Lock()
	defer p.mu.Unlock()
	return append([]string(nil), p.seen...)
}

// The generated routing, run for real (a local inbound in place of the
// tunnel, local proxies in place of the servers): a site of the own set
// leaves through the bought proxy, which is itself reached through the
// VPN's route; everything else leaves through the VPN's route alone; and
// with "direct" the VPN's route never hears of the bought proxy.
func TestBoundTrafficLeavesThroughItsRoute(t *testing.T) {
	site := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.WriteString(w, "host="+r.Host)
	}))
	t.Cleanup(site.Close)
	siteAddr := site.Listener.Addr().String()

	bought := newConnectProxy(t, func(string) string { return siteAddr })
	boughtAddr := bought.server.Listener.Addr().String()
	// The VPN's server: it resolves the bought proxy's name (here, to the
	// local stand-in) and reaches every other site itself.
	const boughtName = "gate.example.net"
	vpn := newConnectProxy(t, func(target string) string {
		if strings.HasPrefix(target, boughtName+":") {
			return boughtAddr
		}
		return siteAddr
	})

	run := func(direct bool) (get func(host string) string, stop func()) {
		in := servicesInput(t, Windows)
		in.Local.ExtraRoutes[0].Link = fmt.Sprintf("http://user:pass@%s:%d", boughtName, bought.port())
		if direct {
			in.Local.ExtraRoutes[0].Link = fmt.Sprintf("http://user:pass@127.0.0.1:%d", bought.port())
		}
		in.LogLevel = "error"
		data, err := Build(in)
		if err != nil {
			t.Fatal(err)
		}
		cfg := decode(t, data)
		l, err := net.Listen("tcp", "127.0.0.1:0")
		if err != nil {
			t.Fatal(err)
		}
		inPort := l.Addr().(*net.TCPAddr).Port
		_ = l.Close()
		cfg["inbounds"] = []any{map[string]any{"type": "mixed", "tag": "in", "listen": "127.0.0.1", "listen_port": inPort}}
		outs := cfg["outbounds"].([]any)
		for i, o := range outs {
			// Every route of the relay is the local stand-in for the VPN.
			if ob := o.(map[string]any); ob["type"] == "vless" || ob["type"] == "hysteria2" || ob["type"] == "trojan" {
				outs[i] = map[string]any{"type": "http", "tag": ob["tag"], "server": "127.0.0.1", "server_port": vpn.port()}
			}
		}
		raw, _ := json.Marshal(cfg)

		registry := include.OutboundRegistry()
		awg.Register(registry)
		servers := include.DNSTransportRegistry()
		publicdns.Register(servers)
		ctx, cancel := context.WithCancel(box.Context(context.Background(), include.InboundRegistry(), registry,
			include.EndpointRegistry(), servers, include.ServiceRegistry(), include.CertificateProviderRegistry()))
		opts, err := sjson.UnmarshalExtendedContext[option.Options](ctx, raw)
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
		proxyURL, _ := url.Parse(fmt.Sprintf("http://127.0.0.1:%d", inPort))
		client := &http.Client{Timeout: 10 * time.Second, Transport: &http.Transport{
			Proxy: http.ProxyURL(proxyURL), DisableKeepAlives: true,
		}}
		get = func(host string) string {
			t.Helper()
			resp, err := client.Get("http://" + host + "/")
			if err != nil {
				t.Fatalf("%s: %v", host, err)
			}
			defer resp.Body.Close()
			body, _ := io.ReadAll(resp.Body)
			return string(body)
		}
		return get, func() { _ = instance.Close(); cancel() }
	}

	get, stop := run(false)
	if got := get("app.example.com"); got != "host=app.example.com" {
		t.Fatalf("through the bought proxy: %q", got)
	}
	if got := bought.asked(); len(got) != 1 || got[0] != "app.example.com:80" {
		t.Fatalf("the bought proxy carries the set: %v", got)
	}
	if got := vpn.asked(); len(got) != 1 || got[0] != fmt.Sprintf("%s:%d", boughtName, bought.port()) {
		t.Fatalf("the VPN's route carries the way to the bought proxy, by its name: %v", got)
	}
	if got := get("example.org"); got != "host=example.org" {
		t.Fatalf("through the VPN: %q", got)
	}
	if got := bought.asked(); len(got) != 1 {
		t.Fatalf("the bought proxy carries nothing but what is bound to it: %v", got)
	}
	if got := vpn.asked(); len(got) != 2 || got[1] != "example.org:80" {
		t.Fatalf("everything else leaves through the VPN's route: %v", got)
	}
	stop()

	get, stop = run(true)
	defer stop()
	before := len(vpn.asked())
	if got := get("api.example.com"); got != "host=api.example.com" {
		t.Fatalf("through a proxy on this computer: %q", got)
	}
	if got := bought.asked(); len(got) != 2 || got[1] != "api.example.com:80" {
		t.Fatalf("the local proxy carries the set: %v", got)
	}
	if len(vpn.asked()) != before {
		t.Fatalf("a proxy on this computer is not reached through the VPN: %v", vpn.asked())
	}
}

// listOf reads a JSON list of strings; anything else is an empty list.
func listOf(v any) []string {
	items, _ := v.([]any)
	out := make([]string, 0, len(items))
	for _, i := range items {
		out = append(out, fmt.Sprint(i))
	}
	return out
}

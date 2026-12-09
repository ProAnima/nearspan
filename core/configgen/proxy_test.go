package configgen

import (
	"slices"
	"testing"

	"github.com/ProAnima/nearspan/core/contract"
)

const (
	proxyHTTP     = "u-00000000c1"
	proxyUnknown  = "u-00000000c2"
	proxyNoUDP    = "u-00000000c3"
	proxyWithUDP  = "u-00000000c4"
	proxyOverTCP  = "u-00000000c5"
	proxyStoredOb = "u-00000000c6"
)

// boughtProxies are plain proxies as the settings hold them: an HTTP one
// and SOCKS5 ones with every answer about UDP.
func boughtProxies() []contract.ExtraRoute {
	return []contract.ExtraRoute{
		{ID: proxyHTTP, Label: "HTTP", Link: "http://user:pass@gate.example.net:7000"},
		{ID: proxyUnknown, Label: "SOCKS5, not asked yet", Link: "socks5://user:pass@gate.example.net:7001"},
		{ID: proxyNoUDP, Label: "SOCKS5, no UDP", Link: "socks5://gate.example.net:7002", UDP: contract.UDPNo},
		{ID: proxyWithUDP, Label: "SOCKS5 with UDP", Link: "socks5://gate.example.net:7003", UDP: contract.UDPYes},
		{ID: proxyOverTCP, Label: "SOCKS5, UDP over TCP",
			Outbound: []byte(`{"type":"socks","server":"gate.example.net","server_port":7004,"version":"5","udp_over_tcp":true}`)},
		// A stored outbound cannot say for itself what it carries.
		{ID: proxyStoredOb, Label: "SOCKS5 from a config",
			Outbound: []byte(`{"type":"socks","server":"gate.example.net","server_port":7005,"version":"5","network":"udp"}`)},
	}
}

// proxiesOnly is a device with no relay whose only routes are bought
// proxies, with or without a private network of its own.
func proxiesOnly(t *testing.T, p Platform, network *contract.Network) Input {
	local := contract.DefaultLocalSettings()
	local.ExtraRoutes = boughtProxies()
	local.Network = network
	return Input{Server: contract.Effective(nil, local, "pc"), Local: local, Platform: p, StateDir: t.TempDir()}
}

// A route that carries TCP only says so to sing-box, which then refuses an
// application's UDP at once while that route is the one in use: an HTTP
// proxy by its type, a SOCKS5 proxy by "network": "tcp" - when a probe found
// that its server carries no UDP. One not asked yet (stored by 0.1.14) keeps
// UDP, as it had then.
func TestProxyRoutesSayWhetherTheyCarryUDP(t *testing.T) {
	for _, p := range []Platform{Windows, Android} {
		data, err := Build(proxiesOnly(t, p, nil))
		if err != nil {
			t.Fatal(err)
		}
		singBoxAccepts(t, data)
		cfg := decode(t, data)
		for tag, want := range map[string]any{
			proxyHTTP: nil, proxyUnknown: nil, proxyNoUDP: "tcp", proxyWithUDP: nil, proxyOverTCP: nil, proxyStoredOb: nil,
		} {
			ob := outboundByTag(t, cfg, tag)
			if ob == nil || ob["network"] != want {
				t.Fatalf("%s %s: network %v, want %v", p, tag, ob["network"], want)
			}
		}
		if ob := outboundByTag(t, cfg, proxyHTTP); ob["type"] != "http" || ob["username"] != "user" {
			t.Fatalf("%s: the HTTP proxy: %v", p, ob["type"])
		}
		// All of them are rungs of the ladder, the first the default.
		selector := outboundByTag(t, cfg, TagProxy)
		if got := listOf(selector["outbounds"]); len(got) != 7 || got[0] != proxyHTTP || got[6] != TagDirect ||
			selector["default"] != proxyHTTP || selector["interrupt_exist_connections"] != false {
			t.Fatalf("%s: the ladder: %v", p, selector)
		}
		// Names resolve over HTTPS through the route in use: TCP, so a route
		// with no UDP still has DNS.
		for _, s := range cfg["dns"].(map[string]any)["servers"].([]any) {
			server := s.(map[string]any)
			if server["tag"] == TagDNSRemote && (server["type"] != "https" || server["detour"] != TagProxy) {
				t.Fatalf("%s: the VPN's resolver: %v", p, server)
			}
		}
	}
}

// The private network does not go to its server through a route that
// carries TCP only: its packets between devices are UDP, and a bought proxy
// in front would take its traffic away from a route that carries both, or
// from the direct path.
func TestMeshPathLeavesTCPOnlyRoutesOut(t *testing.T) {
	ways := func(data []byte) []string {
		return listOf(outboundByTag(t, decode(t, data), TagMeshPath)["outbounds"])
	}

	// The private network is part of the VPN's config on Android and a
	// config of its own on Windows.
	builds := map[string]func(Input) ([]byte, error){
		"the VPN on Android": func(in Input) ([]byte, error) {
			in.Platform = Android
			return Build(in)
		},
		"the private network alone": BuildMesh,
	}

	// Next to a relay's routes, with the proxies put first by the user.
	in := input(t, Windows)
	in.Local.ExtraRoutes = boughtProxies()
	in.Local.RouteOrder = []string{proxyHTTP, proxyUnknown, proxyWithUDP, proxyNoUDP}
	in.Server = contract.Effective(in.Server, in.Local, "pc")
	ladder := in.Local.LadderIDs(in.Server)
	if ladder[0] != proxyHTTP || ladder[1] != proxyUnknown {
		t.Fatalf("the user's order puts the proxies first: %v", ladder)
	}
	for name, build := range builds {
		data, err := build(in)
		if err != nil {
			t.Fatal(err)
		}
		singBoxAccepts(t, data)
		got := ways(data)
		for _, id := range []string{proxyHTTP, proxyNoUDP} {
			if slices.Contains(got, id) {
				t.Fatalf("%s: a TCP-only route among the private network's ways: %v", name, got)
			}
		}
		if got[0] != proxyUnknown || got[1] != proxyWithUDP || !slices.Contains(got, proxyOverTCP) ||
			!slices.Contains(got, proxyStoredOb) || !slices.Contains(got, "vless-main") || got[len(got)-1] != TagDirect {
			t.Fatalf("%s: routes that carry UDP stay, in the user's order, direct last: %v", name, got)
		}
		// The ladder itself is untouched.
		if name != "the private network alone" {
			if rungs := listOf(outboundByTag(t, decode(t, data), TagProxy)["outbounds"]); rungs[0] != proxyHTTP || rungs[1] != proxyUnknown {
				t.Fatalf("the failover ladder keeps the proxies: %v", rungs)
			}
		}
	}

	// A device with no relay, its own network and only TCP proxies: direct.
	own := &contract.Network{Kind: contract.NetworkHeadscale, ControlURL: "https://hs.example.net", BaseDomain: "own.internal"}
	alone := proxiesOnly(t, Windows, own)
	alone.Local.ExtraRoutes = []contract.ExtraRoute{alone.Local.ExtraRoutes[0], alone.Local.ExtraRoutes[2]}
	alone.Server = contract.Effective(nil, alone.Local, "pc")
	for name, build := range builds {
		data, err := build(alone)
		if err != nil {
			t.Fatal(err)
		}
		singBoxAccepts(t, data)
		if got := ways(data); len(got) != 1 || got[0] != TagDirect {
			t.Fatalf("%s: with TCP-only routes alone the private network goes directly: %v", name, got)
		}
	}
}

// A rule bound to a proxy refuses UDP first only when that proxy carries
// none: a SOCKS5 proxy known to carry UDP gets the UDP too.
func TestRuleBoundToAProxyRefusesUDPOnlyWhenItCarriesNone(t *testing.T) {
	in := input(t, Windows)
	routes := boughtProxies()
	for i := range routes {
		routes[i].Services = true
	}
	in.Local.ExtraRoutes = routes
	in.Local.Rules = []contract.LocalRule{
		{Kind: contract.KindDomain, Value: "one.example.org", Action: contract.ActionProxy, Route: proxyHTTP},
		{Kind: contract.KindDomain, Value: "two.example.org", Action: contract.ActionProxy, Route: proxyUnknown},
		{Kind: contract.KindDomain, Value: "three.example.org", Action: contract.ActionProxy, Route: proxyNoUDP},
		{Kind: contract.KindDomain, Value: "four.example.org", Action: contract.ActionProxy, Route: proxyWithUDP},
		{Kind: contract.KindDomain, Value: "five.example.org", Action: contract.ActionProxy, Route: proxyOverTCP},
	}
	in.Server = contract.Effective(in.Server, in.Local, "pc")
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	rules := routeRules(t, decode(t, data))
	for domain, want := range map[string]struct {
		route  string
		reject bool
	}{
		"one.example.org": {proxyHTTP, true}, "two.example.org": {proxyUnknown, false}, "three.example.org": {proxyNoUDP, true},
		"four.example.org": {proxyWithUDP, false}, "five.example.org": {proxyOverTCP, false},
	} {
		var seen []map[string]any
		for _, r := range rules {
			if slices.Contains(listOf(r["domain_suffix"]), domain) {
				seen = append(seen, r)
			}
		}
		last := seen[len(seen)-1]
		if last["outbound"] != want.route {
			t.Fatalf("%s goes to %v", domain, last["outbound"])
		}
		rejected := len(seen) == 2 && seen[0]["network"] == "udp" && seen[0]["action"] == "reject"
		if rejected != want.reject || len(seen) > 2 {
			t.Fatalf("%s: UDP refused first: %v, want %v (%v)", domain, rejected, want.reject, seen)
		}
	}
}

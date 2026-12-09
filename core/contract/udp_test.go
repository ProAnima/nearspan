package contract

import "testing"

// What is known about UDP through an own route is "yes", "no" or nothing;
// only "no" makes a SOCKS5 proxy TCP-only. Nothing known (a proxy stored by
// 0.1.14, before proxies were asked) keeps the UDP it had then.
func TestExtraRouteUDP(t *testing.T) {
	route := func(link, udp string) ExtraRoute {
		return ExtraRoute{ID: "u-00000000aa", Label: "Proxy", Link: link, UDP: udp}
	}
	for udp, valid := range map[string]bool{"": true, UDPYes: true, UDPNo: true, "maybe": false, "YES": false} {
		local := DefaultLocalSettings()
		local.ExtraRoutes = []ExtraRoute{route("socks5://gate.example.net:1080", udp)}
		if err := local.Validate(Effective(nil, local, "pc")); (err == nil) != valid {
			t.Fatalf("udp %q: %v", udp, err)
		}
	}
	for _, c := range []struct {
		link, udp string
		tcpOnly   bool
	}{
		{"socks5://gate.example.net:1080", "", false},
		{"socks5://gate.example.net:1080", UDPNo, true},
		{"socks5://gate.example.net:1080", UDPYes, false},
		{"http://gate.example.net:8080", UDPYes, true},
		{"trojan://pass@example.com:443?sni=example.com", "", false},
	} {
		r := route(c.link, c.udp)
		parsed, err := r.Route()
		if err != nil {
			t.Fatal(err)
		}
		if r.TCPOnly(parsed.Outbound) != c.tcpOnly {
			t.Fatalf("%s, udp %q: TCP-only %v", c.link, c.udp, !c.tcpOnly)
		}
	}
}

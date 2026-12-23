package preflight

import (
	"net/netip"
	"strings"
	"testing"
)

func TestFind(t *testing.T) {
	at := func(list ...string) (out []netip.Prefix) {
		for _, a := range list {
			out = append(out, netip.MustParsePrefix(a))
		}
		return out
	}
	lan := adapter{name: "vmbr0", mtu: 1500, addresses: at("192.168.1.10/24", "fe80::1/64"), wayOut: true}
	for _, c := range []struct {
		name     string
		adapters []adapter
		want     string // code, with "!" when it blocks
	}{
		{"an ordinary server", []adapter{lan}, ""},
		{"joined already", []adapter{lan, {name: "nearspan-mesh", mtu: 1280, addresses: at("100.64.0.7/32", "fd7a:115c:a1e0::7/128")}}, ""},
		{"Tailscale", []adapter{lan, {name: "tailscale0", mtu: 1280, addresses: at("100.101.102.103/32", "fd7a:115c:a1e0::9/128")}}, "tailscale!"},
		{"Tailscale without IPv6", []adapter{lan, {name: "tailscale0", mtu: 1280, addresses: at("100.101.102.103/32")}}, "tailscale!"},
		{"Tailscale on another adapter", []adapter{lan, {name: "ts1", mtu: 1280, addresses: at("fd7a:115c:a1e0::9/128")}}, "tailscale!"},
		{"behind the provider's NAT", []adapter{{name: "eth0", mtu: 1500, addresses: at("100.72.1.5/22"), wayOut: true}}, "address_range"},
		{"next to the range", []adapter{{name: "eth0", mtu: 1500, addresses: at("100.128.0.1/24", "100.63.0.1/24"), wayOut: true}}, ""},
		{"a tunnel in a tunnel", []adapter{{name: "eth0", mtu: 1300, addresses: at("10.0.0.2/24"), wayOut: true}}, "small_mtu"},
		{"a bridge of a VXLAN zone", []adapter{{name: "eth0", mtu: 1450, addresses: at("10.0.0.2/24"), wayOut: true}}, ""},
		{"a small adapter that is not the way out", []adapter{lan, {name: "wg0", mtu: 1200, addresses: at("10.9.0.1/24")}}, ""},
	} {
		var got []string
		for _, p := range find(c.adapters, "nearspan-mesh") {
			code := p.Code
			if p.Blocks {
				code += "!"
			}
			got = append(got, code)
			if p.Text == "" {
				t.Errorf("%s: %s says nothing", c.name, p.Code)
			}
		}
		if s := strings.Join(got, " "); s != c.want {
			t.Errorf("%s: %q, want %q", c.name, s, c.want)
		}
	}
	// The real one runs on any machine.
	_ = Check("nearspan-mesh")
}

package configgen

import "testing"

// The speed test's config carries the routes and nothing that takes
// traffic: no VPN interface, no inbound, no private network, no rules.
func TestBuildProbeCarriesOnlyTheRoutes(t *testing.T) {
	for _, p := range []Platform{Windows, Android} {
		data, err := BuildProbe(input(t, p))
		if err != nil {
			t.Fatal(err)
		}
		singBoxAccepts(t, data)
		cfg := decode(t, data)
		for _, key := range []string{"inbounds", "endpoints"} {
			if _, ok := cfg[key]; ok {
				t.Fatalf("%s: the probe config has %s", p, key)
			}
		}
		route := cfg["route"].(map[string]any)
		if route["final"] != TagDirect || route["rules"] != nil || route["auto_detect_interface"] != nil {
			t.Fatalf("%s: route %v", p, route)
		}
		obs := cfg["outbounds"].([]any)
		selector := obs[0].(map[string]any)
		if selector["tag"] != TagProxy || selector["type"] != "selector" {
			t.Fatalf("%s: the engine needs the proxy selector first: %v", p, selector)
		}
		tags := map[string]bool{}
		for _, ob := range obs {
			tags[ob.(map[string]any)["tag"].(string)] = true
		}
		in := input(t, p)
		for _, id := range in.Local.LadderIDs(in.Server) {
			if !tags[id] {
				t.Fatalf("%s: route %s is missing", p, id)
			}
		}
	}
	if _, err := BuildProbe(Input{}); err == nil {
		t.Fatal("no server config must be refused")
	}
}

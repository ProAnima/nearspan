package configgen

import (
	"encoding/json"
	"strings"
	"testing"

	"github.com/ProAnima/nearspan/core/contract"
)

// The quick modes of the home screen: "everything through the VPN" sets the
// rules and sets aside, "everything direct" sends all but the private
// network straight out; both keep the local and the private network, and
// sing-box accepts every mode on every platform.
func TestQuickModes(t *testing.T) {
	for _, p := range []Platform{Windows, Android} {
		rules := input(t, p)
		rules.Local.Rules = append(rules.Local.Rules, contract.LocalRule{Kind: contract.KindApp, Value: "com.bank.app", Action: contract.ActionDirect})
		for _, mode := range []Mode{ModeRules, ModeGlobal, ModeDirect} {
			in := rules
			in.Mode = mode
			data, err := Build(in)
			if err != nil {
				t.Fatalf("%s %q: %v", p, mode, err)
			}
			singBoxAccepts(t, data)
			cfg := decode(t, data)
			text := string(data)
			route := cfg["route"].(map[string]any)
			dns := cfg["dns"].(map[string]any)

			hasRules := strings.Contains(text, "office.example.org")
			if (mode == ModeRules) != hasRules {
				t.Fatalf("%s %q: the user's rules present: %v", p, mode, hasRules)
			}
			wantFinal, wantDNS := TagProxy, TagDNSRemote
			if mode == ModeDirect {
				wantFinal, wantDNS = TagDirect, TagDNSDirect
			}
			if route["final"] != wantFinal || dns["final"] != wantDNS {
				t.Fatalf("%s %q: final %v, dns final %v", p, mode, route["final"], dns["final"])
			}
			// The local network goes direct in every mode.
			private := false
			for _, r := range routeRules(t, cfg) {
				if r["ip_is_private"] == true && r["outbound"] == TagDirect {
					private = true
				}
				if p == Android {
					if cidr, _ := json.Marshal(r["ip_cidr"]); strings.Contains(string(cidr), MeshPrefixes[0]) && r["outbound"] != TagMesh {
						t.Fatalf("%s %q: the private network must stay on the mesh: %v", p, mode, r)
					}
				}
			}
			if !private {
				t.Fatalf("%s %q: the local network rule is missing", p, mode)
			}
			if p == Android {
				excluded := ExcludedPackages(in)
				if (mode == ModeGlobal) != (len(excluded) == 0) {
					t.Fatalf("%s %q: apps left out of the VPN: %v", p, mode, excluded)
				}
			}
		}
	}
	for _, m := range []Mode{ModeRules, ModeGlobal, ModeDirect} {
		if !m.Valid() {
			t.Fatalf("%q must be valid", m)
		}
	}
	if Mode("all").Valid() {
		t.Fatal("an unknown mode must not be valid")
	}
}

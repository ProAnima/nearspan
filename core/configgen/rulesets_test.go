package configgen

import (
	"slices"
	"testing"

	"github.com/ProAnima/nearspan/core/contract"
)

// For the same domain the user's single rule wins over an own set, an own
// set over a later own set, and own sets over the relay's: sing-box takes
// the first rule that matches, and the DNS rules follow the same choice.
func TestRuleSetPrecedence(t *testing.T) {
	in := input(t, Windows)
	in.Local.Rules = []contract.LocalRule{
		{Kind: contract.KindDomain, Value: "rule.example.com", Action: contract.ActionBlock},
	}
	in.Local.OwnRuleSets = []contract.OwnRuleSet{
		{ID: "own.first-0a0a0a", Name: "First", Action: contract.ActionProxy,
			Domains: []string{"rule.example.com", "own.example.com", "both.example.com"}},
		{ID: "own.second-0b0b0b", Name: "Second", Action: contract.ActionDirect,
			Domains: []string{"both.example.com", "second.example.com"}, IPs: []string{"192.0.2.0/24"}},
		{ID: "own.off-0c0c0c", Name: "Off", Action: contract.ActionBlock, Domains: []string{"off.example.com"}},
	}
	in.Local.RuleSets["own.off-0c0c0c"] = false
	in.Server.RuleSets = []contract.RuleSet{{ID: "relay-set", Label: "Relay", Action: contract.ActionBlock,
		DefaultEnabled: true, DomainSuffixes: []string{"own.example.com", "second.example.com", "relay.example.com"}}}
	in.Server = contract.Effective(in.Server, in.Local, "pc")
	if err := in.Local.Validate(in.Server); err != nil {
		t.Fatal(err)
	}
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	cfg := decode(t, data)
	rules := routeRules(t, cfg)
	first := func(domain string) map[string]any {
		for _, r := range rules {
			if slices.Contains(listOf(r["domain_suffix"]), domain) {
				return r
			}
		}
		return nil
	}
	for domain, want := range map[string]string{
		"rule.example.com":   "reject",    // the single rule, ahead of the first own set
		"own.example.com":    TagProxy,    // the own set, ahead of the relay's
		"both.example.com":   TagProxy,    // the first own set, ahead of the second
		"second.example.com": TagDirect,   // the second own set, ahead of the relay's
		"relay.example.com":  "reject",    // the relay's set
		"off.example.com":    "(no rule)", // an own set switched off
	} {
		r := first(domain)
		got := "(no rule)"
		if r != nil {
			got, _ = r["outbound"].(string)
			if r["action"] == "reject" {
				got = "reject"
			}
		}
		if got != want {
			t.Errorf("%s: %s, want %s", domain, got, want)
		}
	}
	at := func(domain string) int {
		return slices.IndexFunc(rules, func(r map[string]any) bool { return slices.Contains(listOf(r["domain_suffix"]), domain) })
	}
	if !(at("rule.example.com") < at("own.example.com") && at("own.example.com") < at("second.example.com") &&
		at("second.example.com") < at("relay.example.com")) {
		t.Fatal("single rules, then own sets in their order, then the relay's")
	}
	if i := slices.IndexFunc(rules, func(r map[string]any) bool {
		return slices.Contains(listOf(r["ip_cidr"]), "192.0.2.0/24")
	}); i < 0 || rules[i]["outbound"] != TagDirect {
		t.Fatal("an own set's addresses are matched too")
	}

	// DNS: each domain is decided once, by the first that names it.
	byServer := map[string][]string{}
	for _, r := range cfg["dns"].(map[string]any)["rules"].([]any) {
		m := r.(map[string]any)
		key, _ := m["server"].(string)
		if m["action"] == "reject" {
			key = "reject"
		}
		byServer[key] = append(byServer[key], listOf(m["domain_suffix"])...)
	}
	for domain, want := range map[string]string{
		"rule.example.com": "reject", "own.example.com": TagDNSRemote, "both.example.com": TagDNSRemote,
		"second.example.com": TagDNSDirect, "relay.example.com": "reject",
	} {
		for server, domains := range byServer {
			if slices.Contains(domains, domain) != (server == want) {
				t.Errorf("DNS %s: listed under %s = %v, want only under %s", domain, server, slices.Contains(domains, domain), want)
			}
		}
	}
}

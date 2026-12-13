package configgen

import (
	"encoding/json"
	"slices"
	"testing"

	"github.com/ProAnima/nearspan/core/contract"
)

const (
	cfgGroupA = "g-00000000a1"
	cfgGroupB = "g-00000000b1"
)

// The input's routes in two groups; a rule and a rule set send traffic to
// B, nothing to A.
func groupsInput(t *testing.T) Input {
	in := input(t, Windows)
	in.Local.RouteGroups = []contract.RouteGroup{
		{ID: cfgGroupA, Label: "A", Routes: []string{"vless-ingress"}},
		{ID: cfgGroupB, Label: "B", Routes: []string{"trojan-main", "hy2-main"}},
	}
	in.Local.Rules = []contract.LocalRule{
		{Kind: contract.KindDomain, Value: "example.org", Action: contract.ActionProxy, Group: cfgGroupB},
	}
	in.Local.RuleSetGroups = map[string]string{in.Server.RuleSets[0].ID: cfgGroupB}
	return in
}

// A group that rules use gets a selector: its own routes first, then (it
// gives way to the rest when down) the other routes; the rules go to it.
func TestRulesToAGroup(t *testing.T) {
	in := groupsInput(t)
	if err := in.Local.Validate(in.Server); err != nil {
		t.Fatal(err)
	}
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	cfg := decode(t, data)
	if outboundByTag(t, cfg, GroupTag(cfgGroupA)) != nil {
		t.Fatal("a group no rule uses has no selector")
	}
	sel := outboundByTag(t, cfg, GroupTag(cfgGroupB))
	if sel == nil || sel["type"] != "selector" {
		t.Fatalf("the group's selector: %v", sel)
	}
	members := listOf(sel["outbounds"])
	if !slices.Equal(members[:2], []string{"hy2-main", "trojan-main"}) || len(members) != 4 || sel["default"] != "hy2-main" ||
		slices.Contains(members, TagDirect) {
		t.Fatalf("own routes first, sorted; no direct: %v default %v", members, sel["default"])
	}
	rules := routeRules(t, cfg)
	if i := slices.IndexFunc(rules, func(r map[string]any) bool {
		return slices.Contains(listOf(r["domain_suffix"]), "example.org")
	}); i < 0 || rules[i]["outbound"] != GroupTag(cfgGroupB) {
		t.Fatalf("the rule goes to the group: %v", rules)
	}
	set := in.Server.RuleSets[0]
	if i := slices.IndexFunc(rules, func(r map[string]any) bool {
		return len(set.DomainSuffixes) > 0 && slices.Contains(listOf(r["domain_suffix"]), set.DomainSuffixes[0])
	}); set.Action == contract.ActionProxy && (i < 0 || rules[i]["outbound"] != GroupTag(cfgGroupB)) {
		t.Fatalf("the rule set goes to the group: %v", rules)
	}

	// A group that waits for its own routes holds only them.
	in.Local.RouteGroups[1].WhenDown = contract.WhenDownWait
	data, err = Build(in)
	if err != nil {
		t.Fatal(err)
	}
	if got := listOf(outboundByTag(t, decode(t, data), GroupTag(cfgGroupB))["outbounds"]); !slices.Equal(got, []string{"hy2-main", "trojan-main"}) {
		t.Fatalf("a waiting group: %v", got)
	}
}

// A new order inside a group, or of the groups, builds the same group
// selector: its controller takes the order as it runs. (The service compares
// configs without the order, so "proxy" following it restarts nothing.)
func TestAnOrderBuildsTheSameGroupSelector(t *testing.T) {
	in := groupsInput(t)
	selector := func() string {
		data, err := Build(in)
		if err != nil {
			t.Fatal(err)
		}
		sel := outboundByTag(t, decode(t, data), GroupTag(cfgGroupB))
		return string(mustJSON(t, sel))
	}
	a := selector()
	in.Local.RouteGroups[1].Routes = []string{"hy2-main", "trojan-main"}
	in.Local.RouteGroups[0], in.Local.RouteGroups[1] = in.Local.RouteGroups[1], in.Local.RouteGroups[0]
	if b := selector(); a != b {
		t.Fatalf("a new order changed the group's selector: %s -> %s", a, b)
	}
}

func mustJSON(t *testing.T, v any) []byte {
	t.Helper()
	data, err := json.Marshal(v)
	if err != nil {
		t.Fatal(err)
	}
	return data
}

// A rule to a group that has gone, or has none of its routes left, goes
// with the VPN.
func TestARuleToAGoneGroupGoesWithTheVPN(t *testing.T) {
	in := groupsInput(t)
	in.Local.RouteGroups[1].Routes = []string{"gone-1"}
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	cfg := decode(t, data)
	if outboundByTag(t, cfg, GroupTag(cfgGroupB)) != nil {
		t.Fatal("an empty group has no selector")
	}
	rules := routeRules(t, cfg)
	if i := slices.IndexFunc(rules, func(r map[string]any) bool {
		return slices.Contains(listOf(r["domain_suffix"]), "example.org")
	}); i < 0 || rules[i]["outbound"] != TagProxy {
		t.Fatalf("the rule goes with the VPN: %v", rules)
	}
}

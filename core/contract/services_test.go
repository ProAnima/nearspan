package contract

import (
	"slices"
	"testing"
)

// relaySet is the id of a relay's rule set.
const relaySet = "media"

func servicesSettings() (*ServerConfig, LocalSettings) {
	server := &ServerConfig{Routes: []Route{{ID: "vless-main"}, {ID: "hy2-main"}}}
	local := DefaultLocalSettings()
	local.ExtraRoutes = []ExtraRoute{
		{ID: "u-00000000a1", Label: "Own VLESS", Link: "trojan://p@example.com:443?sni=example.com"},
		{ID: "u-00000000b1", Label: "US home", Link: "http://user:pass@gate.example.net:7000", Services: true},
	}
	local.Rules = []LocalRule{
		{Kind: KindDomain, Value: "ai.example.com", Action: ActionProxy, Route: "u-00000000b1"},
		{Kind: KindDomain, Value: "example.org", Action: ActionProxy, Route: "hy2-main"},
		{Kind: KindDomain, Value: "bank.example.com", Action: ActionDirect},
	}
	local.RuleSetRoutes = map[string]string{relaySet: "u-00000000b1", "other": "hy2-main"}
	return server, local
}

// A route kept for chosen services is not a rung of the failover ladder,
// and cannot be the pinned route.
func TestServiceRouteIsNotInTheLadder(t *testing.T) {
	server, local := servicesSettings()
	if ids := local.LadderIDs(server); !slices.Equal(ids, []string{"vless-main", "hy2-main", "u-00000000a1"}) {
		t.Fatalf("ladder: %v", ids)
	}
	if err := local.Validate(server); err != nil {
		t.Fatal(err)
	}
	local.PinnedRoute = "u-00000000b1"
	if err := local.Validate(server); err == nil {
		t.Fatal("a route kept for services cannot be pinned")
	}
	local.PinnedRoute = "u-00000000a1"
	if err := local.Validate(server); err != nil {
		t.Fatalf("an ordinary own route can: %v", err)
	}
}

// A route goes with the "proxy" action only; whether it still exists is
// not validation's business (settings stored earlier must stay valid).
func TestRuleRouteValidation(t *testing.T) {
	server, local := servicesSettings()
	local.Rules[2].Route = "u-00000000b1"
	if err := local.Validate(server); err == nil {
		t.Fatal("a direct rule cannot name a route")
	}
	local.Rules[2].Route = ""
	local.Rules[0].Route = "u-0000000fff"
	local.RuleSetRoutes["gone"] = "s-0000000fff"
	if err := local.Validate(server); err != nil {
		t.Fatalf("a route that is gone must not make stored settings invalid: %v", err)
	}
	local.RuleSetRoutes["bad id"] = "x"
	if err := local.Validate(server); err == nil {
		t.Fatal("a malformed set id is refused")
	}
}

// Removing a route takes it out of everything that names it, and leaves
// the caller's settings as they were.
func TestForgetRoute(t *testing.T) {
	_, local := servicesSettings()
	next := local
	next.ForgetRoute("u-00000000b1")
	if next.Rules[0].Route != "" || next.Rules[1].Route != "hy2-main" {
		t.Fatalf("rules: %+v", next.Rules)
	}
	if _, has := next.RuleSetRoutes[relaySet]; has || next.RuleSetRoutes["other"] != "hy2-main" {
		t.Fatalf("sets: %v", next.RuleSetRoutes)
	}
	if local.Rules[0].Route != "u-00000000b1" || local.RuleSetRoutes[relaySet] != "u-00000000b1" {
		t.Fatalf("the original settings must not change: %+v %v", local.Rules, local.RuleSetRoutes)
	}
	if got := local.SetRoute(RuleSet{ID: relaySet, Action: ActionDirect}); got != "" {
		t.Fatalf("only a proxy set has a route: %q", got)
	}
}

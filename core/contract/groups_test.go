package contract

import (
	"slices"
	"strings"
	"testing"
)

const (
	groupPL = "g-00000000a1"
	groupDE = "g-00000000d2"
)

// Routes of two countries and one in no group; the relay lists Germany
// first.
func groupSettings() (*ServerConfig, LocalSettings) {
	server := &ServerConfig{Routes: []Route{{ID: "de-1"}, {ID: "pl-1"}, {ID: "nl-1"}}}
	local := DefaultLocalSettings()
	local.ExtraRoutes = []ExtraRoute{
		{ID: "u-00000000a1", Label: "PL own", Link: "trojan://p@example.com:443?sni=example.com"},
		{ID: "u-00000000b1", Label: "US home", Link: "http://user:pass@gate.example.net:7000", Services: true},
	}
	local.RouteGroups = []RouteGroup{
		{ID: groupPL, Label: "Poland", Country: "PL", Auto: true, Routes: []string{"pl-1", "u-00000000a1"}},
		{ID: groupDE, Label: "Germany", Country: "DE", Routes: []string{"de-1"}},
	}
	return server, local
}

// The full ladder follows the groups, then the routes in no group; a
// group of its own goes first and, by default, gives way to the rest.
func TestLaddersFollowTheGroups(t *testing.T) {
	server, local := groupSettings()
	if err := local.Validate(server); err != nil {
		t.Fatal(err)
	}
	if got := local.LadderIDs(server); !slices.Equal(got, []string{"pl-1", "u-00000000a1", "de-1", "nl-1"}) {
		t.Fatalf("full ladder: %v", got)
	}
	if got := local.ActiveLadder(server); !slices.Equal(got, local.LadderIDs(server)) {
		t.Fatalf("nothing selected: the full ladder: %v", got)
	}
	local.SelectedGroup = groupDE
	if got := local.ActiveLadder(server); !slices.Equal(got, []string{"de-1", "pl-1", "u-00000000a1", "nl-1"}) {
		t.Fatalf("Germany chosen: %v", got)
	}
	local.RouteGroups[1].WhenDown = WhenDownWait
	if got := local.ActiveLadder(server); !slices.Equal(got, []string{"de-1"}) {
		t.Fatalf("Germany waits for its own: %v", got)
	}
	if got := local.GroupLadder(server, groupPL); !slices.Equal(got, []string{"pl-1", "u-00000000a1", "de-1", "nl-1"}) {
		t.Fatalf("a rule to Poland: %v", got)
	}
	// The group's own order, whatever RouteOrder says.
	local.RouteGroups[0].Routes = []string{"u-00000000a1", "pl-1"}
	local.RouteOrder = []string{"nl-1", "pl-1"}
	if got := local.LadderIDs(server); !slices.Equal(got, []string{"u-00000000a1", "pl-1", "de-1", "nl-1"}) {
		t.Fatalf("group order first, RouteOrder for the rest: %v", got)
	}
}

// A group whose routes are all gone is no choice: the full ladder, never an
// empty one (a controller needs a route).
func TestAnEmptyGroupFallsBackToAllRoutes(t *testing.T) {
	server, local := groupSettings()
	local.RouteGroups[1].Routes = []string{"de-gone"}
	local.RouteGroups[1].WhenDown = WhenDownWait
	local.SelectedGroup = groupDE
	if err := local.Validate(server); err != nil {
		t.Fatal(err)
	}
	if got := local.ActiveLadder(server); !slices.Equal(got, local.LadderIDs(server)) || len(got) == 0 {
		t.Fatalf("empty group: %v", got)
	}
	// A route kept for services never enters a ladder through a group.
	local.RouteGroups[1].Routes = []string{"u-00000000b1"}
	if got := local.ActiveLadder(server); slices.Contains(got, "u-00000000b1") {
		t.Fatalf("a services route in the ladder: %v", got)
	}
}

func TestGroupValidation(t *testing.T) {
	server, base := groupSettings()
	cases := map[string]func(l *LocalSettings){
		"bad id":               func(l *LocalSettings) { l.RouteGroups[0].ID = "poland" },
		"duplicate id":         func(l *LocalSettings) { l.RouteGroups[1].ID = groupPL },
		"empty label":          func(l *LocalSettings) { l.RouteGroups[0].Label = " " },
		"label with a newline": func(l *LocalSettings) { l.RouteGroups[0].Label = "Pol\nand" },
		"long label":           func(l *LocalSettings) { l.RouteGroups[0].Label = strings.Repeat("я", 49) },
		"bad country":          func(l *LocalSettings) { l.RouteGroups[0].Country = "pl" },
		"auto without country": func(l *LocalSettings) { l.RouteGroups[1].Country, l.RouteGroups[1].Auto = "", true },
		"bad when_down":        func(l *LocalSettings) { l.RouteGroups[0].WhenDown = "never" },
		"route in two groups":  func(l *LocalSettings) { l.RouteGroups[1].Routes = []string{"de-1", "pl-1"} },
		"bad route id":         func(l *LocalSettings) { l.RouteGroups[1].Routes = []string{"../x"} },
		"unknown selection":    func(l *LocalSettings) { l.SelectedGroup = "g-0000000fff" },
		"selection and pin":    func(l *LocalSettings) { l.SelectedGroup, l.PinnedRoute = groupPL, "de-1" },
		"group on direct rule": func(l *LocalSettings) {
			l.Rules = []LocalRule{{Kind: KindDomain, Value: "a.example", Action: ActionDirect, Group: groupPL}}
		},
		"route and group": func(l *LocalSettings) {
			l.Rules = []LocalRule{{Kind: KindDomain, Value: "a.example", Action: ActionProxy, Route: "de-1", Group: groupPL}}
		},
		"bad rule group": func(l *LocalSettings) {
			l.Rules = []LocalRule{{Kind: KindDomain, Value: "a.example", Action: ActionProxy, Group: "pl"}}
		},
		"set with both": func(l *LocalSettings) {
			l.RuleSetRoutes = map[string]string{"media": "de-1"}
			l.RuleSetGroups = map[string]string{"media": groupPL}
		},
		"bad set group":   func(l *LocalSettings) { l.RuleSetGroups = map[string]string{"media": "x"} },
		"too many groups": func(l *LocalSettings) { l.RouteGroups = slices.Repeat(l.RouteGroups[:1], MaxRouteGroups+1) },
	}
	for name, change := range cases {
		l := base.Clone()
		change(&l)
		if err := l.Validate(server); err == nil {
			t.Errorf("%s: accepted", name)
		}
	}
	// A group that has gone leaves a rule valid (like a route that has).
	l := base.Clone()
	l.Rules = []LocalRule{{Kind: KindDomain, Value: "a.example", Action: ActionProxy, Group: "g-0000000fff"}}
	l.RuleSetGroups = map[string]string{"media": "g-0000000fff"}
	if err := l.Validate(server); err != nil {
		t.Fatalf("a rule naming a gone group: %v", err)
	}
}

// Removing a route takes it out of its group; removing a group takes it out
// of the choice and the rules; Clone shares nothing.
func TestForgettingRoutesAndGroups(t *testing.T) {
	_, local := groupSettings()
	local.SelectedGroup = groupPL
	local.Rules = []LocalRule{{Kind: KindDomain, Value: "a.example", Action: ActionProxy, Group: groupPL}}
	local.RuleSetGroups = map[string]string{"media": groupPL, "news": groupDE}

	copied := local.Clone()
	copied.RouteGroups[0].Routes[0] = "changed"
	if local.RouteGroups[0].Routes[0] != "pl-1" {
		t.Fatal("Clone shares a group's routes")
	}

	local.ForgetRoute("pl-1")
	if !slices.Equal(local.RouteGroups[0].Routes, []string{"u-00000000a1"}) {
		t.Fatalf("route still in its group: %v", local.RouteGroups[0].Routes)
	}
	if got := local.UsedGroups(); !slices.Equal(got, []string{groupPL, groupDE}) {
		t.Fatalf("used groups: %v", got)
	}
	local.ForgetGroup(groupPL)
	if local.SelectedGroup != "" || local.Rules[0].Group != "" || local.RuleSetGroups["media"] != "" || local.RuleSetGroups["news"] != groupDE {
		t.Fatalf("what named the group: %+v %+v %v", local.SelectedGroup, local.Rules, local.RuleSetGroups)
	}
}

// RouteOrder follows the groups, for a version that knows no groups.
func TestRouteOrderFollowsTheGroups(t *testing.T) {
	server, local := groupSettings()
	local.SyncRouteOrder(server)
	if !slices.Equal(local.RouteOrder, []string{"pl-1", "u-00000000a1", "de-1", "nl-1"}) {
		t.Fatalf("route order: %v", local.RouteOrder)
	}
	if got := ApplyOrder([]string{"de-1", "pl-1", "nl-1", "u-00000000a1"}, local.RouteOrder); !slices.Equal(got, local.LadderIDs(server)) {
		t.Fatalf("an older version would see %v", got)
	}
}

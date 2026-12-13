package contract

import (
	"slices"
	"testing"
)

func TestCountryOfLabel(t *testing.T) {
	cases := map[string]string{
		"🇵🇱 Warsaw fast":        "PL",
		"Fast 🇩🇪 + 🇳🇱":          "DE",
		"🇬🇧 London":             "GB",
		"PL-2":                  "PL",
		"[DE] Hetzner":          "DE",
		"nl_1 reality":          "",
		"UK reserve":            "GB",
		"Poland 2":              "PL",
		"United States, Dallas": "US",
		"Варшава 1":             "PL",
		"Германия резерв":       "DE",
		"Польши резерв":         "PL",
		"Нидерланды":            "NL",
		"Hong Kong":             "HK",
		"IN THE CLOUD":          "",
		"Home router":           "",
		"VLESS Reality":         "",
		"Main IT":               "IT",
		"":                      "",
	}
	for label, want := range cases {
		if got := CountryOfLabel(label); got != want {
			t.Errorf("%q: got %q, want %q", label, got, want)
		}
	}
	if CountryName("PL") != "Poland" || CountryName("AE") != "UAE" || CountryName("GB") != "United Kingdom" || CountryName("ZZ") != "ZZ" {
		t.Fatal("country names")
	}
}

func countrySettings() (*ServerConfig, LocalSettings) {
	server := &ServerConfig{Routes: []Route{
		{ID: "r1", Label: "🇩🇪 Frankfurt"},
		{ID: "r2", Label: "🇵🇱 Warsaw"},
		{ID: "r3", Label: "Home"},
		{ID: "r4", Label: "Poland reserve"},
		{ID: "r5", Label: "Main"},
	}}
	local := DefaultLocalSettings()
	local.RouteCountries = map[string]string{"r5": "NL"}
	return server, local
}

func ids(prefix string) func() string {
	n := 0
	return func() string {
		n++
		return prefix + string(rune('0'+n))
	}
}

// Group by country: a group per country in the order of the ladder, the
// routes in their order; a route of unknown country stays out; what the user
// gave (or the exit check found) wins over the label.
func TestGroupByCountry(t *testing.T) {
	server, local := countrySettings()
	local.GroupByCountry(server, ids("g-000000000"))
	type got struct {
		id, label, country string
		routes             []string
	}
	var groups []got
	for _, g := range local.RouteGroups {
		if !g.Auto {
			t.Fatalf("a group by country takes new routes: %+v", g)
		}
		groups = append(groups, got{g.ID, g.Label, g.Country, g.Routes})
	}
	want := []got{
		{"g-0000000001", "Germany", "DE", []string{"r1"}},
		{"g-0000000002", "Poland", "PL", []string{"r2", "r4"}},
		{"g-0000000003", "Netherlands", "NL", []string{"r5"}},
	}
	if len(groups) != len(want) {
		t.Fatalf("groups: %+v", groups)
	}
	for i := range want {
		if groups[i].id != want[i].id || groups[i].label != want[i].label || groups[i].country != want[i].country || !slices.Equal(groups[i].routes, want[i].routes) {
			t.Fatalf("group %d: %+v, want %+v", i, groups[i], want[i])
		}
	}
	if err := local.Validate(server); err != nil {
		t.Fatal(err)
	}
	if got := local.LadderIDs(server); !slices.Equal(got, []string{"r1", "r2", "r4", "r5", "r3"}) {
		t.Fatalf("ladder: %v", got)
	}
}

// Groups the user made stay with their routes; a group already there for a
// country keeps its id, settings and order, and takes the country's routes
// that were in no group. Twice is the same as once.
func TestGroupByCountryKeepsWhatTheUserMade(t *testing.T) {
	server, local := countrySettings()
	local.RouteGroups = []RouteGroup{
		{ID: "g-00000000aa", Label: "Fast", Routes: []string{"r4"}},
		{ID: "g-00000000bb", Label: "Polska", Country: "PL", Routes: []string{"r3"}, WhenDown: WhenDownWait},
	}
	local.GroupByCountry(server, ids("g-000000000"))
	if g := local.Group("g-00000000aa"); !slices.Equal(g.Routes, []string{"r4"}) || g.Country != "" {
		t.Fatalf("a group made by hand: %+v", g)
	}
	if g := local.Group("g-00000000bb"); !slices.Equal(g.Routes, []string{"r3", "r2"}) || g.Label != "Polska" || g.WhenDown != WhenDownWait {
		t.Fatalf("the user's group of Poland: %+v", g)
	}
	n := len(local.RouteGroups)
	again := local.Clone()
	again.GroupByCountry(server, ids("g-00000000c"))
	if len(again.RouteGroups) != n {
		t.Fatalf("twice: %+v", again.RouteGroups)
	}
}

// A route that comes later joins the group of its country if that group
// takes new routes; a route the user took out of the group stays out.
func TestNewRoutesJoinTheirCountry(t *testing.T) {
	server, local := countrySettings()
	local.GroupByCountry(server, ids("g-000000000"))
	local.ForgetRoute("r4") // taken out of Poland by hand, still a route
	before := local.LadderIDs(server)
	local.ExtraRoutes = append(local.ExtraRoutes,
		ExtraRoute{ID: "u-00000000a1", Label: "🇵🇱 own", Link: "trojan://p@example.com:443?sni=example.com"},
		ExtraRoute{ID: "u-00000000a2", Label: "🇫🇷 own", Link: "trojan://p@example.org:443?sni=example.org"})
	local.JoinAutoGroups(server, before)
	if g := local.Group("g-0000000002"); !slices.Equal(g.Routes, []string{"r2", "u-00000000a1"}) {
		t.Fatalf("Poland: %+v", g.Routes)
	}
	if local.GroupOf("u-00000000a2") != nil || local.GroupOf("r4") != nil {
		t.Fatal("no group of France; r4 stays where the user put it")
	}
	local.RouteGroups[1].Auto = false
	local.ExtraRoutes = append(local.ExtraRoutes, ExtraRoute{ID: "u-00000000a3", Label: "Poland 3", Link: "trojan://p@example.net:443?sni=example.net"})
	local.JoinAutoGroups(server, local.LadderIDs(server)[:len(local.LadderIDs(server))-1])
	if local.GroupOf("u-00000000a3") != nil {
		t.Fatal("a group that takes no new routes")
	}
}

func TestRouteCountriesValidation(t *testing.T) {
	server, local := countrySettings()
	for _, bad := range []map[string]string{{"r1": "pl"}, {"../x": "PL"}, {"r1": "POL"}} {
		l := local.Clone()
		l.RouteCountries = bad
		if err := l.Validate(server); err == nil {
			t.Errorf("%v accepted", bad)
		}
	}
	local.ForgetRoute("r5")
	if _, ok := local.RouteCountries["r5"]; ok {
		t.Fatal("a removed route keeps its country")
	}
}

package contract

import (
	"errors"
	"fmt"
	"strings"
	"testing"
)

// A domain of a set is read the way people paste them.
func TestNormalizeSetDomain(t *testing.T) {
	for in, want := range map[string]string{
		"example.com":                         "example.com",
		"  Example.COM  ":                     "example.com",
		"https://www.example.com/path?q=1#x":  "example.com",
		"http://user:pw@example.org:8080/a":   "example.org",
		"*.example.net":                       "example.net",
		".example.net.":                       "example.net",
		"..sub.example.org":                   "sub.example.org",
		"пример.рф":                           "xn--e1afmkfd.xn--p1ai",
		"https://ПРИМЕР.рф/страница":          "xn--e1afmkfd.xn--p1ai",
		"example":                             "example",
		"рф":                                  "xn--p1ai",
		"www.example":                         "www.example",
		"example.com:443":                     "example.com",
		"xn--e1afmkfd.xn--p1ai":               "xn--e1afmkfd.xn--p1ai",
		"a-b.example.com":                     "a-b.example.com",
		"deep.sub.domain.of.example.co.uk":    "deep.sub.domain.of.example.co.uk",
		"ftp://files.example.com/pub/file.gz": "files.example.com",
	} {
		got, ok := NormalizeSetDomain(in)
		if !ok || got != want {
			t.Errorf("%q: got %q %v, want %q", in, got, ok, want)
		}
	}
	for _, in := range []string{
		"", "   ", "*.", "...", "192.0.2.1", "2001:db8::1", "example.123", "1.2.3", "exa mple.com", "exa_mple.com",
		"-example.com", "example-.com", "https://", strings.Repeat("a", 64) + ".com", "example..com", "a/b",
	} {
		if got, ok := NormalizeSetDomain(in); ok {
			t.Errorf("%q must be refused, got %q", in, got)
		}
	}
}

func TestNormalizeSetIP(t *testing.T) {
	for in, want := range map[string]string{
		"192.0.2.1":        "192.0.2.1/32",
		" 198.51.100.0/24": "198.51.100.0/24",
		"198.51.100.7/24":  "198.51.100.0/24",
		"2001:db8::1":      "2001:db8::1/128",
		"[2001:db8::1]":    "2001:db8::1/128",
		"2001:db8::/32":    "2001:db8::/32",
	} {
		if got, ok := NormalizeSetIP(in); !ok || got != want {
			t.Errorf("%q: got %q %v, want %q", in, got, ok, want)
		}
	}
	for _, in := range []string{"", "example.com", "300.1.1.1", "192.0.2.0/33", "192.0.2.1/x"} {
		if got, ok := NormalizeSetIP(in); ok {
			t.Errorf("%q must be refused, got %q", in, got)
		}
	}
}

func setCode(err error) string {
	var e *RuleSetError
	if errors.As(err, &e) {
		return e.Code
	}
	return fmt.Sprint(err)
}

// The core decides what a set may hold, with a code for each refusal.
func TestNormalizeOwnRuleSet(t *testing.T) {
	got, err := NormalizeOwnRuleSet(OwnRuleSet{ID: "own.x", Name: "  Work  ", Action: ActionProxy,
		Domains: []string{"Example.com", "https://example.com/", "*.example.org", "example.com"},
		IPs:     []string{"192.0.2.1", "192.0.2.1/32", "198.51.100.0/24"}})
	if err != nil {
		t.Fatal(err)
	}
	if got.ID != "own.x" || got.Name != "Work" || got.Action != ActionProxy ||
		strings.Join(got.Domains, ",") != "example.com,example.org" ||
		strings.Join(got.IPs, ",") != "192.0.2.1/32,198.51.100.0/24" {
		t.Fatalf("trimmed, normalised and without repeats: %+v", got)
	}

	ok := OwnRuleSet{Name: "Set", Action: ActionDirect, Domains: []string{"example.com"}}
	for _, c := range []struct {
		name  string
		edit  func(*OwnRuleSet)
		code  string
		entry string
	}{
		{"empty name", func(s *OwnRuleSet) { s.Name = "   " }, CodeSetName, ""},
		{"long name", func(s *OwnRuleSet) { s.Name = strings.Repeat("я", 81) }, CodeSetName, ""},
		{"control in name", func(s *OwnRuleSet) { s.Name = "a\nb" }, CodeSetName, ""},
		{"action", func(s *OwnRuleSet) { s.Action = "allow" }, CodeSetAction, ""},
		{"no entries", func(s *OwnRuleSet) { s.Domains = nil }, CodeSetEmpty, ""},
		{"bad domain", func(s *OwnRuleSet) { s.Domains = []string{"example.com", "not a domain"} }, CodeSetDomain,
			"not a domain"},
		{"IP as a domain", func(s *OwnRuleSet) { s.Domains = []string{"192.0.2.1"} }, CodeSetDomain, "192.0.2.1"},
		{"bad IP", func(s *OwnRuleSet) { s.IPs = []string{"192.0.2.300"} }, CodeSetIP, "192.0.2.300"},
		{"bad app", func(s *OwnRuleSet) { s.Apps = []string{"com.example.app", "not an app"} }, CodeSetApp,
			"not an app"},
		{"too many", func(s *OwnRuleSet) {
			s.Domains = nil
			for i := range MaxOwnRuleSetEntries + 1 {
				s.Domains = append(s.Domains, fmt.Sprintf("h%d.example.com", i))
			}
		}, CodeSetEntries, ""},
	} {
		in := ok
		c.edit(&in)
		_, err := NormalizeOwnRuleSet(in)
		var e *RuleSetError
		if !errors.As(err, &e) || e.Code != c.code || e.Entry != c.entry {
			t.Errorf("%s: %v, want %s %q", c.name, err, c.code, c.entry)
		}
	}
	// 80 characters of any script are a valid name; repeats do not count
	// towards the limit.
	in := ok
	in.Name = strings.Repeat("я", 80)
	in.Domains = nil
	for range MaxOwnRuleSetEntries + 10 {
		in.Domains = append(in.Domains, "example.com")
	}
	if got, err := NormalizeOwnRuleSet(in); err != nil || got.Count() != 1 {
		t.Fatalf("%v %+v", err, got)
	}
}

// An app of a set is a Windows program or an Android package, which may
// end in ".*"; the names a single app rule takes, in one of those shapes.
func TestNormalizeSetApp(t *testing.T) {
	for in, want := range map[string]string{
		"Steam.exe":           "Steam.exe",
		"  My App 2.exe ":     "My App 2.exe",
		"com.example.bank":    "com.example.bank",
		"com.Example.App_2":   "com.Example.App_2",
		"com.example.*":       "com.example.*",
		"example.*":           "example.*",
		"org.example.app.dev": "org.example.app.dev",
	} {
		if got, ok := NormalizeSetApp(in); !ok || got != want {
			t.Errorf("%q: %q %v, want %q", in, got, ok, want)
		}
	}
	for _, in := range []string{
		"", "   ", "steam", "C:\\Games\\steam.exe", "bin/app.exe", "com.example.", ".com.example", "com..example",
		"*", "com.*.bank", "com.example*", "1com.example", "com.example.bank;rm", "a<b>.exe",
		strings.Repeat("a.", 130) + "b",
	} {
		if got, ok := NormalizeSetApp(in); ok {
			t.Errorf("%q must be refused, got %q", in, got)
		}
	}
	got, err := NormalizeOwnRuleSet(OwnRuleSet{Name: "Apps", Action: ActionDirect,
		Apps: []string{"com.example.bank", " com.example.bank ", "Steam.exe", "steam.exe"}})
	if err != nil || strings.Join(got.Apps, ",") != "com.example.bank,Steam.exe,steam.exe" || got.Count() != 3 {
		t.Fatalf("apps alone make a set, repeats dropped, case kept: %v %+v", err, got)
	}
	if rs := got.RuleSet(); strings.Join(rs.Apps, ",") != strings.Join(got.Apps, ",") {
		t.Fatal("the effective set carries the apps")
	}
}

// No country's resolver is built in: a device without a relay asks public
// resolvers over HTTPS.
func TestDefaultDNSIsPublic(t *testing.T) {
	if DefaultDNS.Remote != "1.1.1.1" || DefaultDNS.Direct != "8.8.8.8" {
		t.Fatalf("%+v", DefaultDNS)
	}
}

func TestOwnRuleSetIDs(t *testing.T) {
	none := func(string) bool { return false }
	id := NewOwnRuleSetID("Work sites: VPN!", none)
	if !IsOwnRuleSetID(id) || !strings.HasPrefix(id, "own.work-sites-vpn-") || len(id) != len("own.work-sites-vpn-")+6 {
		t.Fatalf("a slug of the name and a random suffix: %q", id)
	}
	if id := NewOwnRuleSetID("Рабочие сайты", none); !IsOwnRuleSetID(id) || len(id) != len("own.")+8 {
		t.Fatalf("no Latin letters: a random id: %q", id)
	}
	if id := NewOwnRuleSetID(strings.Repeat("abc ", 40), none); !IsOwnRuleSetID(id) {
		t.Fatalf("a long name: %q", id)
	}
	first := NewOwnRuleSetID("Work", none)
	tries := 0
	again := NewOwnRuleSetID("Work", func(id string) bool { tries++; return tries == 1 || id == first })
	if again == first || tries < 2 || !IsOwnRuleSetID(again) {
		t.Fatalf("a taken id is not given again: %q %q (%d)", first, again, tries)
	}

	for in, want := range map[string]string{"": "", "own.work-3f9a2c": "own.work-3f9a2c", "work": "own.work",
		" media ": "own.media"} {
		if got, ok := NormalizeOwnRuleSetID(in); !ok || got != want {
			t.Errorf("%q: %q %v", in, got, ok)
		}
	}
	for _, in := range []string{"Work", "own.", "own.-x", "../x", "own.a.b", strings.Repeat("a", 41), "own.w_x"} {
		if got, ok := NormalizeOwnRuleSetID(in); ok {
			t.Errorf("%q must be refused, got %q", in, got)
		}
	}
	if IsOwnRuleSetID("media") || idPattern.MatchString("own.media") {
		t.Fatal("an own id and a relay's id never look alike")
	}
}

// An own set and a relay's set with the "same" name are two sets: their
// ids differ, each has its own switch and route, and the own one applies
// first.
func TestOwnAndRelaySetsDoNotCollide(t *testing.T) {
	server := &ServerConfig{Schema: SchemaV1, Revision: "r", Routes: []Route{{ID: "main", Outbound: []byte(`{"type":"vless"}`)}},
		Probe:    Probe{Targets: []string{"https://probe.example.com/"}},
		RuleSets: []RuleSet{{ID: "work", Label: "Relay work", Action: ActionDirect, DefaultEnabled: true, DomainSuffixes: []string{"example.org"}}},
		Mesh:     Mesh{ControlURL: "https://hs.example.net"}, DNS: DNS{Remote: "1.1.1.1", Direct: "192.0.2.53"}}
	local := DefaultLocalSettings()
	local.OwnRuleSets = []OwnRuleSet{{ID: "own.work", Name: "My work", Action: ActionProxy, Domains: []string{"example.org"}}}
	local.RuleSets = map[string]bool{"work": false}
	local.RuleSetRoutes = map[string]string{"own.work": "main"}
	eff := Effective(server, local, "pc")
	if len(eff.RuleSets) != 2 || eff.RuleSets[0].ID != "own.work" || !eff.RuleSets[0].Own ||
		eff.RuleSets[1].ID != "work" || eff.RuleSets[1].Own {
		t.Fatalf("own first, then the relay's: %+v", eff.RuleSets)
	}
	if len(server.RuleSets) != 1 {
		t.Fatal("the relay's list is not changed")
	}
	if !local.RuleSetEnabled(eff.RuleSets[0]) || local.RuleSetEnabled(eff.RuleSets[1]) {
		t.Fatal("each set has its own switch")
	}
	if local.SetRoute(eff.RuleSets[0]) != "main" || local.SetRoute(eff.RuleSets[1]) != "" {
		t.Fatal("and its own route")
	}
	if err := eff.Validate(); err != nil {
		t.Fatalf("an own id is valid in the effective config: %v", err)
	}
	if err := local.Validate(eff); err != nil {
		t.Fatal(err)
	}
	// A relay cannot pass a set off as the user's.
	server.RuleSets = []RuleSet{{ID: "own.work", Action: ActionDirect, DomainSuffixes: []string{"example.org"}}}
	if err := server.Validate(); err == nil {
		t.Fatal("a relay's set with an own id is refused")
	}
	if _, err := Parse([]byte(`{"schema":"proanima.client-config/v1","revision":"r","rule_sets":[{"id":"x","label":"x",
		"action":"direct","default_enabled":true,"domain_suffixes":["example.com"],"ip_cidrs":[],"own":true}]}`)); err == nil ||
		!strings.Contains(err.Error(), "unknown field") {
		t.Fatalf("nor mark it as one: %v", err)
	}
}

// Nothing is compiled into the app: without a relay and own sets, there
// are no sets at all.
func TestNoBuiltinRuleSets(t *testing.T) {
	if sets := Effective(nil, DefaultLocalSettings(), "pc").RuleSets; len(sets) != 0 {
		t.Fatalf("%+v", sets)
	}
}

// Stored own sets are checked again with the settings, limits included.
func TestOwnRuleSetsInSettings(t *testing.T) {
	server := Effective(nil, DefaultLocalSettings(), "pc")
	local := DefaultLocalSettings()
	for i := range MaxOwnRuleSets {
		local.OwnRuleSets = append(local.OwnRuleSets, OwnRuleSet{ID: fmt.Sprintf("own.s%d", i), Name: "S",
			Action: ActionDirect, Domains: []string{"example.com"}})
	}
	if err := local.Validate(server); err != nil {
		t.Fatalf("%d sets are allowed: %v", MaxOwnRuleSets, err)
	}
	if err := CheckOwnRuleSetLimits(local.OwnRuleSets); err != nil {
		t.Fatal(err)
	}
	local.OwnRuleSets = append(local.OwnRuleSets, OwnRuleSet{ID: "own.one-more", Name: "S", Action: ActionDirect,
		Domains: []string{"example.com"}})
	if err := local.Validate(server); err == nil || setCode(CheckOwnRuleSetLimits(local.OwnRuleSets)) != CodeSetLimit {
		t.Fatalf("one more is not: %v", err)
	}

	big := make([]string, MaxOwnRuleSetEntries)
	for i := range big {
		big[i] = fmt.Sprintf("h%d.example.com", i)
	}
	local.OwnRuleSets = nil
	for i := range MaxOwnRuleSetsTotal / MaxOwnRuleSetEntries {
		local.OwnRuleSets = append(local.OwnRuleSets, OwnRuleSet{ID: fmt.Sprintf("own.b%d", i), Name: "B",
			Action: ActionBlock, Domains: big})
	}
	if err := CheckOwnRuleSetLimits(local.OwnRuleSets); err != nil {
		t.Fatalf("exactly the total: %v", err)
	}
	local.OwnRuleSets = append(local.OwnRuleSets, OwnRuleSet{ID: "own.c", Name: "C", Action: ActionBlock,
		IPs: []string{"192.0.2.1/32"}})
	if setCode(CheckOwnRuleSetLimits(local.OwnRuleSets)) != CodeSetTotal {
		t.Fatal("one entry more is too many")
	}

	for name, bad := range map[string]OwnRuleSet{
		"relay-style id":    {ID: "work", Name: "W", Action: ActionDirect, Domains: []string{"example.com"}},
		"not normalised":    {ID: "own.w", Name: "W", Action: ActionDirect, Domains: []string{"Example.com"}},
		"untrimmed name":    {ID: "own.w", Name: " W", Action: ActionDirect, Domains: []string{"example.com"}},
		"empty":             {ID: "own.w", Name: "W", Action: ActionDirect},
		"IP not as CIDR":    {ID: "own.w", Name: "W", Action: ActionDirect, IPs: []string{"192.0.2.1"}},
		"unknown action":    {ID: "own.w", Name: "W", Action: "allow", Domains: []string{"example.com"}},
		"duplicate (twice)": {ID: "own.s0", Name: "W", Action: ActionDirect, Domains: []string{"example.com"}},
	} {
		local := DefaultLocalSettings()
		local.OwnRuleSets = []OwnRuleSet{{ID: "own.s0", Name: "S", Action: ActionDirect, Domains: []string{"example.com"}}, bad}
		if err := local.Validate(server); err == nil {
			t.Errorf("%s: stored set must be refused", name)
		}
	}

	local = DefaultLocalSettings()
	local.RuleSetRoutes = map[string]string{"own.w": "main", "media": "main"}
	if err := local.Validate(server); err != nil {
		t.Fatalf("own and relay ids both name a route: %v", err)
	}
	local.RuleSetRoutes["own.W"] = "main"
	if err := local.Validate(server); err == nil {
		t.Fatal("a malformed own id is refused")
	}

	// A clone shares no entries with the settings it was copied from.
	local.OwnRuleSets = []OwnRuleSet{{ID: "own.w", Name: "W", Action: ActionDirect, Domains: []string{"example.com"}}}
	c := local.Clone()
	c.OwnRuleSets[0].Domains[0] = "example.org"
	if local.OwnRuleSets[0].Domains[0] != "example.com" {
		t.Fatal("the clone wrote into the original")
	}
}

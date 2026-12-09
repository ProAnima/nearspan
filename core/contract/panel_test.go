package contract

import (
	"encoding/json"
	"os"
	"slices"
	"strings"
	"testing"
)

// withPanel is the panel fixture with "panel" set to raw JSON ("" leaves
// the field out).
func withPanel(t *testing.T, raw string) []byte {
	t.Helper()
	data, err := os.ReadFile("testdata/panel-config.json")
	if err != nil {
		t.Fatal(err)
	}
	if raw == "" {
		return data
	}
	var cfg map[string]json.RawMessage
	if err := json.Unmarshal(data, &cfg); err != nil {
		t.Fatal(err)
	}
	cfg["panel"] = json.RawMessage(raw)
	out, err := json.Marshal(cfg)
	if err != nil {
		t.Fatal(err)
	}
	return out
}

// The panel's endpoints are read leniently: bad entries are dropped and the
// config always stays usable.
func TestPanelEndpoints(t *testing.T) {
	for _, c := range []struct {
		raw              string
		mirrors, ingress []string
		absent           bool
	}{
		{raw: "", absent: true},
		{raw: `null`, absent: true},
		{raw: `{}`},
		{raw: `{"mirrors": ["https://mirror.example.com"], "ingress": ["203.0.113.7:443"]}`,
			mirrors: []string{"https://mirror.example.com"}, ingress: []string{"203.0.113.7:443"}},
		// Either key may be missing.
		{raw: `{"ingress": ["[2001:DB8::7]:8443", "ingress.example.net:443"]}`,
			ingress: []string{"[2001:db8::7]:8443", "ingress.example.net:443"}},
		{raw: `{"mirrors": ["https://Mirror.example.com/", "https://mirror.example.net:8443"]}`,
			mirrors: []string{"https://mirror.example.com", "https://mirror.example.net:8443"}},
		// Mirrors: https base URLs only.
		{raw: `{"mirrors": ["http://mirror.example.com", "https://mirror.example.com/path", "https://u@mirror.example.com",
			"https://mirror.example.com?x=1", "https://mirror.example.com#f", "mirror.example.com", "https://mirror.example.com:0",
			"https://[2001:db8::1]", 7, null, {"url": "https://x.example.com"}, "https://mirror.example.com:443"]}`,
			mirrors: []string{"https://[2001:db8::1]", "https://mirror.example.com:443"}},
		// Ingress: host:port only.
		{raw: `{"ingress": ["203.0.113.7", "203.0.113.7:0", "203.0.113.7:65536", "2001:db8::7:443", "https://x.example.com:443",
			"bad host:443", "[fe80::1%eth0]:443", "", 443, "198.51.100.4:8443", "198.51.100.4:8443"]}`,
			ingress: []string{"198.51.100.4:8443"}},
		// Unknown keys inside, values of the wrong type, the wrong shape.
		{raw: `{"mirrors": "https://mirror.example.com", "ingress": {"a": 1}, "a_later_field": true}`},
		{raw: `"https://mirror.example.com"`},
		{raw: `[1, 2]`},
	} {
		cfg, err := Parse(withPanel(t, c.raw))
		if err != nil {
			t.Fatalf("%s: the config must stay usable: %v", c.raw, err)
		}
		if c.absent {
			if cfg.Panel != nil {
				t.Errorf("%s: no endpoints expected, got %+v", c.raw, cfg.Panel)
			}
			continue
		}
		if cfg.Panel == nil {
			t.Fatalf("%s: endpoints missing", c.raw)
		}
		if !slices.Equal(cfg.Panel.Mirrors, c.mirrors) || !slices.Equal(cfg.Panel.Ingress, c.ingress) {
			t.Errorf("%s: mirrors %q ingress %q, want %q %q", c.raw, cfg.Panel.Mirrors, cfg.Panel.Ingress, c.mirrors, c.ingress)
		}
	}
}

func TestPanelEndpointsAreBounded(t *testing.T) {
	var mirrors, ingress []string
	for i := range 12 {
		mirrors = append(mirrors, `"https://m`+string(rune('a'+i))+`.example.com"`)
		ingress = append(ingress, `"192.0.2.`+string(rune('1'+i%9))+`:44`+string(rune('0'+i%10))+`"`)
	}
	raw := `{"mirrors": [` + strings.Join(mirrors, ",") + `], "ingress": [` + strings.Join(ingress, ",") + `]}`
	cfg, err := Parse(withPanel(t, raw))
	if err != nil {
		t.Fatal(err)
	}
	if len(cfg.Panel.Mirrors) != MaxPanelEndpoints || len(cfg.Panel.Ingress) != MaxPanelEndpoints {
		t.Fatalf("at most %d each: %q %q", MaxPanelEndpoints, cfg.Panel.Mirrors, cfg.Panel.Ingress)
	}
}

// withRuleSets is the panel fixture with "rule_sets" set to raw JSON.
func withRuleSets(t *testing.T, raw string) []byte {
	t.Helper()
	data, err := os.ReadFile("testdata/panel-config.json")
	if err != nil {
		t.Fatal(err)
	}
	var cfg map[string]json.RawMessage
	if err := json.Unmarshal(data, &cfg); err != nil {
		t.Fatal(err)
	}
	cfg["rule_sets"] = json.RawMessage(raw)
	out, err := json.Marshal(cfg)
	if err != nil {
		t.Fatal(err)
	}
	return out
}

// A relay sends apps in its sets to a client that names "rule-set-apps";
// they are read and checked like the apps of an own set.
func TestRelaySetApps(t *testing.T) {
	cfg, err := Parse(withRuleSets(t, `[
		{"id": "browsers", "label": "Browsers", "action": "proxy", "default_enabled": true,
		 "domain_suffixes": [], "ip_cidrs": [], "apps": ["com.example.browser"]},
		{"id": "local-apps", "label": "Local apps", "action": "direct", "default_enabled": true,
		 "domain_suffixes": ["example.org"], "ip_cidrs": [], "apps": ["com.example.*", "com.Example.Bank", "Example.exe"]}
	]`))
	if err != nil {
		t.Fatal(err)
	}
	if len(cfg.RuleSets) != 2 || !slices.Equal(cfg.RuleSets[1].Apps, []string{"com.example.*", "com.Example.Bank", "Example.exe"}) ||
		cfg.RuleSets[0].Own || cfg.RuleSets[1].Own {
		t.Fatalf("rule sets: %+v", cfg.RuleSets)
	}
	// A set without "apps" (an older relay) has none.
	if cfg, err := Parse(withRuleSets(t, `[{"id": "plain", "label": "Plain", "action": "direct",
		"default_enabled": true, "domain_suffixes": ["example.org"], "ip_cidrs": []}]`)); err != nil || cfg.RuleSets[0].Apps != nil {
		t.Fatalf("no apps: %v %+v", err, cfg)
	}
	for _, bad := range []string{`"com"`, `"not an app"`, `"com.example.**"`, `""`} {
		_, err := Parse(withRuleSets(t, `[{"id": "bad", "label": "Bad", "action": "direct", "default_enabled": true,
			"domain_suffixes": [], "ip_cidrs": [], "apps": [`+bad+`]}]`))
		if err == nil || !strings.Contains(err.Error(), "invalid app") {
			t.Errorf("app %s: %v", bad, err)
		}
	}
}

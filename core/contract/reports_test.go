package contract

import (
	"encoding/json"
	"os"
	"strings"
	"testing"
	"time"
)

// withReports is the panel fixture with "route_reports" set to offer (raw
// JSON; "" leaves the field out).
func withReports(t *testing.T, offer string) []byte {
	t.Helper()
	data, err := os.ReadFile("testdata/panel-config.json")
	if err != nil {
		t.Fatal(err)
	}
	if offer == "" {
		return data
	}
	var cfg map[string]json.RawMessage
	if err := json.Unmarshal(data, &cfg); err != nil {
		t.Fatal(err)
	}
	cfg["route_reports"] = json.RawMessage(offer)
	out, err := json.Marshal(cfg)
	if err != nil {
		t.Fatal(err)
	}
	return out
}

func TestRouteReportsOffer(t *testing.T) {
	for _, c := range []struct {
		offer string
		want  time.Duration
		ok    bool
	}{
		{"", 0, false},
		{`null`, 0, false},
		{`{"interval_s": 900}`, 900 * time.Second, true},
		{`{"interval_s": 300}`, 300 * time.Second, true},
		{`{"interval_s": 3600}`, time.Hour, true},
		// The client uses what it was given, but only within the contract.
		{`{"interval_s": 299}`, 0, false},
		{`{"interval_s": 3601}`, 0, false},
		// Something this client does not understand never breaks the config.
		{`{"interval_s": "900"}`, 0, false},
		{`{"interval_s": 900.5}`, 0, false},
		{`{"interval_s": 600, "a_later_field": true}`, 600 * time.Second, true},
		{`{}`, 0, false},
	} {
		cfg, err := Parse(withReports(t, c.offer))
		if err != nil {
			t.Fatalf("%s: the config must stay usable: %v", c.offer, err)
		}
		got, ok := cfg.RouteReportsInterval()
		if got != c.want || ok != c.ok {
			t.Errorf("%s: %v %v, want %v %v", c.offer, got, ok, c.want, c.ok)
		}
	}
	// Not an object at all is a broken config, like any other field.
	if _, err := Parse(withReports(t, `900`)); err == nil {
		t.Fatal("route_reports: 900 was taken")
	}
	var none *ServerConfig
	if _, ok := none.RouteReportsInterval(); ok {
		t.Fatal("no config offers no reports")
	}
	if _, ok := Effective(nil, DefaultLocalSettings(), "pc").RouteReportsInterval(); ok {
		t.Fatal("a config the device built itself offers no reports")
	}
}

func TestServerReportsSettingIsOnByDefault(t *testing.T) {
	local := DefaultLocalSettings()
	if !local.ServerReportsOn() {
		t.Fatal("server_reports is on by default")
	}
	data, err := json.Marshal(local)
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(string(data), "server_reports") {
		t.Fatalf("the default is not written: %s", data)
	}
	var stored LocalSettings
	if err := json.Unmarshal([]byte(`{"rules":[],"rule_sets":{},"server_reports":false}`), &stored); err != nil {
		t.Fatal(err)
	}
	if stored.ServerReportsOn() {
		t.Fatal("server_reports: false is off")
	}
	// A copy does not share the switch with its original.
	clone := stored.Clone()
	*clone.ServerReports = true
	if stored.ServerReportsOn() || !clone.ServerReportsOn() {
		t.Fatal("Clone shares server_reports")
	}
	var older LocalSettings
	if err := json.Unmarshal([]byte(`{"rules":[],"rule_sets":{},"no_stats":true}`), &older); err != nil || !older.ServerReportsOn() {
		t.Fatalf("settings saved before the switch existed: on (%v)", err)
	}
}

package contract

import (
	"encoding/json"
	"testing"
)

// Statistics go to the hub only after the person was asked and agreed
// (ProAnima Brand rules stat-consent and set-defaults).
func TestStatsOnOnlyAfterConsent(t *testing.T) {
	cases := []struct {
		asked, off, want bool
	}{
		{false, false, false}, // never asked: nothing goes
		{false, true, false},
		{true, true, false}, // asked, said no
		{true, false, true}, // asked, said yes
	}
	for _, c := range cases {
		s := LocalSettings{StatisticsEnabled: !c.off}
		if c.asked {
			s.StatisticsAsked = "2026-12-16"
		}
		if got := s.StatsOn(); got != c.want {
			t.Errorf("asked=%v off=%v: StatsOn() = %v, want %v", c.asked, c.off, got, c.want)
		}
	}
}

// The answer a core up to 0.7 kept (no_stats, stats_asked) is read into the
// brand's keys; the brand's keys win when both are there, and are what is
// written.
func TestTheStatisticsAnswerOfOlderCoresIsRead(t *testing.T) {
	cases := []struct {
		saved  string
		asked  bool
		agreed bool
	}{
		{`{"rules":[]}`, false, false},
		{`{"no_stats":true}`, false, false},
		{`{"stats_asked":true}`, true, true},
		{`{"stats_asked":true,"no_stats":false}`, true, true},
		{`{"stats_asked":true,"no_stats":true}`, true, false},
		{`{"statistics.enabled":false,"statistics.asked":"2026-11-02","stats_asked":true}`, true, false},
		{`{"statistics.enabled":true,"statistics.asked":"2026-11-02"}`, true, true},
	}
	for _, c := range cases {
		var s LocalSettings
		if err := json.Unmarshal([]byte(c.saved), &s); err != nil {
			t.Fatalf("%s: %v", c.saved, err)
		}
		if (s.StatisticsAsked != "") != c.asked || s.StatsOn() != (c.asked && c.agreed) {
			t.Errorf("%s: asked %q, on %v", c.saved, s.StatisticsAsked, s.StatsOn())
		}
		out, _ := json.Marshal(s)
		var keys map[string]any
		_ = json.Unmarshal(out, &keys)
		if _, old := keys["no_stats"]; old {
			t.Errorf("%s: the old key is written again: %s", c.saved, out)
		}
		if _, ok := keys["statistics.enabled"]; !ok {
			t.Errorf("%s: statistics.enabled is not written: %s", c.saved, out)
		}
	}
}

// Settings decoded over others keep what the document does not name, as
// encoding/json does without UnmarshalJSON (a partial PUT /v1/settings).
func TestAPartialDocumentChangesOnlyWhatItNames(t *testing.T) {
	s := LocalSettings{KillSwitch: true, RuleSets: map[string]bool{"ru-direct": true}, StatisticsEnabled: true,
		StatisticsAsked: "2026-12-01", TrustedWiFi: []string{"Home"}}
	if err := json.Unmarshal([]byte(`{"rule_sets":{"own.work":true},"auto_connect":true}`), &s); err != nil {
		t.Fatal(err)
	}
	if !s.KillSwitch || !s.AutoConnect || !s.RuleSets["ru-direct"] || !s.RuleSets["own.work"] || !s.StatsOn() ||
		len(s.TrustedWiFi) != 1 {
		t.Fatalf("after a partial document: %+v", s)
	}
}

// An app up to 0.7 turns the statistics off on a newer core with its keys.
func TestAnOlderAppTurnsTheStatisticsOff(t *testing.T) {
	s := LocalSettings{StatisticsEnabled: true, StatisticsAsked: "2026-12-01"}
	if err := json.Unmarshal([]byte(`{"stats_asked":true,"no_stats":true}`), &s); err != nil {
		t.Fatal(err)
	}
	if s.StatsOn() || s.StatisticsAsked != "2026-12-01" {
		t.Fatalf("off, the day of the answer kept: %+v", s)
	}
}

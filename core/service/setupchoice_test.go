package service

import (
	"context"
	"encoding/json"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
)

// setupVectors are the brand's examples for every product (client/vectors/setup.json
// of proanima-brand 2.19.0, copied to testdata/setup-choice.json).
type setupVectors struct {
	Read []struct {
		Text   string
		Choice *struct {
			Statistics *bool
			WrittenAt  int64 `json:"written_at"`
		}
	}
	Answer []struct {
		Statistics    *bool
		Before, After struct{ Enabled, Asked bool }
		Ask, Erase    bool
	}
}

func loadSetupVectors(t *testing.T) setupVectors {
	t.Helper()
	data, err := os.ReadFile(filepath.Join("testdata", "setup-choice.json"))
	if err != nil {
		t.Fatal(err)
	}
	var v setupVectors
	if err := json.Unmarshal(data, &v); err != nil {
		t.Fatal(err)
	}
	if len(v.Read) == 0 || len(v.Answer) == 0 {
		t.Fatal("no examples")
	}
	return v
}

func setupService(t *testing.T, state string, onStatsOff func()) *Service {
	t.Helper()
	svc, err := New(Options{
		StateDir: state, Platform: configgen.Windows, BuildMesh: stubMeshBuild, OnStatsOff: onStatsOff,
	})
	if err != nil {
		t.Fatal(err)
	}
	return svc
}

func leaveChoice(t *testing.T, dir, text string) {
	t.Helper()
	if err := os.WriteFile(filepath.Join(dir, setupChoiceFile), []byte(text), 0o600); err != nil {
		t.Fatal(err)
	}
}

func TestSetupChoiceIsReadAsTheBrandSays(t *testing.T) {
	t.Parallel()
	for _, c := range loadSetupVectors(t).Read {
		got, ok := parseSetupChoice([]byte(c.Text))
		if ok != (c.Choice != nil) {
			t.Errorf("%s: a choice: %v", c.Text, ok)
			continue
		}
		if !ok {
			continue
		}
		if got.writtenAt != c.Choice.WrittenAt || (got.statistics == nil) != (c.Choice.Statistics == nil) ||
			got.statistics != nil && *got.statistics != *c.Choice.Statistics {
			t.Errorf("%s: read %+v", c.Text, got)
		}
	}
	long := `{"statistics": true, "written_at": 7, "x": "` + strings.Repeat("x", setupChoiceMax) + `"}`
	if _, ok := parseSetupChoice([]byte(long)); ok {
		t.Error("a file larger than the installer writes was read")
	}
}

func TestSetupAnswerIsTakenAsTheBrandSays(t *testing.T) {
	t.Parallel()
	for _, c := range loadSetupVectors(t).Answer {
		name, _ := json.Marshal(c)
		erased := 0
		svc := setupService(t, t.TempDir(), func() { erased++ })
		before := svc.Settings()
		before.StatisticsEnabled = c.Before.Enabled
		if c.Before.Asked {
			before.StatisticsAsked = "2026-12-16"
		}
		if err := svc.UpdateSettings(context.Background(), before); err != nil {
			t.Fatal(err)
		}
		dir := t.TempDir()
		text := `{"written_at": 1798500000}`
		if c.Statistics != nil && *c.Statistics {
			text = `{"statistics": true, "written_at": 1798500000}`
		} else if c.Statistics != nil {
			text = `{"statistics": false, "written_at": 1798500000}`
		}
		leaveChoice(t, dir, text)
		if err := svc.TakeSetupChoice(dir); err != nil {
			t.Fatal(err)
		}
		got := svc.Settings()
		if got.StatisticsEnabled != c.After.Enabled || (got.StatisticsAsked != "") != c.After.Asked {
			t.Errorf("%s: enabled %v, asked %q", name, got.StatisticsEnabled, got.StatisticsAsked)
		}
		if ask := got.StatisticsAsked == ""; ask != c.Ask {
			t.Errorf("%s: the app asks: %v", name, ask)
		}
		if (erased == 1) != c.Erase || erased > 1 {
			t.Errorf("%s: OnStatsOff called %d times", name, erased)
		}
	}
}

// Each choice is taken once, also after a restart of the core and after the
// person deleted their data: what they say in the app later stays.
func TestSetupChoiceIsTakenOnce(t *testing.T) {
	t.Parallel()
	state, dir := t.TempDir(), t.TempDir()
	ctx := context.Background()
	svc := setupService(t, state, nil)
	if err := svc.TakeSetupChoice(dir); err != nil {
		t.Fatalf("no file: %v", err)
	}
	leaveChoice(t, dir, `{"statistics": true, "written_at": 1798500000}`)
	take := func() contract.LocalSettings {
		t.Helper()
		svc = setupService(t, state, nil) // the core starts again
		if err := svc.TakeSetupChoice(dir); err != nil {
			t.Fatal(err)
		}
		return svc.Settings()
	}
	if got := take(); !got.StatsOn() || got.StatisticsAsked != "2026-12-28" || got.SetupHandoff != 1798500000 {
		t.Fatalf("a tick left on: %v %q, taken %d", got.StatisticsEnabled, got.StatisticsAsked, got.SetupHandoff)
	}
	if err := svc.EraseData(ctx); err != nil {
		t.Fatal(err)
	}
	if got := take(); got.StatsOn() || got.StatisticsAsked != "" {
		t.Fatal("deleted data: the old tick answered again, the app has to ask")
	}
	next := svc.Settings()
	next.StatisticsAsked, next.StatisticsEnabled = "2026-12-29", false
	if err := svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}
	leaveChoice(t, dir, `{"statistics": true, "written_at": 1798600000}`)
	if got := take(); got.StatsOn() || got.SetupHandoff != 1798600000 {
		t.Fatal("a no given in the app did not stay")
	}
}

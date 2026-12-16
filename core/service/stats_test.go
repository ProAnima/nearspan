package service

import (
	"context"
	"testing"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
)

// Turning the usage statistics off tells the daemon once, so it gives the
// install a new id (ProAnima Brand rule stat-switch). Answering "no" to the
// first question, turning them on, and other changes do not.
func TestStatsOffIsReportedOnce(t *testing.T) {
	t.Parallel()
	calls := 0
	svc, err := New(Options{
		StateDir: t.TempDir(), Platform: configgen.Windows, BuildMesh: stubMeshBuild,
		OnStatsOff: func() { calls++ },
	})
	if err != nil {
		t.Fatal(err)
	}
	ctx := context.Background()
	for _, step := range []struct {
		name   string
		change func(next *contract.LocalSettings)
		want   int
	}{
		{"first answer no", func(n *contract.LocalSettings) { n.StatisticsAsked, n.StatisticsEnabled = "2026-12-16", false }, 0},
		{"turned on", func(n *contract.LocalSettings) { n.StatisticsEnabled = true }, 0},
		{"another setting", func(n *contract.LocalSettings) { n.AutoConnect = !n.AutoConnect }, 0},
		{"turned off", func(n *contract.LocalSettings) { n.StatisticsEnabled = false }, 1},
		{"another setting while off", func(n *contract.LocalSettings) { n.AutoConnect = !n.AutoConnect }, 1},
		{"turned on again", func(n *contract.LocalSettings) { n.StatisticsEnabled = true }, 1},
		{"turned off again", func(n *contract.LocalSettings) { n.StatisticsEnabled = false }, 2},
	} {
		next := svc.Settings()
		step.change(&next)
		if err := svc.UpdateSettings(ctx, next); err != nil {
			t.Fatalf("%s: %v", step.name, err)
		}
		if calls != step.want {
			t.Fatalf("%s: OnStatsOff called %d times, want %d", step.name, calls, step.want)
		}
	}
}

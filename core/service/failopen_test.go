package service

import (
	"context"
	"runtime"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/failover"
)

func (s *Service) selected() string {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.engine == nil {
		return ""
	}
	return s.engine.Selected()
}

func (r *liveRig) allDown(down bool) {
	for _, p := range r.proxies {
		p.up.Store(!down)
	}
}

// Kill switch off: an outage of every route sends traffic direct, and the
// first route that answers takes it back.
func TestOutageGoesDirectOnlyWithoutKillSwitch(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	off := r.svc.Settings()
	off.KillSwitch = false
	if err := r.svc.UpdateSettings(context.Background(), off); err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	r.waitFor("primary", failover.ModePrimary, "vless-main")

	r.allDown(true)
	waitStatus(t, r.svc, "fail-open", func(st Status) bool {
		return st.Failover.Mode == failover.ModeReconnecting && st.FailOpen
	})
	if got := r.svc.selected(); got != configgen.TagDirect {
		t.Fatalf("an outage with the kill switch off must go direct, selected %q", got)
	}

	r.proxies["hy2-main"].up.Store(true)
	waitStatus(t, r.svc, "back on a route", func(st Status) bool { return !st.FailOpen && st.Failover.Active == "hy2-main" })
	if got := r.svc.selected(); got != "hy2-main" {
		t.Fatalf("a route that answers must take the traffic back, selected %q", got)
	}
}

func TestOutageBlocksWithKillSwitch(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	r.waitFor("primary", failover.ModePrimary, "vless-main")

	r.allDown(true)
	waitStatus(t, r.svc, "outage", func(st Status) bool { return st.Failover.Mode == failover.ModeReconnecting })
	time.Sleep(500 * time.Millisecond)
	if st := r.svc.Status(); st.FailOpen || r.svc.selected() == configgen.TagDirect {
		t.Fatalf("with the kill switch on nothing may go direct: %+v selected %q", st, r.svc.selected())
	}
}

// Restarting the engine again and again must not pile up goroutines. Not in
// parallel: it counts the goroutines of the whole process.
func TestRepeatedRestartsDoNotLeak(t *testing.T) {
	r := newLiveRig(t, nil)
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	waitStatus(t, r.svc, "VPN up", func(st Status) bool { return st.Connected })
	settle := func() int {
		time.Sleep(700 * time.Millisecond)
		runtime.GC()
		return runtime.NumGoroutine()
	}
	if err := r.svc.Reconnect(ctx); err != nil {
		t.Fatal(err)
	}
	before := settle()
	for range 8 {
		if err := r.svc.Reconnect(ctx); err != nil {
			t.Fatal(err)
		}
	}
	after := settle()
	if after > before+15 {
		t.Fatalf("goroutines grew from %d to %d over 8 restarts", before, after)
	}
	if st := r.svc.Status(); !st.Connected {
		t.Fatalf("still connected after the restarts: %+v", st)
	}
}

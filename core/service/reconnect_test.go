package service

import (
	"context"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/failover"
)

func (s *Service) running() (any, int) {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.engine, s.tunSlot
}

// A settings change that alters the tunnel hands over to a new engine on the
// other adapter; the VPN never reports itself down meanwhile, and the old
// adapter's traffic passes the kill switch until the new one has taken over.
func TestSettingsChangeRestartsWithoutAGap(t *testing.T) {
	t.Parallel()
	spy := &blockerSpy{}
	r := newLiveRigWith(t, nil, func(o *Options) { o.KillSwitch = spy.apply })
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	waitStatus(t, r.svc, "VPN up", func(st Status) bool { return st.Connected })
	r.waitFor("primary", failover.ModePrimary, "vless-main")
	oldEngine, oldSlot := r.svc.running()

	var dropped atomic.Bool
	stopWatch := make(chan struct{})
	var wg sync.WaitGroup
	wg.Add(1)
	go func() {
		defer wg.Done()
		for {
			select {
			case <-stopWatch:
				return
			default:
			}
			if !r.svc.Status().Connected {
				dropped.Store(true)
			}
			time.Sleep(2 * time.Millisecond)
		}
	}()

	// A new direct domain changes the tunnel; the pin that comes with it
	// holds on the new engine.
	next := r.svc.Settings()
	next.PinnedRoute = "vless-ingress"
	next.Rules = append(next.Rules, contract.LocalRule{Kind: contract.KindDomain, Value: "bank.example.com", Action: contract.ActionDirect})
	if err := r.svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}
	close(stopWatch)
	wg.Wait()

	newEngine, newSlot := r.svc.running()
	if newEngine == oldEngine || newSlot == oldSlot {
		t.Fatalf("expected a new engine on the other adapter: slot %d -> %d", oldSlot, newSlot)
	}
	if dropped.Load() {
		t.Fatal("the VPN reported itself down during a settings change")
	}
	spy.mu.Lock()
	sawBoth := false
	for _, c := range spy.calls {
		if c == "false " {
			t.Errorf("the kill switch came off during the restart: %v", spy.calls)
		}
		if c == "true "+configgen.TunName(0)+","+configgen.TunName(1) || c == "true "+configgen.TunName(1)+","+configgen.TunName(0) {
			sawBoth = true
		}
	}
	calls := append([]string(nil), spy.calls...)
	spy.mu.Unlock()
	if !sawBoth {
		t.Fatalf("both adapters must pass while they overlap: %v", calls)
	}
	if spy.last() != "true "+configgen.TunName(newSlot) {
		t.Fatalf("afterwards only the new adapter: %v", calls)
	}
	r.waitFor("pinned", failover.ModePinned, "vless-ingress")
}

// Switches the engine does not see apply without touching it.
func TestSettingsThatDoNotTouchTheTunnelKeepTheEngine(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	waitStatus(t, r.svc, "VPN up", func(st Status) bool { return st.Connected })
	before, _ := r.svc.running()
	next := r.svc.Settings()
	next.AutoConnect = !next.AutoConnect
	next.MeshAlways = !next.MeshAlways
	// The order of routes and the pin are the failover controller's, which
	// takes them as it runs.
	next.RouteOrder = []string{"trojan-main"}
	next.PinnedRoute = "vless-ingress"
	if err := r.svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}
	r.waitFor("pinned", failover.ModePinned, "vless-ingress")
	next = r.svc.Settings()
	next.PinnedRoute = ""
	if err := r.svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}
	r.waitFor("the new first route", failover.ModePrimary, "trojan-main")
	if after, _ := r.svc.running(); after != before {
		t.Fatal("auto-connect, the private-network switch, the order and the pin must not restart the VPN")
	}
}

// A restart begins on the route that worked, not on the dead primary.
func TestRestartStartsOnTheRouteThatWorked(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	waitStatus(t, r.svc, "VPN up", func(st Status) bool { return st.Connected })
	r.waitFor("primary", failover.ModePrimary, "vless-main")
	r.proxies["vless-main"].up.Store(false)
	r.waitFor("reserve", failover.ModeReserve, "vless-ingress")

	var seen []string
	var mu sync.Mutex
	build := r.svc.opts.Build
	r.svc.opts.Build = func(in configgen.Input) ([]byte, error) {
		mu.Lock()
		seen = append(seen, in.StartRoute)
		mu.Unlock()
		return build(in)
	}
	if err := r.svc.Reconnect(ctx); err != nil {
		t.Fatal(err)
	}
	mu.Lock()
	defer mu.Unlock()
	if len(seen) == 0 || seen[len(seen)-1] != "vless-ingress" {
		t.Fatalf("the new engine must start on the working reserve: %v", seen)
	}
}

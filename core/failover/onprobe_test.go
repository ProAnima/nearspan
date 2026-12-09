package failover

import (
	"context"
	"testing"
	"time"
)

// probeSeen is one OnProbe call.
type probeSeen struct {
	route string
	sec   int
	ok    bool
}

// TestOnProbeSeesEveryCountedProbe: every probe the controller counts -
// the start, the active route's checks, the idle routes' checks, the
// reconnect rounds - reaches OnProbe with its outcome, and the hook may be
// set without changing what the controller decides.
func TestOnProbeSeesEveryCountedProbe(t *testing.T) {
	var seen []probeSeen
	h := &harness{t: t, w: newWorld(), sw: &switches{}, now: t0}
	c, err := New(ladder, DefaultPolicy(), h.w, h.sw, Options{
		OnEvent: func(e Event) { h.events = append(h.events, e) },
		OnProbe: func(route string, at time.Time, latency time.Duration, err error) {
			if err == nil && latency != 40*time.Millisecond {
				t.Errorf("%s: latency %v, want the prober's 40ms", route, latency)
			}
			if err != nil && latency != 0 {
				t.Errorf("%s: a failed probe came with latency %v", route, latency)
			}
			seen = append(seen, probeSeen{route, int(at.Sub(t0) / time.Second), err == nil})
		},
	})
	if err != nil {
		t.Fatal(err)
	}
	h.c = c
	h.w.outage("vless-main", 60, 100)
	h.expect(0, ModePrimary, "vless-main")
	if len(seen) != len(ladder) {
		t.Fatalf("the start probes every route: %v", seen)
	}
	h.expect(70, ModeReserve, "vless-ingress")
	h.runUntil(200)

	// What the prober was asked is what the hook was told, probe by probe.
	if len(seen) != len(h.w.log) {
		t.Fatalf("hook saw %d probes, the prober answered %d:\n%v\n%v", len(seen), len(h.w.log), seen, h.w.log)
	}
	counts := map[string]int{}
	for _, p := range h.w.log {
		counts[p]++
	}
	failed := 0
	for _, s := range seen {
		key := s.route + "@" + itoa(s.sec)
		if counts[key] == 0 {
			t.Fatalf("hook saw %s, which the prober never answered", key)
		}
		counts[key]--
		if !s.ok {
			failed++
			if s.route != "vless-main" || s.sec < 60 || s.sec >= 100 {
				t.Fatalf("only vless-main failed, and only in its outage: %+v", s)
			}
		}
	}
	if failed < 3 {
		t.Fatalf("the three failures that moved the controller were not all seen: %d", failed)
	}
}

// TestOnProbeSkipsProbesOfAStoppedController: a probe cut short by the
// controller's context ending says nothing about the route and is not
// reported.
func TestOnProbeSkipsProbesOfAStoppedController(t *testing.T) {
	calls := 0
	ctx, cancel := context.WithCancel(context.Background())
	stopping := &cancellingProber{cancel: cancel}
	c, err := New(ladder, DefaultPolicy(), stopping, &switches{}, Options{
		OnProbe: func(string, time.Time, time.Duration, error) { calls++ },
	})
	if err != nil {
		t.Fatal(err)
	}
	c.Act(ctx, t0)
	if calls != 0 {
		t.Fatalf("probes of a stopped controller were reported: %d", calls)
	}
}

// cancellingProber ends the controller's context on the first probe.
type cancellingProber struct{ cancel context.CancelFunc }

func (p *cancellingProber) Probe(ctx context.Context, _ string) (time.Duration, error) {
	p.cancel()
	<-ctx.Done()
	return 0, ctx.Err()
}

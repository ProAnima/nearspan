package failover

import (
	"context"
	"errors"
	"sync"
	"testing"
	"time"
)

// paced is a prober whose answers depend on the virtual second: a latency,
// or an error when the function says so.
type paced struct {
	mu     sync.Mutex
	now    time.Time
	answer func(id string, sec int) (time.Duration, error)
}

func (p *paced) Probe(_ context.Context, id string) (time.Duration, error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.answer(id, int(p.now.Sub(t0)/time.Second))
}

func newPaced(t *testing.T, answer func(id string, sec int) (time.Duration, error)) (*Controller, *paced, *switches) {
	t.Helper()
	p := &paced{now: t0, answer: answer}
	sw := &switches{}
	c, err := New(ladder, DefaultPolicy(), p, sw, Options{})
	if err != nil {
		t.Fatal(err)
	}
	return c, p, sw
}

// runPaced acts at every due moment up to and including sec.
func runPaced(t *testing.T, c *Controller, p *paced, sec int) {
	t.Helper()
	end := at(sec)
	now := t0
	p.mu.Lock()
	now = p.now
	p.mu.Unlock()
	for i := 0; i < 100000; i++ {
		next := c.Next()
		if next.IsZero() || next.Before(now) {
			next = now
		}
		if next.After(end) {
			p.mu.Lock()
			p.now = end
			p.mu.Unlock()
			return
		}
		now = next
		p.mu.Lock()
		p.now = next
		p.mu.Unlock()
		c.Act(context.Background(), next)
	}
	t.Fatal("runner did not converge")
}

func routeStatus(t *testing.T, c *Controller, id string) RouteStatus {
	t.Helper()
	for _, r := range c.Snapshot().Routes {
		if r.ID == id {
			return r
		}
	}
	t.Fatalf("no route %s", id)
	return RouteStatus{}
}

var errDead = errors.New("timeout")

// A route that answers, but later than a choice waits, is up: the person
// sees it ready with its latency, not among the routes that do not answer.
// The choice goes to a route that answers in time.
func TestASlowRouteIsUpButNotChosen(t *testing.T) {
	c, p, sw := newPaced(t, func(id string, _ int) (time.Duration, error) {
		if id == "vless-main" {
			return 7 * time.Second, nil
		}
		return 40 * time.Millisecond, nil
	})
	runPaced(t, c, p, 0)
	if s := c.Snapshot(); s.Mode != ModeReserve || s.Active != "vless-ingress" {
		t.Fatalf("got %s on %q, want the reserve that answers in time", s.Mode, s.Active)
	}
	if r := routeStatus(t, c, "vless-main"); r.Health != HealthUp || r.Latency != 7*time.Second {
		t.Fatalf("the slow route: %+v, want up with its latency", r)
	}
	if log := sw.snapshot(); len(log) != 1 || log[0] != "vless-ingress" {
		t.Fatalf("switches %v", log)
	}
}

// When no route answers in time, a slow one carries the traffic instead of
// the VPN reconnecting with nothing to use.
func TestASlowRouteIsUsedWhenNothingAnswersInTime(t *testing.T) {
	c, p, _ := newPaced(t, func(id string, _ int) (time.Duration, error) {
		if id == "hy2-main" {
			return 6 * time.Second, nil
		}
		return 0, errDead
	})
	runPaced(t, c, p, 0)
	if s := c.Snapshot(); s.Mode != ModeReserve || s.Active != "hy2-main" {
		t.Fatalf("got %s on %q, want the slow route in use", s.Mode, s.Active)
	}
	if r := routeStatus(t, c, "vless-main"); r.Health != HealthDown {
		t.Fatalf("a route that does not answer: %+v, want down", r)
	}
}

// A higher route that keeps answering slowly is never returned to: it
// would fail the checks of the route in use and the VPN would go back and
// forth. Once it answers in time for long enough, it is.
func TestASlowHigherRouteIsReturnedToOnlyOnceItIsFast(t *testing.T) {
	c, p, _ := newPaced(t, func(id string, sec int) (time.Duration, error) {
		if id == "vless-main" && sec < 600 {
			return 6 * time.Second, nil
		}
		return 40 * time.Millisecond, nil
	})
	runPaced(t, c, p, 590)
	if s := c.Snapshot(); s.Active != "vless-ingress" {
		t.Fatalf("at 590s: on %q, want the reserve while the primary is slow", s.Active)
	}
	if r := routeStatus(t, c, "vless-main"); r.Health != HealthUp {
		t.Fatalf("the slow primary: %+v, want up", r)
	}
	runPaced(t, c, p, 600+5*60)
	if s := c.Snapshot(); s.Mode != ModePrimary || s.Active != "vless-main" {
		t.Fatalf("after the primary is fast again: %s on %q", s.Mode, s.Active)
	}
}

// The choice does not wait for a route that hangs: it takes a route that
// answered once ProbeTimeout has passed, and the hanging route's late answer
// still shows it as up.
func TestTheChoiceDoesNotWaitForAHangingRoute(t *testing.T) {
	release := make(chan struct{})
	g := &gate{fail: map[string]bool{}, hang: map[string]chan struct{}{"vless-main": release}}
	sw := &switches{}
	policy := DefaultPolicy()
	policy.ProbeTimeout, policy.StandbyTimeout = 100*time.Millisecond, 10*time.Second
	c, err := New(ladder, policy, g, sw, Options{})
	if err != nil {
		t.Fatal(err)
	}
	acted := make(chan struct{})
	go func() { c.Act(context.Background(), t0); close(acted) }()
	waitSwitch(t, sw, "vless-ingress")
	if r := routeStatus(t, c, "vless-main"); r.Health == HealthDown {
		t.Fatalf("a route still being checked is not down yet: %+v", r)
	}
	close(release)
	select {
	case <-acted:
	case <-time.After(5 * time.Second):
		t.Fatal("Act did not return after the last probe ended")
	}
	if r := routeStatus(t, c, "vless-main"); r.Health != HealthUp {
		t.Fatalf("the late answer: %+v, want up", r)
	}
	if s := c.Snapshot(); s.Active != "vless-ingress" {
		t.Fatalf("a late answer does not move the VPN: on %q", s.Active)
	}
}

// A route that hangs past StandbyTimeout is down, as before.
func TestARouteThatNeverAnswersIsDown(t *testing.T) {
	g := &gate{fail: map[string]bool{}, hang: map[string]chan struct{}{"vless-main": make(chan struct{})}}
	sw := &switches{}
	policy := DefaultPolicy()
	policy.ProbeTimeout, policy.StandbyTimeout = 50*time.Millisecond, 200*time.Millisecond
	c, err := New(ladder, policy, g, sw, Options{})
	if err != nil {
		t.Fatal(err)
	}
	c.Act(context.Background(), t0)
	if r := routeStatus(t, c, "vless-main"); r.Health != HealthDown {
		t.Fatalf("got %+v, want down", r)
	}
	if s := c.Snapshot(); s.Active != "vless-ingress" {
		t.Fatalf("on %q", s.Active)
	}
}

func TestStandbyTimeoutIsNeverShorterThanProbeTimeout(t *testing.T) {
	p := DefaultPolicy()
	p.StandbyTimeout = 0
	if got := p.standbyTimeout(); got != p.ProbeTimeout {
		t.Fatalf("zero: %v", got)
	}
	p.StandbyTimeout = time.Second
	if got := p.standbyTimeout(); got != p.ProbeTimeout {
		t.Fatalf("shorter: %v", got)
	}
	p.StandbyTimeout = -time.Second
	if p.validate() == nil {
		t.Fatal("a negative StandbyTimeout must be refused")
	}
}

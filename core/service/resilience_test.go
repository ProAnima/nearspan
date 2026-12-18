package service

import (
	"context"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/failover"
	"github.com/ProAnima/nearspan/core/traffic"
)

// gatedBuild wraps a rig's Build: it counts the engine starts and can hold
// one until released, as a slow adapter does.
type gatedBuild struct {
	inner  BuildFunc
	starts atomic.Int32
	hold   atomic.Pointer[chan struct{}]
}

func (g *gatedBuild) build(in configgen.Input) ([]byte, error) {
	// tunnelChanges renders configs to compare them, without a start route;
	// only real starts are counted and held.
	if in.StartRoute != "" || g.starts.Load() == 0 {
		g.starts.Add(1)
		if ch := g.hold.Load(); ch != nil {
			<-*ch
		}
	}
	return g.inner(in)
}

func gatedRig(t *testing.T, adjust func(*Options)) (*liveRig, *gatedBuild) {
	g := &gatedBuild{}
	r := newLiveRigWith(t, nil, func(o *Options) {
		g.inner = o.Build
		o.Build = g.build
		if adjust != nil {
			adjust(o)
		}
	})
	return r, g
}

func hasEvent(svc *Service, kind failover.EventKind) bool {
	_, events := svc.Traffic(0)
	for _, e := range events {
		if e.Kind == kind {
			return true
		}
	}
	return false
}

// While a start is under way the status says so: the app shows
// "connecting", not "no connection, retrying in 0 s".
func TestStatusSaysStartingWhileAStartIsUnderWay(t *testing.T) {
	t.Parallel()
	r, g := gatedRig(t, nil)
	hold := make(chan struct{})
	g.hold.Store(&hold)
	started := make(chan error, 1)
	go func() { started <- r.svc.Start(context.Background()) }()
	waitStatus(t, r.svc, "a start under way", func(st Status) bool {
		return st.Wanted && !st.Connected && st.Starting
	})
	close(hold)
	if err := <-started; err != nil {
		t.Fatal(err)
	}
	if st := r.svc.Status(); !st.Connected || st.Starting {
		t.Fatalf("up, and no longer starting: %+v", st)
	}
	// A start that failed and waits for its retry is not "starting".
	_ = r.svc.Stop()
	r.svc.mu.Lock()
	r.svc.want.Store(true)
	r.svc.scheduleRetryLocked()
	r.svc.mu.Unlock()
	if st := r.svc.Status(); st.Starting || st.NextRetryAt.IsZero() {
		t.Fatalf("waiting for a retry is not starting: %+v", st)
	}
}

// Off pressed while a restart (a settings change, a new config) waits for
// its turn or is under way: the restart does not bring the VPN back up.
// Whichever of the two gets its turn first, no engine is started again.
func TestOffDuringARestartStaysOff(t *testing.T) {
	t.Parallel()
	for _, platform := range []configgen.Platform{configgen.Windows, configgen.Android} {
		t.Run(string(platform), func(t *testing.T) {
			t.Parallel()
			r, g := gatedRig(t, func(o *Options) { o.Platform = platform })
			ctx := context.Background()
			for round := range 10 {
				if err := r.svc.Start(ctx); err != nil {
					t.Fatal(err)
				}
				starts := g.starts.Load()
				// Both wait behind an operation under way.
				r.svc.opMu.Lock()
				done := make(chan struct{}, 2)
				go func() { _ = r.svc.Stop(); done <- struct{}{} }()
				for r.svc.stopping.Load() == 0 {
					time.Sleep(time.Millisecond)
				}
				go func() { _ = r.svc.Reconnect(ctx); done <- struct{}{} }()
				time.Sleep(5 * time.Millisecond)
				r.svc.opMu.Unlock()
				<-done
				<-done
				if st := r.svc.Status(); st.Wanted || st.Connected {
					t.Fatalf("round %d: Off was pressed: wanted=%v connected=%v", round, st.Wanted, st.Connected)
				}
				if got := g.starts.Load(); got != starts {
					t.Fatalf("round %d: the restart started %d engine(s) after Off", round, got-starts)
				}
			}
		})
	}
}

// A restart with nothing pressed still restarts, on every platform.
func TestRestartWithoutOffComesBackUp(t *testing.T) {
	t.Parallel()
	for _, platform := range []configgen.Platform{configgen.Windows, configgen.Android} {
		t.Run(string(platform), func(t *testing.T) {
			t.Parallel()
			r, _ := gatedRig(t, func(o *Options) { o.Platform = platform })
			ctx := context.Background()
			if err := r.svc.Start(ctx); err != nil {
				t.Fatal(err)
			}
			before, _ := r.svc.running()
			if err := r.svc.Reconnect(ctx); err != nil {
				t.Fatal(err)
			}
			after, _ := r.svc.running()
			if st := r.svc.Status(); !st.Connected || !st.Wanted || after == before {
				t.Fatalf("a new engine runs: %+v", st)
			}
		})
	}
}

// ticked waits for a supervisor tick that read the clock at or after at.
func ticked(t *testing.T, svc *Service, at time.Time) {
	t.Helper()
	waitFor(t, "a supervisor tick", func() bool {
		svc.mu.Lock()
		defer svc.mu.Unlock()
		return !svc.lastTick.Before(at.Round(0))
	})
}

// wake moves the clock d ahead, as a sleep of the computer does, at the end
// of a supervisor tick: the next tick sees the jump. (A tick under way would
// count the jump as its own length, which is not a sleep; moving the clock
// once a tick was seen to start let a slow runner land the jump inside it.)
func wake(t *testing.T, svc *Service, c *clock, d time.Duration) {
	t.Helper()
	jumped := make(chan struct{})
	var once sync.Once
	f := func() { once.Do(func() { c.sleep(d); close(jumped) }) }
	svc.afterTick.Store(&f)
	defer svc.afterTick.Store(nil)
	select {
	case <-jumped:
	case <-time.After(10 * time.Second):
		t.Fatal("no supervisor tick ended")
	}
}

// clock is a wall clock that can jump ahead, as it does over a sleep.
type clock struct{ ahead atomic.Int64 }

func (c *clock) now() time.Time        { return time.Now().Add(time.Duration(c.ahead.Load())) }
func (c *clock) sleep(d time.Duration) { c.ahead.Add(int64(d)) }
func (c *clock) use(o *Options)        { o.Now = c.now }
func longBackoff(o *Options)           { o.RetryBackoff = []time.Duration{time.Hour} }
func both(fs ...func(*Options)) func(*Options) {
	return func(o *Options) {
		for _, f := range fs {
			f(o)
		}
	}
}

func countEvents(svc *Service) int {
	_, events := svc.Traffic(0)
	return len(events)
}

// After a sleep the timers from before it mean nothing: the active route is
// checked a moment after the wake instead of at its next interval, and a
// route that died in the sleep is left. Nothing else happens: a wake is not
// a network change, so nothing known is dropped, nothing is reselected and
// nothing is logged - a phone in doze wakes many times an hour.
//
// Not in parallel with other tests: wake needs the supervisor's ticks to be
// short, and on a loaded machine they are not.
func TestWakeFromSleepChecksTheActiveRoute(t *testing.T) {
	var c clock
	r := newLiveRigWith(t, nil, func(o *Options) {
		c.use(o)
		o.Policy = fastPolicy()
		o.Policy.CheckInterval = time.Hour // only a wake brings a check
		o.Policy.Recheck = 50 * time.Millisecond
	})
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	r.waitFor("primary", failover.ModePrimary, "vless-main")
	engine, _ := r.svc.running()
	events := countEvents(r.svc)

	// Wakes on a healthy route: one probe each and nothing to see.
	for range 3 {
		wake(t, r.svc, &c, 5*time.Minute)
		ticked(t, r.svc, c.now())          // the tick that saw the jump
		time.Sleep(300 * time.Millisecond) // the check resumeSettle later
	}
	if st := r.svc.Status(); st.Failover.Mode != failover.ModePrimary || st.Failover.Active != "vless-main" {
		t.Fatalf("wakes on a healthy route change nothing: %+v", st.Failover)
	}
	for _, route := range r.svc.Status().Failover.Routes {
		if route.Health != failover.HealthUp {
			t.Fatalf("what was known is kept: %+v", route)
		}
	}
	if now, _ := r.svc.running(); now != engine || countEvents(r.svc) != events || hasEvent(r.svc, failover.EventNetworkReset) {
		t.Fatalf("a wake is not a network change: %d new event(s)", countEvents(r.svc)-events)
	}

	// The primary dies. Without a wake nobody would know for an hour.
	r.set(false, "vless-main")
	time.Sleep(5 * supervisorTick)
	if f := r.svc.Status().Failover; f.Active != "vless-main" {
		t.Fatalf("no check is due yet: %+v", f)
	}
	wake(t, r.svc, &c, 10*time.Minute)
	r.waitFor("a reserve after the wake", failover.ModeReserve, "vless-ingress")
	if hasEvent(r.svc, failover.EventNetworkReset) {
		t.Fatal("found by a check of the active route, not by a reselection")
	}
}

// A start that failed before the sleep and was to be retried much later is
// retried on waking: the wait made sense for the old network only.
// Not in parallel, for the reason given above.
func TestWakeFromSleepRetriesAFailedStartAtOnce(t *testing.T) {
	var c clock
	var fail atomic.Int32
	fail.Store(1 << 20) // every attempt fails for now
	r := newLiveRigWith(t, &fail, both(c.use, longBackoff))
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	off := r.svc.Settings()
	off.AutoConnect = false
	if err := r.svc.UpdateSettings(ctx, off); err != nil {
		t.Fatal(err)
	}
	// The supervisor starts after the failed Start: none of its attempts can
	// then be in flight when the failures stop (a sleep used to wait for
	// one, and a slow runner outlasted it).
	if err := r.svc.Start(ctx); err == nil {
		t.Fatal("the first attempt was set up to fail")
	}
	waitStatus(t, r.svc, "a retry scheduled far ahead", func(st Status) bool {
		return st.Wanted && !st.Connected && !st.Starting && st.NextRetryAt.Sub(c.now()) > 30*time.Minute
	})
	go r.svc.RunSupervisor(ctx)
	fail.Store(0) // the next attempt would work, but it is an hour away
	time.Sleep(5 * supervisorTick)
	if st := r.svc.Status(); st.Connected || !st.Wanted {
		t.Fatalf("waiting an hour for the retry: %+v", st)
	}
	wake(t, r.svc, &c, time.Minute) // far less than the hour the retry waits
	waitStatus(t, r.svc, "connected right after the wake", func(st Status) bool { return st.Connected })
}

// A network that comes back after there was none is used at once; a change
// from one interface to another is given time to settle.
func TestNetworkComingBackIsUsedAtOnce(t *testing.T) {
	settle, back := netSettle, netBack
	netSettle, netBack = time.Hour, 20*time.Millisecond
	t.Cleanup(func() { netSettle, netBack = settle, back })
	r := newLiveRig(t, nil)
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	r.waitFor("primary", failover.ModePrimary, "vless-main")
	r.svc.mu.Lock()
	r.svc.netIface = "wifi"
	r.svc.mu.Unlock()

	r.svc.onDefaultInterface("") // the network is gone: settling
	r.svc.onDefaultInterface("mobile")
	waitStatus(t, r.svc, "routes re-checked when the network came back", func(Status) bool {
		return hasEvent(r.svc, failover.EventNetworkReset)
	})
}

// Real connections that all fail through the active route make the
// controller check it now, long before its next scheduled check.
func TestFailingConnectionsTriggerAnEarlyCheck(t *testing.T) {
	t.Parallel()
	r := newLiveRigWith(t, nil, func(o *Options) {
		o.Policy = fastPolicy()
		o.Policy.CheckInterval = time.Hour // only the passive signal can help
		o.Policy.Recheck = 50 * time.Millisecond
	})
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	r.waitFor("primary", failover.ModePrimary, "vless-main")
	r.set(false, "vless-main")
	now := time.Now()
	closed := func(path, dest string) {
		r.svc.connectionClosed(traffic.Record{Network: "tcp", Path: path, Dest: dest, Start: now, End: now.Add(time.Second)})
	}
	dests := []string{"a.example", "b.example", "c.example", "d.example"}
	// Failures elsewhere say nothing about the active route, and neither
	// does one destination that does not answer, however often it is tried.
	for i := range 10 {
		closed("direct", dests[i%len(dests)])
		closed("hy2-main", dests[i%len(dests)])
		closed("vless-main", "dead.example")
	}
	time.Sleep(300 * time.Millisecond)
	if f := r.svc.Status().Failover; f.Active != "vless-main" {
		t.Fatalf("no check without a real burst: %+v", f)
	}
	for _, dest := range dests {
		closed("vless-main", dest)
	}
	r.waitFor("switched on the passive signal", failover.ModeReserve, "vless-ingress")
}

// The same burst on a route that works (the probe answers) changes nothing.
func TestFailingConnectionsOnAHealthyRouteDoNotSwitch(t *testing.T) {
	t.Parallel()
	r := newLiveRigWith(t, nil, func(o *Options) {
		o.Policy = fastPolicy()
		o.Policy.CheckInterval = time.Hour
		o.Policy.Recheck = 50 * time.Millisecond
	})
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	r.waitFor("primary", failover.ModePrimary, "vless-main")
	events := countEvents(r.svc)
	now := time.Now()
	for _, dest := range []string{"a.example", "b.example", "c.example", "d.example"} {
		r.svc.connectionClosed(traffic.Record{Network: "tcp", Path: "vless-main", Dest: dest, Start: now, End: now.Add(time.Second)})
	}
	time.Sleep(500 * time.Millisecond)
	if f := r.svc.Status().Failover; f.Mode != failover.ModePrimary || f.Active != "vless-main" || countEvents(r.svc) != events {
		t.Fatalf("the route answered its check: %+v", f)
	}
}

func TestFailureWatch(t *testing.T) {
	t.Parallel()
	t0 := time.Date(2026, 11, 28, 12, 0, 0, 0, time.UTC)
	at := func(sec int) time.Time { return t0.Add(time.Duration(sec) * time.Second) }
	quick := time.Second
	dest := func(i int) string { return string(rune('a'+i%26)) + ".example" }
	var got int64 // bytes that have come back through the route
	received := func() int64 { return got }
	fail := func(w *failureWatch, sec, d int) bool { return w.note(at(sec), dest(d), false, quick, received) }

	var w failureWatch
	for i := range failBurst - 1 {
		if fail(&w, i, i) {
			t.Fatalf("failure %d is not a burst yet", i+1)
		}
	}
	if !fail(&w, failBurst, failBurst) {
		t.Fatal("the burst must be reported")
	}
	// Reported once; more failures right after do not report again.
	for i := range failBurst * 2 {
		if fail(&w, failBurst+1+i%3, i) {
			t.Fatal("at most one report per reportGap")
		}
	}
	// After the gap a new burst reports again.
	later := failBurst + 1 + int(reportGap/time.Second)
	reported := false
	for i := range failBurst {
		reported = fail(&w, later+i, i) || reported
	}
	if !reported {
		t.Fatal("a new burst after the gap must be reported")
	}

	// One connection that got an answer clears the count.
	w.reset()
	for i := range failBurst - 1 {
		fail(&w, i, i)
	}
	w.note(at(failBurst), dest(9), true, quick, received)
	if fail(&w, failBurst+1, failBurst) {
		t.Fatal("a success in between resets the burst")
	}

	// Failures spread wider than the window are not a burst.
	w.reset()
	for i := range failBurst * 2 {
		if fail(&w, i*int(failWindow/time.Second), i) {
			t.Fatal("slow, scattered failures are not a burst")
		}
	}

	// A long-lived connection that got nothing was idle, not refused.
	w.reset()
	for i := range failBurst * 2 {
		if w.note(at(i), dest(i), false, failQuick+time.Second, received) {
			t.Fatal("idle connections do not count")
		}
	}

	// One destination that does not answer is that destination's trouble
	// (a dead site, a tracker sent to 0.0.0.0), however often it is tried;
	// two are not enough either.
	w.reset()
	for i := range failBurst * 5 {
		if fail(&w, i/2, i%(failDests-1)) {
			t.Fatalf("%d destination(s) are not the route", failDests-1)
		}
	}
	// A third one makes it a burst.
	if !fail(&w, failBurst*5/2, failDests) {
		t.Fatal("enough different destinations make a burst")
	}

	// Good connections do not close: they are long-lived. Bytes coming back
	// on any of them since the burst began show the route works, and the
	// burst is dropped, not kept for the next failure to complete.
	w.reset()
	for i := range failBurst - 1 {
		fail(&w, i, i)
	}
	got += 4096 // a download going on next to the failures
	if fail(&w, failBurst, failBurst) {
		t.Fatal("the route answers other connections: no report")
	}
	if fail(&w, failBurst+1, failBurst+1) {
		t.Fatal("the count starts afresh after that")
	}
	// With nothing coming back any more the next full burst is reported.
	reported = false
	for i := range failBurst {
		reported = fail(&w, failBurst+2+i, i) || reported
	}
	if !reported {
		t.Fatal("a burst with nothing answered is reported")
	}
}

// Android took the VPN interface away (another VPN app, or "Disconnect" in
// the system settings): the VPN goes off instead of staying "connected" on
// a dead interface, nothing retries, and the always-on private network -
// it needs the same interface - stays down until the user asks again.
func TestRevokedVPNGoesOffAndStaysOff(t *testing.T) {
	t.Parallel()
	r := newLiveRigWith(t, nil, func(o *Options) { o.Platform = configgen.Android })
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	always := r.svc.Settings()
	always.MeshAlways = true
	if err := r.svc.UpdateSettings(ctx, always); err != nil {
		t.Fatal(err)
	}
	go r.svc.RunSupervisor(ctx)
	r.waitFor("primary", failover.ModePrimary, "vless-main")

	if err := r.svc.VPNRevoked(); err != nil {
		t.Fatal(err)
	}
	time.Sleep(5 * supervisorTick) // a few supervisor ticks
	if st := r.svc.Status(); st.Connected || st.Wanted || st.MeshOnly {
		t.Fatalf("revoked: everything is off and stays off: %+v", st)
	}
	// The user turns the VPN on again: the interface may be opened.
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	waitStatus(t, r.svc, "connected again", func(st Status) bool { return st.Connected })
	// And off by the app's own button, the always-on network comes back.
	if err := r.svc.Stop(); err != nil {
		t.Fatal(err)
	}
	waitStatus(t, r.svc, "private network alone", func(st Status) bool { return st.MeshOnly })
}

// The platform is told when the core starts and stops having (or wanting)
// a tunnel: Android keeps its foreground service exactly that long.
func TestHoldFollowsTheTunnel(t *testing.T) {
	t.Parallel()
	var hold atomic.Int32 // -1 nothing yet, 0 released, 1 held
	hold.Store(-1)
	r := newLiveRigWith(t, nil, func(o *Options) {
		o.Platform = configgen.Android
		o.OnHold = func(h bool) {
			if h {
				hold.Store(1)
			} else {
				hold.Store(0)
			}
		}
	})
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	off := r.svc.Settings()
	off.AutoConnect, off.MeshAlways = false, false
	if err := r.svc.UpdateSettings(ctx, off); err != nil {
		t.Fatal(err)
	}
	want := func(what string, v int32) {
		t.Helper()
		deadline := time.Now().Add(5 * time.Second)
		for hold.Load() != v {
			if time.Now().After(deadline) {
				t.Fatalf("%s: hold = %d, want %d", what, hold.Load(), v)
			}
			time.Sleep(20 * time.Millisecond)
		}
	}
	go r.svc.RunSupervisor(ctx)
	want("nothing on at start", 0)
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	want("VPN on", 1)
	if err := r.svc.Stop(); err != nil {
		t.Fatal(err)
	}
	want("VPN off, no private network", 0)
	always := r.svc.Settings()
	always.MeshAlways = true
	if err := r.svc.UpdateSettings(ctx, always); err != nil {
		t.Fatal(err)
	}
	want("the always-on private network", 1)
	if err := r.svc.VPNRevoked(); err != nil {
		t.Fatal(err)
	}
	want("revoked", 0)
}

// Off during a slow start and then On again: the Off that was still waiting
// for its turn finds the VPN wanted and leaves it alone. Whichever of the
// two gets its turn first, the engine that came up is not taken down and
// started again.
func TestOnAfterOffKeepsTheVPNThatCameUp(t *testing.T) {
	t.Parallel()
	r, g := gatedRig(t, nil)
	ctx := context.Background()
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	for round := range 10 {
		engine, _ := r.svc.running()
		starts := g.starts.Load()
		// Both presses wait behind the operation under way (the slow start).
		r.svc.opMu.Lock()
		done := make(chan struct{}, 2)
		go func() { _ = r.svc.Stop(); done <- struct{}{} }()
		for r.svc.stopping.Load() == 0 || r.svc.want.Load() {
			time.Sleep(time.Millisecond)
		}
		go func() { _ = r.svc.Start(ctx); done <- struct{}{} }()
		for !r.svc.want.Load() {
			time.Sleep(time.Millisecond)
		}
		time.Sleep(5 * time.Millisecond)
		r.svc.opMu.Unlock()
		<-done
		<-done
		now, _ := r.svc.running()
		if st := r.svc.Status(); !st.Wanted || !st.Connected || now != engine || g.starts.Load() != starts {
			t.Fatalf("round %d: On was pressed last and the VPN was up: wanted=%v connected=%v restarted=%v",
				round, st.Wanted, st.Connected, now != engine || g.starts.Load() != starts)
		}
	}
	// Off pressed last still turns it off.
	if err := r.svc.Stop(); err != nil {
		t.Fatal(err)
	}
	if st := r.svc.Status(); st.Wanted || st.Connected {
		t.Fatalf("Off pressed last: %+v", st)
	}
}

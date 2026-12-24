package service

import (
	"context"
	"errors"
	"sync/atomic"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/engine"
)

// stuckRig is a live rig whose starts and stops hang on demand, as calls into
// a network driver do. Everything held is let go of when the test ends.
type stuckRig struct {
	*liveRig
	spy    *blockerSpy
	closed atomic.Int32 // engines whose stop returned
	// stuckStart, stuckStop: which of them hang now (by adapter, any stop).
	stuckStart func(slot int) bool
	stuckStop  atomic.Bool
	free       chan struct{}
}

func newStuckRig(t *testing.T, stuckStart func(slot int) bool) *stuckRig {
	t.Helper()
	r := &stuckRig{spy: &blockerSpy{}, free: make(chan struct{}), stuckStart: stuckStart}
	r.liveRig = newLiveRigWith(t, nil, func(o *Options) {
		o.KillSwitch = r.spy.apply
		build := o.Build
		o.Build = func(in configgen.Input) ([]byte, error) {
			if r.stuckStart != nil && r.stuckStart(in.TunSlot) {
				<-r.free
			}
			return build(in)
		}
	})
	r.svc.limits = engineLimits{
		start: 2 * time.Second, startMax: 4 * time.Second, off: 200 * time.Millisecond, exit: 100 * time.Millisecond,
		close: 300 * time.Millisecond, closeExit: 200 * time.Millisecond,
		shutdown: 3 * time.Second, release: time.Second,
	}
	stop := r.svc.stopEngine
	r.svc.stopEngine = func(eng *engine.Engine) error {
		if r.stuckStop.Load() {
			<-r.free
		}
		err := stop(eng)
		r.closed.Add(1)
		return err
	}
	// After the rig's own Shutdown would be too late: it runs last.
	t.Cleanup(r.letGo)
	return r
}

func (r *stuckRig) letGo() {
	select {
	case <-r.free:
	default:
		close(r.free)
	}
}

// within fails the test when fn takes longer than limit.
func within(t *testing.T, limit time.Duration, what string, fn func()) {
	t.Helper()
	done := make(chan struct{})
	go func() { defer close(done); fn() }()
	select {
	case <-done:
	case <-time.After(limit):
		t.Fatalf("%s did not return in %s", what, limit)
	}
}

func eventually(t *testing.T, what string, ok func() bool) {
	t.Helper()
	for deadline := time.Now().Add(15 * time.Second); time.Now().Before(deadline); time.Sleep(20 * time.Millisecond) {
		if ok() {
			return
		}
	}
	t.Fatalf("timed out waiting for %s", what)
}

// On 24 December 2026 an update stopped a core whose adapter Windows did not
// remove. The process stayed, and so did its block of the internet.
func TestShutdownLiftsTheKillSwitchThoughAnEngineDoesNotStop(t *testing.T) {
	t.Parallel()
	r := newStuckRig(t, nil)
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	_, slot := r.svc.running()
	r.spy.waitLast(t, "true "+configgen.TunName(slot))
	r.stuckStop.Store(true)
	within(t, 5*time.Second, "Shutdown", func() { _ = r.svc.Shutdown() })
	if r.spy.last() != "false " {
		t.Fatalf("the internet stays blocked by a core that is gone: %v", r.spy.calls)
	}
	// Nothing left running in this process puts it back.
	r.svc.applyKillSwitch()
	if r.spy.last() != "false " {
		t.Fatalf("the blocker came back after the stop: %v", r.spy.calls)
	}
	if !r.svc.want.Load() {
		t.Fatal("a stop of the core is not the user's Off")
	}
}

func TestShutdownDoesNotWaitForAHungStart(t *testing.T) {
	t.Parallel()
	r := newStuckRig(t, func(int) bool { return true })
	r.svc.limits.start, r.svc.limits.startMax = time.Minute, time.Minute
	started := make(chan error, 1)
	go func() { started <- r.svc.Start(context.Background()) }()
	eventually(t, "the start", func() bool { return r.svc.Status().Starting })
	r.spy.waitLast(t, "true ")
	within(t, 5*time.Second, "Shutdown", func() {
		if err := r.svc.Shutdown(); err != nil {
			t.Errorf("shutdown: %v", err)
		}
	})
	if r.spy.last() != "false " {
		t.Fatalf("the internet stays blocked: %v", r.spy.calls)
	}
	if err := <-started; !errors.Is(err, errStartStuck) {
		t.Fatalf("the start given up on: %v", err)
	}
	// Nothing starts in a core that is stopping.
	if err := r.svc.Start(context.Background()); !errors.Is(err, errClosing) {
		t.Fatalf("a start after the stop: %v", err)
	}
	// The engine that comes up after all is stopped: nobody else would.
	r.letGo()
	eventually(t, "the late engine to be stopped", func() bool { return r.closed.Load() == 1 && !r.svc.stuck.any() })
}

func TestHungBlockerDoesNotHoldTheStop(t *testing.T) {
	t.Parallel()
	r := newStuckRig(t, nil)
	hang := atomic.Bool{}
	r.svc.opts.KillSwitch = func(on bool, ifaces []string) error {
		if hang.Load() {
			<-r.free
		}
		return r.spy.apply(on, ifaces)
	}
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	hang.Store(true)
	within(t, 5*time.Second, "Shutdown", func() {
		if err := r.svc.Shutdown(); err == nil {
			t.Error("a blocker that did not come off must be reported")
		}
	})
}

func TestHungStartMovesToTheOtherAdapter(t *testing.T) {
	t.Parallel()
	r := newStuckRig(t, func(slot int) bool { return slot == 0 })
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	st := r.svc.Status()
	if _, slot := r.svc.running(); slot != 1 || !st.Connected || st.AdapterStuck {
		t.Fatalf("slot %d, status %+v", slot, st)
	}
	if !r.svc.stuck.has(configgen.TunName(0)) || r.svc.stuck.has(configgen.TunName(1)) {
		t.Fatalf("held: %v", r.svc.stuck.names)
	}
	// Off and on again: the held adapter is not waited for a second time.
	if err := r.svc.Stop(); err != nil {
		t.Fatal(err)
	}
	within(t, 1500*time.Millisecond, "the second start", func() {
		if err := r.svc.Start(context.Background()); err != nil {
			t.Error(err)
		}
	})
	if _, slot := r.svc.running(); slot != 1 {
		t.Fatalf("started on the held adapter: slot %d", slot)
	}
}

func TestBothAdaptersHeldIsSaidAndEnds(t *testing.T) {
	t.Parallel()
	r := newStuckRig(t, nil)
	hang := atomic.Bool{}
	hang.Store(true)
	r.stuckStart = func(int) bool { return hang.Load() }
	r.svc.limits.start = 300 * time.Millisecond
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	if err := r.svc.Start(ctx); !stuckError(err) {
		t.Fatalf("start: %v", err)
	}
	st := r.svc.Status()
	if !st.AdapterStuck || !st.Blocking || st.LastError == "" {
		t.Fatalf("the app must be able to say why the internet is held: %+v", st)
	}
	// Off opens the internet at once, and is not an error any more.
	within(t, 2*time.Second, "Stop", func() {
		if err := r.svc.Stop(); err != nil {
			t.Error(err)
		}
	})
	if st := r.svc.Status(); st.AdapterStuck || st.Blocking || st.LastError != "" || r.spy.last() != "false " {
		t.Fatalf("after Off: %+v, blocker %v", st, r.spy.calls)
	}
	// Once the system lets go, the VPN comes up by itself.
	if err := r.svc.Start(ctx); !errors.Is(err, errAdapterHeld) {
		t.Fatalf("both adapters are held: %v", err)
	}
	hang.Store(false)
	go r.svc.RunSupervisor(ctx)
	r.letGo()
	waitStatus(t, r.svc, "the VPN", func(st Status) bool { return st.Connected && !st.AdapterStuck })
}

func TestOffDoesNotWaitForAHungStart(t *testing.T) {
	t.Parallel()
	r := newStuckRig(t, func(int) bool { return true })
	r.svc.limits.start, r.svc.limits.startMax = time.Minute, time.Minute
	started := make(chan error, 1)
	go func() { started <- r.svc.Start(context.Background()) }()
	eventually(t, "the start", func() bool { return r.svc.Status().Starting })
	within(t, 5*time.Second, "Stop", func() {
		if err := r.svc.Stop(); err != nil {
			t.Error(err)
		}
	})
	<-started
	if st := r.svc.Status(); st.Wanted || st.Blocking || st.LastError != "" || r.spy.last() != "false " {
		t.Fatalf("after Off: %+v, blocker %v", st, r.spy.calls)
	}
}

func TestHungStopKeepsItsAdapterOutOfUse(t *testing.T) {
	t.Parallel()
	r := newStuckRig(t, nil)
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	_, first := r.svc.running()
	r.stuckStop.Store(true)
	within(t, 5*time.Second, "Stop", func() { _ = r.svc.Stop() })
	if !r.svc.stuck.has(configgen.TunName(first)) {
		t.Fatalf("held: %v", r.svc.stuck.names)
	}
	r.stuckStop.Store(false)
	for range 2 { // the slots alternate: the second start would be on it
		if err := r.svc.Start(context.Background()); err != nil {
			t.Fatal(err)
		}
		if _, slot := r.svc.running(); slot == first {
			t.Fatal("started on the adapter of an engine that has not stopped")
		}
		if err := r.svc.Stop(); err != nil {
			t.Fatal(err)
		}
	}
	r.letGo()
	eventually(t, "the adapter to be free", func() bool { return !r.svc.stuck.any() })
}

// Phones have one adapter, which carries the private network too.
func TestStuckAdapterOnAPhoneIsEverybodys(t *testing.T) {
	t.Parallel()
	for _, p := range []configgen.Platform{configgen.Android, configgen.IOS} {
		s := &Service{opts: Options{Platform: p}}
		if s.vpnAdapter(0) != s.vpnAdapter(1) || s.meshAdapter() != s.vpnAdapter(0) {
			t.Errorf("%s: %q %q %q", p, s.vpnAdapter(0), s.vpnAdapter(1), s.meshAdapter())
		}
	}
	for _, p := range []configgen.Platform{configgen.Windows, configgen.Linux} {
		s := &Service{opts: Options{Platform: p}}
		if s.meshAdapter() == s.vpnAdapter(0) || s.meshAdapter() == s.vpnAdapter(1) {
			t.Errorf("%s: the private network has an adapter of its own", p)
		}
	}
}

func TestSlowComputerGetsMoreTime(t *testing.T) {
	t.Parallel()
	for slow, want := range []time.Duration{time.Minute, 2 * time.Minute, 4 * time.Minute, 4 * time.Minute} {
		if got := defaultLimits.startFor(int32(slow)); got != want {
			t.Errorf("after %d: %s, want %s", slow, got, want)
		}
	}
	if l := defaultLimits; l.exit+2*l.closeExit > l.shutdown {
		t.Error("two engines cannot stop within the shutdown's limit")
	}
}

func TestPanicOfAStartIsAnError(t *testing.T) {
	t.Parallel()
	r := newStuckRig(t, func(int) bool { panic("driver") })
	if err := r.svc.Start(context.Background()); err == nil {
		t.Fatal("started")
	}
	if r.svc.stuck.any() {
		t.Fatal("nothing is stuck after a panic")
	}
}

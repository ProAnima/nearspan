package service

import (
	"context"
	"math/rand"
	"sync"
	"sync/atomic"
	"testing"
	"time"
)

// Rapid on/off presses, several at once (the window, the tray, a retry),
// with the supervisor running: whatever the interleaving, the last press
// wins - the VPN ends on exactly when it was last turned on, the kill
// switch ends on only then, and nothing is left running behind it.
func TestRapidOnOffPressesEndInTheLastChoice(t *testing.T) {
	t.Parallel()
	var ksOn atomic.Bool
	r := newLiveRigWith(t, nil, func(o *Options) {
		o.KillSwitch = func(on bool, _ []string) error {
			ksOn.Store(on)
			return nil
		}
		o.TunRetryDelay = 5 * time.Millisecond
	})
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	rng := rand.New(rand.NewSource(1))

	settled := func(round int, want bool) {
		t.Helper()
		deadline := time.Now().Add(5 * time.Second)
		for {
			st := r.svc.Status()
			if st.Wanted == want && st.Connected == want && ksOn.Load() == want {
				return
			}
			if time.Now().After(deadline) {
				t.Fatalf("round %d: want %v, got wanted=%v connected=%v killSwitch=%v",
					round, want, st.Wanted, st.Connected, ksOn.Load())
			}
			time.Sleep(10 * time.Millisecond)
		}
	}

	for round := range 8 {
		// A burst of presses from several places at once.
		presses := make([]bool, 10)
		delays := make([]time.Duration, 10)
		for i := range presses {
			presses[i] = rng.Intn(2) == 0
			delays[i] = time.Duration(rng.Intn(4)) * time.Millisecond
		}
		var wg sync.WaitGroup
		for i, on := range presses {
			wg.Add(1)
			go func() {
				defer wg.Done()
				time.Sleep(delays[i])
				if on {
					_ = r.svc.Start(ctx)
				} else {
					_ = r.svc.Stop()
				}
			}()
		}
		wg.Wait()
		// Whatever the burst left, the state is consistent: the VPN runs
		// exactly when it is wanted, and so does the kill switch.
		st := r.svc.Status()
		settled(round, st.Wanted)
		// Then one last press decides.
		final := round%2 == 0
		if final {
			_ = r.svc.Start(ctx)
		} else {
			_ = r.svc.Stop()
		}
		settled(round, final)
	}
}

// The Start/Stop race itself: a Stop that ran while a Start waited for its
// turn must not be undone by that Start.
func TestStopWhileStartWaitsWins(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	ctx := context.Background()
	for range 20 {
		// Hold the operation lock, as a slow engine start does.
		r.svc.opMu.Lock()
		started := make(chan struct{})
		go func() {
			close(started)
			_ = r.svc.Start(ctx)
		}()
		<-started
		time.Sleep(5 * time.Millisecond) // Start has set its intent and waits
		stopped := make(chan struct{})
		go func() { _ = r.svc.Stop(); close(stopped) }()
		time.Sleep(5 * time.Millisecond) // Stop has set its intent and waits too
		r.svc.opMu.Unlock()
		<-stopped
		time.Sleep(20 * time.Millisecond)
		if st := r.svc.Status(); st.Wanted || st.Connected {
			t.Fatalf("the user pressed Off last: wanted=%v connected=%v", st.Wanted, st.Connected)
		}
	}
}

package engine

import (
	"context"
	"sync"
	"sync/atomic"
	"testing"
	"time"
)

// Controllers that probe one route at once share one probe; one that asks
// after it ended gets a probe of its own (how the route is now).
func TestProbesOfARouteAreShared(t *testing.T) {
	var calls atomic.Int32
	release := make(chan struct{})
	e := &Engine{probeFn: func(ctx context.Context, id string) (time.Duration, error) {
		calls.Add(1)
		<-release
		return 40 * time.Millisecond, nil
	}}
	running := func(id string) bool {
		e.probeMu.Lock()
		defer e.probeMu.Unlock()
		return e.probes[id] != nil
	}

	var wg sync.WaitGroup
	for i := 0; i < 3; i++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			if d, err := e.Probe(context.Background(), "hy2-main"); err != nil || d != 40*time.Millisecond {
				t.Errorf("a shared probe: %v %v", d, err)
			}
		}()
	}
	for !running("hy2-main") {
		time.Sleep(time.Millisecond)
	}
	time.Sleep(20 * time.Millisecond) // the others are waiting on it now
	close(release)
	wg.Wait()
	if n := calls.Load(); n != 1 {
		t.Fatalf("three at once: %d probes", n)
	}
	if _, err := e.Probe(context.Background(), "hy2-main"); err != nil || calls.Load() != 2 {
		t.Fatalf("after it ended, a probe of its own: %d probes", calls.Load())
	}

	// A waiter that gives up leaves at once; after ForgetProbes the next
	// caller does not wait for a probe of the old network.
	block := make(chan struct{})
	e.probeFn = func(ctx context.Context, id string) (time.Duration, error) {
		calls.Add(1)
		if id == "slow" && calls.Load() == 3 {
			<-block
		}
		return 0, nil
	}
	go func() { _, _ = e.Probe(context.Background(), "slow") }()
	for !running("slow") {
		time.Sleep(time.Millisecond)
	}
	ctx, cancel := context.WithTimeout(context.Background(), 20*time.Millisecond)
	defer cancel()
	if _, err := e.Probe(ctx, "slow"); err == nil {
		t.Fatal("a waiter past its deadline")
	}
	e.ForgetProbes()
	if _, err := e.Probe(context.Background(), "slow"); err != nil || calls.Load() != 4 {
		t.Fatalf("a new probe after a change of network: %d", calls.Load())
	}
	close(block)
}

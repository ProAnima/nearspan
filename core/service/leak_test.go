package service

import (
	"context"
	"runtime"
	"testing"
	"time"
)

// Turning the VPN on and off many times leaves nothing behind: no
// goroutines pile up (each would hold sockets and memory), and a cycle
// stays fast. Not in parallel: it counts the goroutines of the whole
// process, and times the cycles.
func TestOnOffCyclesLeakNothing(t *testing.T) {
	r := newLiveRig(t, nil)
	ctx := context.Background()
	cycle := func() time.Duration {
		start := time.Now()
		if err := r.svc.Start(ctx); err != nil {
			t.Fatal(err)
		}
		if err := r.svc.Stop(); err != nil {
			t.Fatal(err)
		}
		return time.Since(start)
	}
	settle := func() int {
		n := runtime.NumGoroutine()
		for range 40 {
			time.Sleep(50 * time.Millisecond)
			runtime.GC()
			if m := runtime.NumGoroutine(); m >= n {
				n = m
				break
			} else {
				n = m
			}
		}
		return runtime.NumGoroutine()
	}
	// Warm up: pools and lazy initialisation settle in the first cycles.
	for range 3 {
		cycle()
	}
	before := settle()
	var slowest time.Duration
	const cycles = 25
	for range cycles {
		if d := cycle(); d > slowest {
			slowest = d
		}
	}
	after := settle()
	t.Logf("goroutines: %d before, %d after %d cycles; slowest cycle %s", before, after, cycles, slowest.Round(time.Millisecond))
	if after > before+5 {
		t.Fatalf("goroutines pile up: %d before, %d after %d on/off cycles", before, after, cycles)
	}
	if slowest > 3*time.Second {
		t.Fatalf("an on/off cycle took %s", slowest)
	}
}

package service

import (
	"context"
	"runtime"
	"slices"
	"testing"
	"time"
)

// Turning the VPN on and off many times leaves nothing behind: no
// goroutines pile up (each would hold sockets and memory), and a cycle
// stays fast. Not in parallel: it counts the goroutines of the whole
// process, and times the cycles. The time is judged by the median cycle (a
// cycle that waits for a timeout each time is slow every time), with a
// wide bound on the slowest for a hang: one cycle of a loaded machine took
// 4.8 s where they take about 0.1 s alone.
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
	const cycles = 25
	took := make([]time.Duration, 0, cycles)
	for range cycles {
		took = append(took, cycle())
	}
	after := settle()
	slices.Sort(took)
	median, slowest := took[cycles/2], took[cycles-1]
	t.Logf("goroutines: %d before, %d after %d cycles; cycles take %s, the slowest %s",
		before, after, cycles, median.Round(time.Millisecond), slowest.Round(time.Millisecond))
	if after > before+5 {
		t.Fatalf("goroutines pile up: %d before, %d after %d on/off cycles", before, after, cycles)
	}
	if median > time.Second {
		t.Fatalf("an on/off cycle takes %s", median)
	}
	if slowest > 15*time.Second {
		t.Fatalf("an on/off cycle took %s", slowest)
	}
}

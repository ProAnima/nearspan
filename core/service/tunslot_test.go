package service

import (
	"context"
	"errors"
	"sync"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
)

// A quick off-on on Windows: the adapter just stopped is still being
// removed (busy for minutes next to another VPN app), so the next start
// takes the other one at once instead of failing and closing the internet
// behind the kill switch. Not in parallel: it times a start, which other
// tests' engines would slow down.
func TestQuickOffOnUsesTheFreeAdapter(t *testing.T) {
	var mu sync.Mutex
	busy := map[int]bool{}
	var slots []int
	r := newLiveRigWith(t, nil, func(o *Options) {
		build := o.Build
		o.TunRetryDelay = 10 * time.Millisecond
		o.Build = func(in configgen.Input) ([]byte, error) {
			mu.Lock()
			defer mu.Unlock()
			slots = append(slots, in.TunSlot)
			if busy[in.TunSlot] {
				return nil, errors.New("start inbound/tun[tun-in]: configure tun interface: The system cannot find the file specified.")
			}
			return build(in)
		}
	})
	ctx := context.Background()
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	first := r.svc.tunSlot

	// Off: Windows keeps that adapter busy for a while.
	if err := r.svc.Stop(); err != nil {
		t.Fatal(err)
	}
	mu.Lock()
	busy[first] = true
	slots = nil
	mu.Unlock()

	start := time.Now()
	if err := r.svc.Start(ctx); err != nil {
		t.Fatalf("on again: %v", err)
	}
	if got := r.svc.tunSlot; got == first {
		t.Fatalf("the busy adapter %d must be left alone, got %d", first, got)
	}
	mu.Lock()
	tried := append([]int(nil), slots...)
	mu.Unlock()
	if len(tried) != 1 || time.Since(start) > 2*time.Second {
		t.Fatalf("straight to the free adapter, no waiting: tried %v in %s", tried, time.Since(start))
	}

	// Both busy for a moment (a swap left the other one behind): a fresh
	// start alternates until one frees up.
	if err := r.svc.Stop(); err != nil {
		t.Fatal(err)
	}
	mu.Lock()
	busy[0], busy[1] = true, true
	mu.Unlock()
	go func() {
		time.Sleep(15 * time.Millisecond)
		mu.Lock()
		busy[0], busy[1] = false, false
		mu.Unlock()
	}()
	if err := r.svc.Start(ctx); err != nil {
		t.Fatalf("starts once an adapter frees up: %v", err)
	}
	if st := r.svc.Status(); !st.Wanted {
		t.Fatalf("wanted: %+v", st)
	}
}

package rdp

import (
	"context"
	"sync"
	"sync/atomic"
	"testing"
	"time"
)

type countingManager struct {
	calls   atomic.Int32
	allowed atomic.Bool
}

func (m *countingManager) Status(context.Context, string) (Status, error) {
	m.calls.Add(1)
	time.Sleep(20 * time.Millisecond) // a slow check, like the real one
	return Status{Allowed: m.allowed.Load()}, nil
}

func (m *countingManager) Allow(context.Context, string) error {
	m.allowed.Store(true)
	return nil
}

func (m *countingManager) Disallow(context.Context) error     { return nil }
func (m *countingManager) CloseBuiltin(context.Context) error { return nil }

func TestStatusIsWorkedOutOncePerTTL(t *testing.T) {
	m := &countingManager{}
	c := Cached(m, time.Minute).(*cached)
	now := time.Unix(1000, 0)
	c.now = func() time.Time { return now }
	ctx := context.Background()

	var wg sync.WaitGroup
	for range 8 {
		wg.Add(1)
		go func() { defer wg.Done(); _, _ = c.Status(ctx, `PC\me`) }()
	}
	wg.Wait()
	if n := m.calls.Load(); n != 1 {
		t.Fatalf("callers at the same time share one check, got %d", n)
	}
	if _, _ = c.Status(ctx, `PC\other`); m.calls.Load() != 2 {
		t.Fatal("each user has their own answer")
	}

	// The app's own change shows at once.
	if err := c.Allow(ctx, `PC\me`); err != nil {
		t.Fatal(err)
	}
	if st, _ := c.Status(ctx, `PC\me`); !st.Allowed || m.calls.Load() != 3 {
		t.Fatalf("after Allow the status is checked again: %+v, %d calls", st, m.calls.Load())
	}

	now = now.Add(2 * time.Minute)
	if _, _ = c.Status(ctx, `PC\me`); m.calls.Load() != 4 {
		t.Fatal("an old answer is checked again")
	}
}

package service

import (
	"context"
	"errors"
	"testing"
	"time"

	"github.com/sagernet/sing-box/adapter"
)

// fakePinger behaves like sing-box: it reports once a second until its
// context ends, then returns the context's error.
type fakePinger struct {
	adapter.TailscaleEndpoint
	results []*adapter.TailscalePingResult
	err     error
}

func (f *fakePinger) StartTailscalePing(ctx context.Context, _ string, fn func(*adapter.TailscalePingResult)) error {
	if f.err != nil {
		return f.err
	}
	for i := 0; ; i++ {
		if i < len(f.results) {
			fn(f.results[i])
		}
		select {
		case <-ctx.Done():
			return ctx.Err()
		case <-time.After(20 * time.Millisecond):
		}
	}
}

func TestPingReturnsTheFirstSuccessNotTheContextError(t *testing.T) {
	t.Parallel()
	f := &fakePinger{results: []*adapter.TailscalePingResult{
		{Error: "no path yet"},
		{LatencyMs: 4.2, IsDirect: true},
	}}
	start := time.Now()
	info, err := pingPeer(context.Background(), f, "100.64.0.5", 2*time.Second)
	if err != nil || info.Error != "" || !info.Direct || info.LatencyMs != 4.2 {
		t.Fatalf("expected the direct 4.2 ms answer, got %+v %v", info, err)
	}
	if time.Since(start) > time.Second {
		t.Fatal("must return as soon as a ping succeeds, not wait for the deadline")
	}
}

func TestPingReportsTheLastErrorWhenNothingAnswers(t *testing.T) {
	t.Parallel()
	f := &fakePinger{results: []*adapter.TailscalePingResult{{Error: "no matching peer"}}}
	info, err := pingPeer(context.Background(), f, "100.64.0.9", 200*time.Millisecond)
	if err != nil || info.Error != "no matching peer" {
		t.Fatalf("expected the peer error, got %+v %v", info, err)
	}
}

func TestPingRelaysAndRealFailures(t *testing.T) {
	t.Parallel()
	f := &fakePinger{results: []*adapter.TailscalePingResult{{LatencyMs: 80, DERPRegionCode: "pa"}}}
	info, _ := pingPeer(context.Background(), f, "100.64.0.5", time.Second)
	if info.Relay != "derp:pa" || info.Direct {
		t.Fatalf("expected a relayed path, got %+v", info)
	}
	if _, err := pingPeer(context.Background(), &fakePinger{err: errors.New("bad address")}, "x", time.Second); err == nil {
		t.Fatal("an immediate failure must be reported as an error")
	}
}

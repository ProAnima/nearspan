package service

import (
	"context"
	"net/http"
	"net/http/httptest"
	"sync/atomic"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/contract"
)

func TestParseUserInfo(t *testing.T) {
	t.Parallel()
	for header, want := range map[string]contract.SubscriptionUsage{
		"upload=455727941; download=6174315083; total=1073741824000; expire=1671815872": {
			Upload: 455727941, Download: 6174315083, Total: 1073741824000, Expire: 1671815872,
		},
		// Floats, other spacing and case, an unknown key, a missing expiry.
		"Upload = 1.5e3 ;DOWNLOAD=2000;total=10737418240.0; plan=pro": {Upload: 1500, Download: 2000, Total: 10737418240},
		"":        {},
		"garbage": {},
		"upload=-5; download=NaN; total=1e300; expire=x": {},
		// Past what can be real: an expiry after the year 9999, counters past
		// 8 PiB. Each is dropped on its own; the rest is kept.
		"upload=1; expire=4611686018427387904":           {Upload: 1},
		"expire=253402300800; download=9007199254741000": {},
		"expire=253402300799; total=9007199254740992":    {Expire: 253402300799, Total: 9007199254740992},
	} {
		if got := parseUserInfo(header); got != want {
			t.Errorf("%q: %+v, want %+v", header, got, want)
		}
	}
	long := "upload=1;"
	for len(long) < 2000 {
		long += " x=1;"
	}
	if got := parseUserInfo(long); got != (contract.SubscriptionUsage{}) {
		t.Errorf("an oversized header must be ignored: %+v", got)
	}
}

// The traffic and expiry a provider reports are kept with the subscription
// on every fetch, and cleared when it stops reporting them; a refresh that
// changes only them does not reconnect.
func TestSubscriptionKeepsTrafficAndExpiry(t *testing.T) {
	r, g := gatedRig(t, nil)
	ctx := context.Background()
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	var header atomic.Value
	header.Store("upload=100; download=900; total=10000; expire=1893456000")
	sub := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		if h := header.Load().(string); h != "" {
			w.Header().Set("Subscription-Userinfo", h)
		}
		_, _ = w.Write([]byte(clashInput))
	}))
	defer sub.Close()
	prev := subscriptionClient
	subscriptionClient = sub.Client()
	defer func() { subscriptionClient = prev }()

	if _, err := r.svc.AddRoutes(ctx, sub.URL); err != nil {
		t.Fatal(err)
	}
	got := r.svc.Settings().Subscriptions[0].SubscriptionUsage
	if got != (contract.SubscriptionUsage{Upload: 100, Download: 900, Total: 10000, Expire: 1893456000}) {
		t.Fatalf("after adding: %+v", got)
	}
	// Adding routes may restart the tunnel once; let that settle first.
	waitStatus(t, r.svc, "connected with the subscription's routes", func(st Status) bool {
		return st.Connected && !st.Starting
	})
	time.Sleep(300 * time.Millisecond)
	starts := g.starts.Load()

	header.Store("upload=200; download=1800; total=10000; expire=1893456000")
	if err := r.svc.RefreshSubscriptions(ctx); err != nil {
		t.Fatal(err)
	}
	if got := r.svc.Settings().Subscriptions[0]; got.Download != 1800 || got.Upload != 200 {
		t.Fatalf("after a refresh: %+v", got)
	}

	header.Store("")
	if err := r.svc.RefreshSubscriptions(ctx); err != nil {
		t.Fatal(err)
	}
	if got := r.svc.Settings().Subscriptions[0].SubscriptionUsage; got != (contract.SubscriptionUsage{}) {
		t.Fatalf("a provider that stopped reporting: %+v", got)
	}
	time.Sleep(300 * time.Millisecond)
	if got := g.starts.Load(); got != starts {
		t.Fatalf("a refresh that changed only the traffic restarted the tunnel %d time(s)", got-starts)
	}
	if st := r.svc.Status(); !st.Connected {
		t.Fatalf("still connected after the refreshes: %+v", st)
	}
}

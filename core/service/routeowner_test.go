package service

import (
	"context"
	"errors"
	"net/netip"
	"slices"
	"sync/atomic"
	"testing"

	"github.com/ProAnima/nearspan/core/configgen"
)

// Another VPN that takes the route leaves the tunnel and its checks
// working: the status must say that the device's traffic goes elsewhere.
func TestRouteTakenByAnotherAdapterIsSaid(t *testing.T) {
	t.Parallel()
	c := &clock{}
	var route atomic.Pointer[func(netip.Addr) string]
	var broken atomic.Bool
	var asked atomic.Int32
	setRoute := func(f func(netip.Addr) string) { route.Store(&f) }
	setRoute(func(netip.Addr) string { return "" })
	r := newLiveRigWith(t, nil, func(o *Options) {
		c.use(o)
		o.RouteOwner = func(dst netip.Addr) (string, error) {
			asked.Add(1)
			if !slices.Contains(routeProbes, dst) {
				t.Errorf("asked about %s, not a probe address", dst)
			}
			if broken.Load() {
				return "", errors.New("GetBestInterfaceEx: the system did not answer")
			}
			return (*route.Load())(dst), nil
		}
	})
	taken := func(want, why string) {
		t.Helper()
		if got := r.svc.Status().RouteTakenBy; got != want {
			t.Fatalf("%s: route taken by %q, want %q", why, got, want)
		}
	}
	check := func() {
		c.sleep(routeCheckEvery)
		r.svc.checkRoute()
	}

	check()
	if asked.Load() != 0 {
		t.Fatal("the route is checked only while the VPN runs")
	}
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	r.svc.mu.Lock()
	tun := configgen.TunName(r.svc.tunSlot)
	r.svc.mu.Unlock()
	ours := func(netip.Addr) string { return tun }
	// Throne's routes are narrower than ours in the upper half of IPv4.
	upperHalf := func(dst netip.Addr) string {
		if dst.As4()[0] >= 128 {
			return "throne-tun"
		}
		return tun
	}

	setRoute(ours)
	check()
	taken("", "the VPN's own adapter")
	if n := asked.Load(); n != int32(len(routeProbes)) {
		t.Fatalf("one check asked %d times, want each of the %d probes", n, len(routeProbes))
	}

	setRoute(upperHalf)
	check()
	taken("", "one look may catch the adapter coming up")
	before := asked.Load()
	r.svc.checkRoute()
	if asked.Load() != before {
		t.Fatalf("checked again at once; a check is due every %s", routeCheckEvery)
	}
	check()
	taken("throne-tun", "another adapter for two checks, for half of the addresses")

	broken.Store(true)
	check()
	taken("throne-tun", "a check that failed changes nothing")
	broken.Store(false)

	setRoute(ours)
	check()
	taken("", "the route came back")

	setRoute(func(netip.Addr) string { return "throne-tun" })
	check()
	check()
	taken("throne-tun", "taken again")
	if err := r.svc.Stop(); err != nil {
		t.Fatal(err)
	}
	check()
	taken("", "the VPN is off")
}

package service

import (
	"log"
	"net/netip"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
)

// routeProbes are public addresses, one in each quarter of IPv4: the
// adapters the system sends them through carry the device's traffic. The
// VPN's adapter holds the internet in a few wide routes (0.0.0.0/2, ...,
// 128.0.0.0/1: all of it but the private network's range); another VPN
// that splits it finer (Throne holds 0.0.0.0/2 to 192.0.0.0/2) wins the
// quarters where its routes are narrower, and ties where they are not.
// Only asked of the system, never contacted.
var routeProbes = []netip.Addr{
	netip.MustParseAddr("1.1.1.1"),
	netip.MustParseAddr("77.88.8.8"),
	netip.MustParseAddr("149.112.112.112"),
	netip.MustParseAddr("208.67.222.222"),
}

const (
	// routeCheckEvery spaces the checks while the VPN runs.
	routeCheckEvery = 10 * time.Second
	// routeMissesToReport: the route can be another adapter's for a moment
	// while the VPN's adapter comes up; it must stay so for two checks.
	routeMissesToReport = 2
)

// checkRoute asks the system which adapter carries the device's traffic
// while the VPN runs. Another VPN with routes as good as Nearspan's can
// take them: the tunnel, its route checks and its DNS still work (they go
// out through the physical adapter), so the status would say "protected"
// while the device's traffic goes elsewhere. Status.RouteTakenBy says so
// instead. Called from the supervisor.
func (s *Service) checkRoute() {
	if s.opts.RouteOwner == nil {
		return
	}
	now := s.opts.Now()
	s.mu.Lock()
	if s.engine == nil {
		s.routeChecked, s.routeMisses, s.routeTaken, s.routeErr = time.Time{}, 0, "", ""
		s.mu.Unlock()
		return
	}
	// While a restart overlaps two adapters the route moves between them.
	due := s.pendingTun == "" && (now.Sub(s.routeChecked) >= routeCheckEvery || now.Before(s.routeChecked))
	if !due {
		s.mu.Unlock()
		return
	}
	s.routeChecked = now
	eng, tun := s.engine, configgen.TunName(s.tunSlot)
	s.mu.Unlock()

	var owner string
	var err error
	for _, dst := range routeProbes {
		var o string
		if o, err = s.opts.RouteOwner(dst); err != nil {
			break
		}
		if o != "" && o != tun {
			owner = o
			break
		}
	}

	s.mu.Lock()
	defer s.mu.Unlock()
	if s.engine != eng || s.pendingTun != "" {
		return // the engine changed meanwhile; the next check sees the new one
	}
	if err == nil {
		s.routeErr = ""
	}
	switch {
	case err != nil:
		// Not known: what was said stays. Logged once, not every check.
		if msg := err.Error(); msg != s.routeErr {
			log.Printf("route check: %v", err)
			s.routeErr = msg
		}
		return
	case owner == "":
		if s.routeTaken != "" {
			log.Printf("route check: traffic goes through %s again", tun)
		}
		s.routeMisses, s.routeTaken = 0, ""
	default:
		s.routeMisses++
		if s.routeMisses >= routeMissesToReport && s.routeTaken != owner {
			log.Printf("route check: traffic goes through %q, not %s: another VPN took the route", owner, tun)
			s.routeTaken = owner
		}
	}
}

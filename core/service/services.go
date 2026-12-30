package service

import (
	"context"
	"errors"
	"fmt"
	"log"
	"maps"
	"slices"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/engine"
	"github.com/ProAnima/nearspan/core/links"
)

// ErrVPNOff: the question needs the VPN running (a route's exit is asked
// through the running engine).
var ErrVPNOff = errors.New("service: the VPN is off")

// ErrLastRoute: the only route cannot be kept for chosen services, there
// would be nothing left to connect through.
var ErrLastRoute = errors.New("service: the only route cannot be kept for chosen services")

// AddReport says what AddRoutesReport stored.
type AddReport struct {
	// Added is how many routes were added.
	Added int `json:"added"`
	// Services is how many of them are kept for chosen services (plain
	// proxies, see proxyForServices).
	Services int `json:"services"`
	// ServiceIDs are those routes, so the app can offer to use one for all
	// traffic instead (SetRouteUse).
	ServiceIDs []string `json:"service_ids,omitempty"`
}

// proxyForServices decides what a newly added plain proxy (HTTP, SOCKS) is
// for. With another way out already there it is kept for chosen services:
// that is what people buy a proxy for, and one paid for by the gigabyte
// must not start carrying everything the day the VPN's routes fail. With
// nothing else to connect through it is an ordinary route.
func proxyForServices(outbound map[string]any, ladder int) bool {
	return links.IsProxy(outbound) && ladder > 0
}

// SetRouteUse changes what one of the user's own routes is for: services
// keeps it for the rules that name it and out of the failover ladder;
// direct reaches such a route straight from this device instead of
// through the VPN.
func (s *Service) SetRouteUse(ctx context.Context, id string, services, direct bool) error {
	next := s.Settings()
	routes := append([]contract.ExtraRoute(nil), next.ExtraRoutes...)
	found := false
	for i := range routes {
		if routes[i].ID == id {
			routes[i].Services, routes[i].Direct = services, services && direct
			found = true
		}
	}
	if !found {
		return fmt.Errorf("route %q not found", id)
	}
	next.ExtraRoutes = routes
	if services && next.PinnedRoute == id {
		next.PinnedRoute = ""
	}
	s.mu.Lock()
	left := len(next.LadderIDs(s.effLocked()))
	s.mu.Unlock()
	if services && left == 0 {
		return ErrLastRoute
	}
	return s.UpdateSettings(ctx, next)
}

// exitOf asks a route of the running engine where its traffic comes out;
// tests replace it.
var exitOf = (*engine.Engine).Exit

// RouteExit asks where traffic through a route comes out (the address and
// its country); "" asks about the VPN's own route. The VPN must be running.
// A SOCKS5 proxy is asked about UDP at the same time, and what it says is
// stored with the route.
func (s *Service) RouteExit(ctx context.Context, id string) (engine.Exit, error) {
	s.mu.Lock()
	eng := s.engine
	s.mu.Unlock()
	if eng == nil {
		return engine.Exit{}, ErrVPNOff
	}
	if id == "" {
		id = configgen.TagProxy
	}
	ctx, cancel := context.WithTimeout(ctx, 12*time.Second)
	defer cancel()
	// A SOCKS5 proxy is asked about UDP alongside (see noteUDP).
	udp := s.askUDP(ctx, eng, id)
	exit, err := exitOf(eng, ctx, id)
	if err != nil {
		return engine.Exit{}, err
	}
	if answer := udp(); answer != "" {
		// The exit is known either way; what was learnt about UDP is kept
		// when it can be.
		_ = s.noteUDP(context.WithoutCancel(ctx), id, answer)
	}
	s.noteCountry(id, exit.Country)
	return exit, nil
}

// noteCountry keeps the country the exit check found for a route whose
// country is not known otherwise (neither given by the user nor named by
// its label), for "group by country".
func (s *Service) noteCountry(routeID, country string) {
	if routeID == configgen.TagProxy || country == "" {
		return
	}
	err := s.saveSettingsOnly(func(next *contract.LocalSettings) error {
		eff := s.effLocked()
		known := slices.Contains(eff.RouteIDs(), routeID)
		for _, r := range next.ExtraRoutes {
			known = known || r.ID == routeID
		}
		if !known || next.RouteCountry(eff, routeID) != "" || len(next.RouteCountries) >= 512 {
			return errUnchanged
		}
		next.RouteCountries = maps.Clone(next.RouteCountries)
		if next.RouteCountries == nil {
			next.RouteCountries = map[string]string{}
		}
		next.RouteCountries[routeID] = country
		if err := next.Validate(eff); err != nil {
			return errUnchanged
		}
		return nil
	})
	if err != nil {
		log.Printf("service: the country of route %s is not kept: %v", routeID, err)
	}
}

// serviceRoutesLocked are the own routes kept for chosen services, which
// the ladder (routesLocked) leaves out.
func (s *Service) serviceRoutesLocked() []RouteInfo {
	var out []RouteInfo
	for _, r := range s.local.ExtraRoutes {
		if !r.Services {
			continue
		}
		info := RouteInfo{ID: r.ID, Label: r.Label, Custom: true, Source: SubscriptionID(r.Source), Services: true}
		if parsed, err := r.Route(); err == nil {
			info.Protocol = parsed.Protocol()
			info.ThroughVPN = configgen.ThroughVPN(r, parsed.Outbound)
			info.Local = links.LocalServer(parsed.Outbound)
			info.TCPOnly = r.TCPOnly(parsed.Outbound)
		}
		info.Error, _ = s.checks.known(r)
		out = append(out, info)
	}
	return out
}

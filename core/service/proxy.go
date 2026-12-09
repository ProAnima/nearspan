package service

import (
	"bytes"
	"context"
	"errors"
	"log"
	"slices"
	"strings"
	"sync"
	"time"

	N "github.com/sagernet/sing/common/network"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/engine"
	"github.com/ProAnima/nearspan/core/links"
)

// A plain proxy (SOCKS5, HTTP, HTTPS) added and edited by its fields, the
// way the app's form holds it, rather than as a link: nothing is read out of
// a URL, so a password may hold any characters. The route it becomes is an
// own route like any other, stored and checked the same way.

// ErrNotProxy: the route is not a plain proxy the form can edit (another
// kind of route, or one that came from a subscription).
var ErrNotProxy = errors.New("service: the route is not a proxy that can be edited")

// ErrRouteNotFound: no own route has that id.
var ErrRouteNotFound = errors.New("service: route not found")

// ErrProxyPasswordNeeded: an edit moves a proxy that has a stored password
// to another type, address or port and leaves the password empty. The
// stored one is not sent to what may be another server, and none at all
// would fail the sign-in later, so the form asks for it. It is a
// RouteInvalidError, so the API answers it like every refused field.
var ErrProxyPasswordNeeded error = &RouteInvalidError{
	Detail: "enter the password again: the proxy's type, address or port changed"}

// ProxyInput is a plain proxy as the app's form sends it.
type ProxyInput struct {
	// Type is "socks5", "http" or "https".
	Type     string `json:"type"`
	Host     string `json:"host"`
	Port     int    `json:"port"`
	Username string `json:"username"`
	// Password: when a proxy is edited, empty keeps the stored one (the
	// form never shows it) - as long as the type, the address and the port
	// stay. A password is never sent to another server than the one it was
	// given for: with any of them changed, a login with an empty password is
	// refused (ErrProxyPasswordNeeded).
	Password string `json:"password"`
	// Name is the route's label; empty names it host:port.
	Name string `json:"name"`
	// Services, when a proxy is added, keeps it for chosen services; by
	// default it carries all traffic, as a rung of the failover ladder.
	Services bool `json:"services"`
}

func (in ProxyInput) spec() links.ProxySpec {
	return links.ProxySpec{Type: in.Type, Host: in.Host, Port: in.Port, Username: in.Username, Password: in.Password,
		Name: in.Name}
}

// ProxyInfo is what the app's form needs of a stored proxy. The password is
// not part of it, only whether there is one.
type ProxyInfo struct {
	Type        string `json:"type"`
	Host        string `json:"host"`
	Port        int    `json:"port"`
	Username    string `json:"username,omitempty"`
	HasPassword bool   `json:"has_password,omitempty"`
}

// ProxyView describes an own route for the form, or is nil when the route is
// not a proxy that can be edited (EditProxy would refuse it).
func ProxyView(r contract.ExtraRoute) *ProxyInfo {
	spec, ok := editable(r)
	if !ok {
		return nil
	}
	return &ProxyInfo{Type: spec.Type, Host: spec.Host, Port: spec.Port, Username: spec.Username,
		HasPassword: spec.Password != ""}
}

func editable(r contract.ExtraRoute) (links.ProxySpec, bool) {
	if r.Source != "" {
		return links.ProxySpec{}, false
	}
	route, err := r.Route()
	if err != nil {
		return links.ProxySpec{}, false
	}
	return links.ProxyOf(route.Outbound)
}

// proxyRoute makes a form's fields a route to store: built, vetted and
// built by sing-box like every route that is added (extraRoute). Its
// outbound is what is kept; the link is written from it for sharing.
func proxyRoute(spec links.ProxySpec) (contract.ExtraRoute, map[string]any, error) {
	route, err := links.Proxy(spec)
	if err != nil {
		return contract.ExtraRoute{}, nil, err
	}
	link, err := links.Format(route)
	if err != nil {
		return contract.ExtraRoute{}, nil, err
	}
	r, err := extraRoute("u-", "", links.Entry{Route: *route, Link: link, Config: true})
	return r, route.Outbound, err
}

// placeNew prepares a route for joining the stored ones: true when the same
// thing is stored already. A route's id is a hash of what it was added as,
// and an edited proxy keeps the id it had, so the id may be taken by a
// route that has since become something else: the new one then gets
// another.
func placeNew(r *contract.ExtraRoute, stored []contract.ExtraRoute) (duplicate bool) {
	taken := map[string]bool{}
	for _, old := range stored {
		if old.Source == r.Source && old.Link == r.Link && bytes.Equal(old.Outbound, r.Outbound) {
			return true
		}
		taken[old.ID] = true
	}
	for taken[r.ID] {
		r.ID = shortID(r.ID[:2], "again", r.ID)
	}
	return false
}

// AddProxy adds a plain proxy from the fields of the app's form. It is a
// rung of the failover ladder (all traffic may leave through it) unless
// in.Services keeps it for chosen services.
func (s *Service) AddProxy(ctx context.Context, in ProxyInput) (AddReport, error) {
	r, outbound, err := proxyRoute(in.spec())
	if err != nil {
		return AddReport{}, routesError(err)
	}
	r.Services = in.Services
	// place puts r among the stored routes; caller holds s.mu.
	place := func(next *contract.LocalSettings, r *contract.ExtraRoute) (AddReport, error) {
		if placeNew(r, next.ExtraRoutes) {
			return AddReport{}, errUnchanged
		}
		if len(next.ExtraRoutes) >= contract.MaxExtraRoutes {
			return AddReport{}, ErrRoutesLimit
		}
		report := AddReport{Added: 1}
		if in.Services {
			if len(next.LadderIDs(s.effLocked())) == 0 {
				return AddReport{}, ErrLastRoute
			}
			report.Services, report.ServiceIDs = 1, []string{r.ID}
		}
		return report, nil
	}
	// What refuses the proxy refuses it before it is asked about UDP (which
	// takes seconds); it is placed again among the settings as they are
	// when it is stored.
	s.mu.Lock()
	snapshot, trial := s.local.Clone(), r
	_, err = place(&snapshot, &trial)
	s.mu.Unlock()
	if errors.Is(err, errUnchanged) {
		return AddReport{}, nil
	}
	if err != nil {
		return AddReport{}, err
	}
	r.UDP = s.udpOf(ctx, r, outbound)
	var report AddReport
	err = s.editSettings(ctx, func(next *contract.LocalSettings) error {
		route := r
		placed, err := place(next, &route)
		if err != nil {
			return err
		}
		next.ExtraRoutes = append(next.ExtraRoutes, route)
		report = placed
		return nil
	})
	return report, err
}

// EditProxy changes a stored proxy: its name, type, address, port, login
// and password. The route keeps its id, and with it everything that names
// it - the rules and rule sets bound to it, the pin, its place in the
// order - and what it is used for. An empty password keeps the stored one
// while the type, the address and the port stay (ErrProxyPasswordNeeded).
func (s *Service) EditProxy(ctx context.Context, id string, in ProxyInput) error {
	snapshot := s.Settings()
	at := slices.IndexFunc(snapshot.ExtraRoutes, func(r contract.ExtraRoute) bool { return r.ID == id })
	if at < 0 {
		return ErrRouteNotFound
	}
	old := snapshot.ExtraRoutes[at]
	stored, ok := editable(old)
	if !ok {
		return ErrNotProxy
	}
	spec := in.spec()
	// A SOCKS5 proxy an imported config limited to TCP stays limited: the
	// form has no field for it.
	spec.TCP = stored.TCP
	if spec.Password == "" && spec.Username != "" && stored.Password != "" {
		same, err := sameServer(spec, stored)
		if err != nil {
			return routesError(err)
		}
		if !same {
			return ErrProxyPasswordNeeded
		}
		spec.Password = stored.Password
	}
	fresh, outbound, err := proxyRoute(spec)
	if err != nil {
		return routesError(err)
	}
	edited := old
	edited.Label, edited.Link, edited.Outbound = fresh.Label, fresh.Link, fresh.Outbound
	if old.Label == edited.Label && old.Link == edited.Link && bytes.Equal(old.Outbound, edited.Outbound) {
		return nil
	}
	moved := !bytes.Equal(old.Outbound, edited.Outbound)
	if moved {
		// Another server, or another way in: what was known about UDP is not.
		edited.UDP = s.udpOf(ctx, edited, outbound)
	}
	// Written into the settings as they are now: asking about UDP took
	// seconds, and anything else changed meanwhile stays.
	return s.editSettings(ctx, func(next *contract.LocalSettings) error {
		i := slices.IndexFunc(next.ExtraRoutes, func(r contract.ExtraRoute) bool { return r.ID == id })
		if i < 0 {
			return ErrRouteNotFound
		}
		current := next.ExtraRoutes[i]
		if _, ok := editable(current); !ok {
			return ErrNotProxy
		}
		updated := current
		updated.Label, updated.Link, updated.Outbound = edited.Label, edited.Link, edited.Outbound
		if !bytes.Equal(current.Outbound, edited.Outbound) {
			updated.UDP = old.UDP
			if moved {
				updated.UDP = edited.UDP
			}
		}
		if updated.Label == current.Label && updated.Link == current.Link &&
			bytes.Equal(updated.Outbound, current.Outbound) && updated.UDP == current.UDP {
			return errUnchanged
		}
		next.ExtraRoutes[i] = updated
		return nil
	})
}

// sameServer reports whether a proxy's new fields name the same server the
// same way as the stored ones: its type, address and port, as Proxy reads
// them (a host's case and brackets aside). The error is a field Proxy
// refuses.
func sameServer(spec, stored links.ProxySpec) (bool, error) {
	spec.Password = ""
	route, err := links.Proxy(spec)
	if err != nil {
		return false, err
	}
	now, ok := links.ProxyOf(route.Outbound)
	return ok && now.Type == stored.Type && strings.EqualFold(now.Host, stored.Host) && now.Port == stored.Port, nil
}

// probeSOCKSUDP asks a SOCKS5 proxy that is being stored whether it carries
// UDP, and askRouteUDP asks a stored one on "Check the exit"; tests replace
// them.
var (
	probeSOCKSUDP = engine.ProbeSOCKSUDP
	askRouteUDP   = engine.AskSOCKSUDP
)

// udpOf asks a proxy that is about to be stored whether it carries UDP:
// contract.UDPYes, contract.UDPNo, or "" for a route that is not asked (only
// a SOCKS5 proxy is) and when the proxy could not be reached. While the VPN
// runs the proxy is reached the way its traffic will be - through the VPN's
// route or straight from this device, past the VPN adapter.
func (s *Service) udpOf(ctx context.Context, r contract.ExtraRoute, outbound map[string]any) string {
	if !links.ProbesUDP(outbound) {
		return ""
	}
	s.mu.Lock()
	eng := s.engine
	s.mu.Unlock()
	carries, known := probeSOCKSUDP(ctx, probeDialer(eng, r, outbound), outbound)
	return udpAnswer(carries, known)
}

// probeDialer is how a probe reaches a proxy: through an outbound of the
// running engine (eng, nil while the VPN is off), the way the route's
// traffic goes - through the VPN's route or straight from this device, past
// the VPN adapter - or, with the VPN off, from the system (nil).
func probeDialer(eng *engine.Engine, r contract.ExtraRoute, outbound map[string]any) N.Dialer {
	if eng == nil {
		return nil
	}
	tag := configgen.TagDirect
	if configgen.ThroughVPN(r, outbound) {
		tag = configgen.TagProxy
	}
	return eng.Dialer(tag)
}

// askAll asks the SOCKS5 proxies among routes that are about to be stored
// about UDP, all at once (a probe may take seconds), and writes the answers
// into them. known holds what is known already, by route id: those are not
// asked.
func (s *Service) askAll(ctx context.Context, routes []contract.ExtraRoute, known map[string]string) {
	var asking sync.WaitGroup
	for i := range routes {
		r := &routes[i]
		if answer := known[r.ID]; answer != "" {
			r.UDP = answer
			continue
		}
		route, err := r.Route()
		if err != nil || !links.ProbesUDP(route.Outbound) {
			continue
		}
		asking.Add(1)
		go func() {
			defer asking.Done()
			r.UDP = s.udpOf(ctx, *r, route.Outbound)
		}()
	}
	asking.Wait()
}

func udpAnswer(carries, known bool) string {
	switch {
	case carries:
		return contract.UDPYes
	case known:
		return contract.UDPNo
	}
	return ""
}

// askUDP starts asking a stored SOCKS5 proxy (any other route is not asked)
// whether it carries UDP, through the running engine, and returns how to
// wait for the answer: contract.UDPYes when an answer came back through it,
// contract.UDPNo only when the proxy refused, and "" when nothing was learnt
// - it was not asked, could not be reached, or took the association and
// nothing came back (a packet lost on the way says nothing about the
// proxy, and must not take UDP away from one known to carry it).
func (s *Service) askUDP(ctx context.Context, eng *engine.Engine, id string) func() string {
	var (
		route    contract.ExtraRoute
		outbound map[string]any
	)
	for _, r := range s.Settings().ExtraRoutes {
		if r.ID != id {
			continue
		}
		if parsed, err := r.Route(); err == nil && links.ProbesUDP(parsed.Outbound) {
			route, outbound = r, parsed.Outbound
		}
	}
	if outbound == nil {
		return func() string { return "" }
	}
	answer := make(chan string, 1)
	go func() {
		switch askRouteUDP(ctx, probeDialer(eng, route, outbound), outbound) {
		case engine.UDPCarries:
			answer <- contract.UDPYes
		case engine.UDPRefused:
			answer <- contract.UDPNo
		default:
			answer <- ""
		}
	}()
	return func() string { return <-answer }
}

// noteUDP stores what a probe said about UDP through a route. A change
// rebuilds the VPN's config (the route starts or stops carrying UDP); the
// same answer again changes nothing and reconnects nothing.
func (s *Service) noteUDP(ctx context.Context, id, udp string) error {
	return s.editSettings(ctx, func(next *contract.LocalSettings) error {
		for i, r := range next.ExtraRoutes {
			if r.ID == id && r.UDP != udp {
				next.ExtraRoutes[i].UDP = udp
				return nil
			}
		}
		return errUnchanged
	})
}

// storedUDPDelay is how long after the service starts the stored SOCKS5
// proxies nothing is known about are asked about UDP (askStoredUDP): the
// VPN that starts with the service has come up by then, and the proxies are
// reached the way their traffic goes. Tests replace it.
var storedUDPDelay = 20 * time.Second

// askStoredUDPLater runs askStoredUDP once, storedUDPDelay after the
// service started, after a VPN start under way has ended.
func (s *Service) askStoredUDPLater(ctx context.Context) {
	wait := func(d time.Duration) bool {
		timer := time.NewTimer(d)
		defer timer.Stop()
		select {
		case <-ctx.Done():
			return false
		case <-timer.C:
			return true
		}
	}
	if !wait(storedUDPDelay) {
		return
	}
	for tries := 0; s.starting.Load() > 0 && tries < 60; tries++ {
		if !wait(time.Second) {
			return
		}
	}
	s.guard("udp of stored proxies", func() {
		if err := s.askStoredUDP(ctx); err != nil {
			log.Printf("service: storing what the proxies said about UDP: %v", err)
		}
	})
}

// askStoredUDP asks the stored SOCKS5 proxies whose UDP nothing is known
// about - stored by 0.1.14, before proxies were asked, or not reachable when
// they were added - the question a proxy is asked when it is added, and
// stores the answers. Until then such a proxy is given UDP, as in 0.1.14
// (contract.ExtraRoute.TCPOnly). One that cannot be reached stays unknown.
// The answers go into the settings as they are by then, the way every
// change does: a proxy found to carry no UDP rebuilds the VPN's config.
func (s *Service) askStoredUDP(ctx context.Context) error {
	var asked []contract.ExtraRoute
	for _, r := range s.Settings().ExtraRoutes {
		if r.UDP != "" {
			continue
		}
		if parsed, err := r.Route(); err == nil && links.ProbesUDP(parsed.Outbound) {
			asked = append(asked, r)
		}
	}
	if len(asked) == 0 {
		return nil
	}
	s.askAll(ctx, asked, nil)
	return s.editSettings(ctx, func(next *contract.LocalSettings) error {
		changed := false
		for _, a := range asked {
			if a.UDP == "" {
				continue
			}
			for i := range next.ExtraRoutes {
				r := &next.ExtraRoutes[i]
				// Only the same proxy, still unknown: one edited or asked
				// meanwhile has its own answer.
				if r.ID == a.ID && r.UDP == "" && r.Link == a.Link && bytes.Equal(r.Outbound, a.Outbound) {
					r.UDP = a.UDP
					changed = true
				}
			}
		}
		if !changed {
			return errUnchanged
		}
		return nil
	})
}

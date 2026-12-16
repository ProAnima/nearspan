package service

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"net/netip"
	"strconv"
	"sync"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/engine"
	"github.com/ProAnima/nearspan/core/internal/fallbackdns"
)

// How a route's speed was measured (RouteSpeed.Method).
const (
	// SpeedVPN: a request through the route of the running VPN, the way the
	// failover controller checks it.
	SpeedVPN = "vpn"
	// SpeedRequest: the VPN is off; the same request through the route,
	// made by an engine that carries nothing else (configgen.BuildProbe).
	SpeedRequest = "request"
	// SpeedTCP: such an engine could not run here; the time to open a TCP
	// connection to the route's server.
	SpeedTCP = "tcp"
)

// ErrSpeedNeedsVPN: a route over UDP (Hysteria, TUIC, WireGuard) cannot be
// timed by a TCP connection; it is measured with the VPN on.
var ErrSpeedNeedsVPN = errors.New("measured with the VPN on")

// RouteSpeed is one route's result of a speed test.
type RouteSpeed struct {
	ID        string `json:"id"`
	LatencyMs int64  `json:"latency_ms,omitempty"`
	Error     string `json:"error,omitempty"`
	Method    string `json:"method"`
}

// speedTimeout bounds each route's measurement; the routes are measured at
// the same time.
var speedTimeout = 6 * time.Second

// speedParallel is how many routes are measured at once.
const speedParallel = 8

// SpeedDeadline is how long a speed test of n routes may take: every batch
// of speedParallel routes its speedTimeout, and a little for the engine.
// The API and the app wait that long, not a fixed time, so the last routes
// of a long ladder are measured too.
func SpeedDeadline(n int) time.Duration {
	batches := max((n+speedParallel-1)/speedParallel, 1)
	return time.Duration(batches)*speedTimeout + 3*time.Second
}

// speedRun is the speed test under way; a second request waits for it.
type speedRun struct {
	done chan struct{}
	out  []RouteSpeed
	err  error
}

// SpeedTest measures every route of the ladder, also with the VPN off, and
// returns them in the ladder's order. Nothing is changed: the result is for
// the user to compare routes and pin one (Pin). Routes sing-box cannot build
// are left out, as they are left out of a start.
//
// One test runs at a time: a request made while one is under way gets its
// result instead of starting a second engine. The test runs to its own
// deadline (SpeedDeadline), whoever asked; ctx only stops the waiting.
func (s *Service) SpeedTest(ctx context.Context) ([]RouteSpeed, error) {
	s.speedMu.Lock()
	run := s.speedRun
	if run == nil {
		run = &speedRun{done: make(chan struct{})}
		s.speedRun = run
		go func() {
			run.out, run.err = s.speedTest()
			s.speedMu.Lock()
			s.speedRun = nil
			s.speedMu.Unlock()
			close(run.done)
		}()
	}
	s.speedMu.Unlock()
	select {
	case <-run.done:
		return run.out, run.err
	case <-ctx.Done():
		return nil, ctx.Err()
	}
}

func (s *Service) speedTest() ([]RouteSpeed, error) {
	s.mu.Lock()
	server, local, eng := s.effLocked(), s.local, s.engine
	s.mu.Unlock()
	local, _ = s.withoutBrokenRoutes(local, "")
	ids := local.LadderIDs(server)
	if len(ids) == 0 {
		return nil, ErrNoRoutes
	}
	targets := server.Probe.Targets
	if len(s.opts.ProbeTargets) > 0 {
		targets = s.opts.ProbeTargets
	}
	ctx, cancel := context.WithTimeout(context.Background(), SpeedDeadline(len(ids)))
	defer cancel()

	method := SpeedVPN
	probe := func(ctx context.Context, id string) (time.Duration, error) { return eng.Probe(ctx, id) }
	if eng == nil {
		method = SpeedRequest
		probeEng, err := s.startProbeEngine(server, local, targets)
		if err == nil {
			defer probeEng.Close()
			probe = probeEng.Probe
		} else {
			method = SpeedTCP
			probe = func(ctx context.Context, id string) (time.Duration, error) {
				e, err := routeServer(server, local, id)
				return dialTime(ctx, e, err)
			}
		}
	}

	out := make([]RouteSpeed, len(ids))
	sem := make(chan struct{}, speedParallel)
	var wg sync.WaitGroup
	for i, id := range ids {
		wg.Add(1)
		go func() {
			defer wg.Done()
			sem <- struct{}{}
			defer func() { <-sem }()
			pctx, cancel := context.WithTimeout(ctx, speedTimeout)
			defer cancel()
			lat, err := probe(pctx, id)
			r := RouteSpeed{ID: id, Method: method}
			if err != nil {
				r.Error = err.Error()
			} else {
				r.LatencyMs = max(lat.Milliseconds(), 1)
			}
			out[i] = r
		}()
	}
	wg.Wait()
	return out, nil
}

// startProbeEngine runs the routes alone (configgen.BuildProbe): no VPN
// interface, no inbound, nothing routed through it but its own checks.
func (s *Service) startProbeEngine(server *contract.ServerConfig, local contract.LocalSettings, targets []string) (*engine.Engine, error) {
	build := s.opts.BuildProbe
	if build == nil {
		build = configgen.BuildProbe
	}
	config, err := build(configgen.Input{Server: server, Local: local, Platform: s.opts.Platform, StateDir: s.opts.StateDir})
	if err != nil {
		return nil, err
	}
	// Not the platform's services: the private network may be running on
	// them (Android), and this engine must not take them over.
	return engine.Start(context.Background(), config, targets, nil)
}

// endpoint is where a route's server is, and whether the route speaks UDP.
type endpoint struct {
	host string
	port int
	udp  bool
}

// routeServer finds route id's server in its outbound.
func routeServer(server *contract.ServerConfig, local contract.LocalSettings, id string) (endpoint, error) {
	var ob map[string]any
	for _, r := range server.Routes {
		if r.ID == id {
			if err := json.Unmarshal(r.Outbound, &ob); err != nil {
				return endpoint{}, err
			}
		}
	}
	for _, r := range local.ExtraRoutes {
		if r.ID == id {
			parsed, err := r.Route()
			if err != nil {
				return endpoint{}, err
			}
			ob = parsed.Outbound
		}
	}
	if ob == nil {
		return endpoint{}, fmt.Errorf("route %q not found", id)
	}
	e := endpoint{host: fmt.Sprint(ob["server"])}
	switch ob["type"] {
	case "hysteria", "hysteria2", "tuic", "wireguard", "amneziawg":
		e.udp = true
	}
	switch p := ob["server_port"].(type) {
	case float64:
		e.port = int(p)
	case int:
		e.port = p
	case string:
		e.port, _ = strconv.Atoi(p)
	}
	if ob["server"] == nil || e.port <= 0 {
		return endpoint{}, errors.New("the route names no server")
	}
	return e, nil
}

// dialTime is how long a TCP connection to the route's server takes to
// open; nothing is sent over it.
func dialTime(ctx context.Context, e endpoint, err error) (time.Duration, error) {
	if err != nil {
		return 0, err
	}
	if e.udp {
		return 0, ErrSpeedNeedsVPN
	}
	// The name is looked up first (through the system's DNS or, when it
	// keeps quiet, public servers), so the time is the connection's alone.
	host := e.host
	if _, err := netip.ParseAddr(host); err != nil {
		addrs, err := (&fallbackdns.Dialer{}).Lookup(ctx, "ip", host)
		if err != nil {
			return 0, err
		}
		host = addrs[0].String()
	}
	var d net.Dialer
	start := time.Now()
	conn, err := d.DialContext(ctx, "tcp", net.JoinHostPort(host, strconv.Itoa(e.port)))
	if err != nil {
		return 0, err
	}
	took := time.Since(start)
	_ = conn.Close()
	return took, nil
}

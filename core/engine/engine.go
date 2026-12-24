// Package engine runs sing-box in-process and exposes what the failover
// controller and the traffic log need: switch the active route, probe one
// route, and resolve the "proxy" selector to the route behind it.
package engine

import (
	"context"
	"errors"
	"fmt"
	"net"
	"sync"
	"time"

	box "github.com/sagernet/sing-box"
	"github.com/sagernet/sing-box/adapter"
	"github.com/sagernet/sing-box/common/urltest"
	"github.com/sagernet/sing-box/include"
	"github.com/sagernet/sing-box/option"
	"github.com/sagernet/sing-box/protocol/group"
	"github.com/sagernet/sing/common/control"
	sjson "github.com/sagernet/sing/common/json"
	M "github.com/sagernet/sing/common/metadata"
	N "github.com/sagernet/sing/common/network"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/internal/awg"
	"github.com/ProAnima/nearspan/core/internal/publicdns"
	"github.com/ProAnima/nearspan/core/internal/roots"
	"github.com/ProAnima/nearspan/core/internal/systemdns"
)

// Engine is one running sing-box instance.
type Engine struct {
	ctx      context.Context // sing-box's, with its services
	cancel   context.CancelFunc
	box      *box.Box
	selector *group.Selector
	targets  []string

	probeMu sync.Mutex
	probes  map[string]*probeOutcome                                         // running probes
	probeFn func(ctx context.Context, routeID string) (time.Duration, error) // tests: instead of probe
}

// Start parses config, attaches tracker (may be nil) and starts sing-box.
// probeTargets are the URLs used to check a route (any success counts).
func Start(parent context.Context, config []byte, probeTargets []string, tracker adapter.ConnectionTracker) (*Engine, error) {
	if len(probeTargets) == 0 {
		return nil, errors.New("engine: at least one probe target is required")
	}
	e, err := startBox(parent, config, tracker)
	if err != nil {
		return nil, err
	}
	ob, ok := e.box.Outbound().Outbound(configgen.TagProxy)
	selector, isSelector := ob.(*group.Selector)
	if !ok || !isSelector {
		_ = e.Close()
		return nil, fmt.Errorf("engine: config has no %q selector", configgen.TagProxy)
	}
	e.selector, e.targets = selector, probeTargets
	return e, nil
}

// StartMesh runs a private-network-only config (configgen.BuildMesh): no
// routes to switch or probe, only Mesh, the interface watch and Close.
func StartMesh(parent context.Context, config []byte) (*Engine, error) {
	return startBox(parent, config, nil)
}

// Context is sing-box's own registries plus ours: the "amneziawg"
// outbound (AmneziaWG, and plain WireGuard as its zero case) and the
// "public-only" (internal/publicdns) and "system-first" (internal/systemdns)
// DNS servers.
func Context(parent context.Context) context.Context {
	outbounds := include.OutboundRegistry()
	awg.Register(outbounds)
	servers := include.DNSTransportRegistry()
	publicdns.Register(servers)
	systemdns.Register(servers)
	return box.Context(parent, include.InboundRegistry(), outbounds, include.EndpointRegistry(),
		servers, include.ServiceRegistry(), include.CertificateProviderRegistry())
}

func startBox(parent context.Context, config []byte, tracker adapter.ConnectionTracker) (*Engine, error) {
	ctx, cancel := context.WithCancel(Context(parent))
	opts, err := sjson.UnmarshalExtendedContext[option.Options](ctx, config)
	if err != nil {
		cancel()
		return nil, fmt.Errorf("engine: parse config: %w", err)
	}
	trustMozillaToo(&opts)
	instance, err := box.New(box.Options{Context: ctx, Options: opts})
	if err != nil {
		cancel()
		return nil, fmt.Errorf("engine: create: %w", err)
	}
	if tracker != nil {
		instance.Router().AppendTracker(tracker)
	}
	if err := instance.Start(); err != nil {
		_ = instance.Close()
		cancel()
		return nil, fmt.Errorf("engine: start: %w", err)
	}
	return &Engine{ctx: ctx, cancel: cancel, box: instance}, nil
}

// trustMozillaToo adds Mozilla's included roots to the system's store of
// a config that names no store of its own (package roots says why: DNS
// over HTTPS must not wait for a root Windows has not fetched yet).
func trustMozillaToo(opts *option.Options) {
	if opts.Certificate != nil {
		return
	}
	opts.Certificate = &option.CertificateOptions{Certificate: []string{roots.PEM()}}
}

// Switch makes routeID the outbound for new connections. Existing
// connections keep their route (interrupt_exist_connections is off).
func (e *Engine) Switch(routeID string) error {
	if !e.selector.SelectOutbound(routeID) {
		return fmt.Errorf("engine: route %q is not in the selector", routeID)
	}
	return nil
}

// Selected is the route new connections currently use.
func (e *Engine) Selected() string {
	if ob := e.selector.Selected("tcp"); ob != nil {
		return ob.Tag()
	}
	return ""
}

// HasSelector reports whether the config has a selector with this tag (a
// group's, configgen.GroupTag).
func (e *Engine) HasSelector(tag string) bool {
	ob, ok := e.box.Outbound().Outbound(tag)
	_, isSelector := ob.(*group.Selector)
	return ok && isSelector
}

// Switcher switches the selector with this tag (a group's) the way Switch
// switches "proxy".
func (e *Engine) Switcher(tag string) SwitchFunc {
	return func(routeID string) error {
		ob, ok := e.box.Outbound().Outbound(tag)
		selector, isSelector := ob.(*group.Selector)
		if !ok || !isSelector {
			return fmt.Errorf("engine: no selector %q", tag)
		}
		if !selector.SelectOutbound(routeID) {
			return fmt.Errorf("engine: route %q is not in selector %q", routeID, tag)
		}
		return nil
	}
}

// SwitchFunc is a failover.Switcher made of a function.
type SwitchFunc func(routeID string) error

func (f SwitchFunc) Switch(routeID string) error { return f(routeID) }

// PathFor turns an outbound tag into the path shown in the traffic log: a
// selector (the VPN's, a group's) to the route behind it.
func (e *Engine) PathFor(tag string) string {
	if tag == configgen.TagProxy {
		return e.Selected()
	}
	if configgen.IsGroupTag(tag) {
		if ob, ok := e.box.Outbound().Outbound(tag); ok {
			if selector, isSelector := ob.(*group.Selector); isSelector {
				if now := selector.Selected("tcp"); now != nil {
					return now.Tag()
				}
			}
		}
	}
	return tag
}

// probeOutcome is one running probe of a route, shared by every controller
// that asks while it runs.
type probeOutcome struct {
	done    chan struct{}
	latency time.Duration
	err     error
}

// ForgetProbes is for a change of network or a wake from sleep: a probe
// running now was started on the old network, so the next caller starts a
// new one instead of waiting for it.
func (e *Engine) ForgetProbes() {
	e.probeMu.Lock()
	e.probes = nil
	e.probeMu.Unlock()
}

// Probe checks one route by fetching the probe targets through it. Several
// failover controllers (the VPN's, a group's) probe the same routes: one
// that asks while a probe of the route runs waits for that probe instead of
// starting another. A probe that has ended answers nobody else: a controller
// that asks wants to know how the route is now (a check called early by
// failing connections must not be told of a success a moment old).
func (e *Engine) Probe(ctx context.Context, routeID string) (time.Duration, error) {
	e.probeMu.Lock()
	if p := e.probes[routeID]; p != nil {
		e.probeMu.Unlock()
		select {
		case <-p.done:
			return p.latency, p.err
		case <-ctx.Done():
			return 0, ctx.Err()
		}
	}
	if e.probes == nil {
		e.probes = map[string]*probeOutcome{}
	}
	p := &probeOutcome{done: make(chan struct{})}
	e.probes[routeID] = p
	e.probeMu.Unlock()
	// The first caller's deadline bounds it; the controllers share one
	// policy, so the others would have given it the same.
	probe := e.probe
	if e.probeFn != nil {
		probe = e.probeFn
	}
	p.latency, p.err = probe(ctx, routeID)
	e.probeMu.Lock()
	if e.probes[routeID] == p {
		delete(e.probes, routeID)
	}
	e.probeMu.Unlock()
	close(p.done)
	return p.latency, p.err
}

func (e *Engine) probe(ctx context.Context, routeID string) (time.Duration, error) {
	ob, ok := e.box.Outbound().Outbound(routeID)
	if !ok {
		return 0, fmt.Errorf("engine: unknown route %q", routeID)
	}
	var lastErr error
	for _, target := range e.targets {
		ms, err := urltest.URLTest(ctx, target, ob)
		if err == nil {
			return time.Duration(ms) * time.Millisecond, nil
		}
		lastErr = err
	}
	return 0, lastErr
}

// Mesh returns the Tailscale endpoint, or nil if the config has none.
func (e *Engine) Mesh() adapter.TailscaleEndpoint {
	ep, ok := e.box.Endpoint().Get(configgen.TagMesh)
	if !ok {
		return nil
	}
	ts, _ := ep.(adapter.TailscaleEndpoint)
	return ts
}

// WatchDefaultInterface calls fn with the new interface name whenever the
// system's default route moves (Wi-Fi <-> cable, VPN of another app, resume
// from sleep). The returned function stops watching.
func (e *Engine) WatchDefaultInterface(fn func(name string)) func() {
	monitor := e.box.Network().InterfaceMonitor()
	if monitor == nil {
		return func() {}
	}
	element := monitor.RegisterCallback(func(iface *control.Interface, _ int) {
		name := ""
		if iface != nil {
			name = iface.Name
		}
		fn(name)
	})
	return func() { monitor.UnregisterCallback(element) }
}

// DefaultInterface is the current default interface name, if known.
func (e *Engine) DefaultInterface() string {
	if monitor := e.box.Network().InterfaceMonitor(); monitor != nil {
		if iface := monitor.DefaultInterface(); iface != nil {
			return iface.Name
		}
	}
	return ""
}

// DialDirect opens a TCP connection to address ("host:port") past the VPN,
// through the system's own network, as the traffic of a direct rule goes.
func (e *Engine) DialDirect(ctx context.Context, address string) (net.Conn, error) {
	ob, ok := e.box.Outbound().Outbound(configgen.TagDirect)
	if !ok {
		return nil, fmt.Errorf("engine: config has no %q outbound", configgen.TagDirect)
	}
	return ob.DialContext(ctx, N.NetworkTCP, M.ParseSocksaddr(address))
}

// Close stops sing-box and releases the tunnel.
func (e *Engine) Close() error {
	err := e.box.Close()
	e.cancel()
	return err
}

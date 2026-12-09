// Package engine runs sing-box in-process and exposes what the failover
// controller and the traffic log need: switch the active route, probe one
// route, and resolve the "proxy" selector to the route behind it.
package engine

import (
	"context"
	"errors"
	"fmt"
	"time"

	box "github.com/sagernet/sing-box"
	"github.com/sagernet/sing-box/adapter"
	"github.com/sagernet/sing-box/common/urltest"
	"github.com/sagernet/sing-box/include"
	"github.com/sagernet/sing-box/option"
	"github.com/sagernet/sing-box/protocol/group"
	"github.com/sagernet/sing/common/control"
	sjson "github.com/sagernet/sing/common/json"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/internal/awg"
	"github.com/ProAnima/nearspan/core/internal/publicdns"
)

// Engine is one running sing-box instance.
type Engine struct {
	cancel   context.CancelFunc
	box      *box.Box
	selector *group.Selector
	targets  []string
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
// "public-only" DNS server (internal/publicdns).
func Context(parent context.Context) context.Context {
	outbounds := include.OutboundRegistry()
	awg.Register(outbounds)
	servers := include.DNSTransportRegistry()
	publicdns.Register(servers)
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
	return &Engine{cancel: cancel, box: instance}, nil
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

// PathFor turns an outbound tag into the path shown in the traffic log.
func (e *Engine) PathFor(tag string) string {
	if tag == configgen.TagProxy {
		return e.Selected()
	}
	return tag
}

// Probe checks one route by fetching the probe targets through it.
func (e *Engine) Probe(ctx context.Context, routeID string) (time.Duration, error) {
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

// Close stops sing-box and releases the tunnel.
func (e *Engine) Close() error {
	err := e.box.Close()
	e.cancel()
	return err
}

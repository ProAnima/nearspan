package awg

import (
	"context"
	"encoding/base64"
	"encoding/hex"
	"errors"
	"fmt"
	"io"
	"net"
	"net/netip"
	"strings"
	"sync"
	"time"

	"github.com/ProAnima/nearspan/core/internal/awg/netstack"
	"github.com/sagernet/gvisor/pkg/tcpip/adapters/gonet"
	"github.com/sagernet/sing-box/adapter"
	"github.com/sagernet/sing-box/adapter/outbound"
	"github.com/sagernet/sing-box/common/dialer"
	"github.com/sagernet/sing-box/log"
	M "github.com/sagernet/sing/common/metadata"
	N "github.com/sagernet/sing/common/network"
	"github.com/sagernet/sing/service"
)

// Type is the outbound type in a sing-box config.
const Type = "amneziawg"

// Register adds the "amneziawg" outbound to a sing-box outbound registry.
func Register(registry *outbound.Registry) {
	outbound.Register[Options](registry, Type, New)
}

// Outbound tunnels connections through one AmneziaWG (or WireGuard) peer:
// a userspace network stack behind amneziawg-go, whose UDP goes out through
// sing-box's own dialer (so it never loops back into the VPN tunnel). The
// tunnel itself is shared with every other outbound of this process that has
// the same options (see tunnel).
type Outbound struct {
	outbound.Adapter
	ctx       context.Context
	logger    log.ContextLogger
	options   Options
	dialer    N.Dialer
	dnsRouter adapter.DNSRouter
	// bound: this sing-box binds its sockets to the physical network
	// (route.auto_detect_interface). One of any other goes where the system's
	// routes lead, into the VPN once it is on (tunnel.pick).
	bound bool
	// now is the clock of the retries (tests replace it).
	now func() time.Time

	// joined closes once the outbound has its tunnel (Start), or was closed
	// without one.
	joined chan struct{}
	ending sync.Once

	mu     sync.Mutex
	tunnel *tunnel
	closed bool
	// conns are the open connections: they end with the outbound, also when
	// the tunnel goes on for another one.
	conns map[io.Closer]struct{}
}

// New builds the outbound; the tunnel comes up at Start.
func New(ctx context.Context, router adapter.Router, logger log.ContextLogger, tag string, options Options) (adapter.Outbound, error) {
	if err := options.check(); err != nil {
		return nil, err
	}
	outboundDialer, err := dialer.NewWithOptions(dialer.Options{
		Context:          ctx,
		Options:          options.DialerOptions,
		RemoteIsDomain:   !M.ParseAddr(options.Server).IsValid(),
		ResolverOnDetour: true,
	})
	if err != nil {
		return nil, err
	}
	network := service.FromContext[adapter.NetworkManager](ctx)
	return &Outbound{
		Adapter:   outbound.NewAdapterWithDialerOptions(Type, tag, []string{N.NetworkTCP, N.NetworkUDP}, options.DialerOptions),
		ctx:       ctx,
		logger:    logger,
		options:   options,
		dialer:    outboundDialer,
		dnsRouter: service.FromContext[adapter.DNSRouter](ctx),
		bound:     network != nil && network.AutoDetectInterface(),
		now:       time.Now,
		joined:    make(chan struct{}),
	}, nil
}

// defaultTunnelDNS are asked, through the tunnel, for the address of a
// destination given by name.
var defaultTunnelDNS = []netip.Addr{netip.MustParseAddr("1.1.1.1"), netip.MustParseAddr("8.8.8.8")}

// tunnelResolvers are the resolvers of defaultTunnelDNS the tunnel can reach:
// of a family its own addresses have, and inside its allowed IPs. None: the
// name is resolved by sing-box's DNS instead.
func tunnelResolvers(o Options) []netip.Addr {
	allowed := o.AllowedIPs
	if len(allowed) == 0 {
		allowed = []netip.Prefix{netip.MustParsePrefix("0.0.0.0/0"), netip.MustParsePrefix("::/0")}
	}
	var out []netip.Addr
	for _, server := range defaultTunnelDNS {
		family := false
		for _, a := range o.Address {
			family = family || a.Addr().Is4() == server.Is4()
		}
		inside := false
		for _, p := range allowed {
			inside = inside || p.Contains(server)
		}
		if family && inside {
			out = append(out, server)
		}
	}
	return out
}

// Start joins the tunnel, which comes up once the router runs (the peer's
// name may need sing-box's DNS). sing-box closes only what is added to the
// scope: it never calls Close by itself.
//
// The outbound leaves the tunnel as soon as its sing-box begins to close, not
// when its turn comes: a component that hangs in its own Close would keep the
// tunnel on the sockets of an engine that is gone (the service gives up on a
// stuck engine after 15 s and starts another).
func (o *Outbound) Start(stage adapter.StartStage, scope *adapter.Scope) error {
	if stage != adapter.StartStatePostStart {
		return nil
	}
	o.mu.Lock()
	defer o.mu.Unlock()
	if o.closed || o.tunnel != nil {
		return nil
	}
	scope.Add(o.Close)
	context.AfterFunc(scope.Context(), func() { _ = o.Close() })
	o.tunnel = join(o)
	close(o.joined)
	return nil
}

// net waits for the tunnel (tunnel.net).
func (o *Outbound) net(ctx context.Context) (*netstack.Net, error) {
	select {
	case <-o.joined:
	case <-ctx.Done():
		return nil, ctx.Err()
	}
	o.mu.Lock()
	t, closed := o.tunnel, o.closed
	o.mu.Unlock()
	if closed || t == nil {
		return nil, net.ErrClosed
	}
	return t.net(ctx)
}

// destination is where a connection goes. A name is resolved through the
// tunnel itself, the way the server of any other route resolves it: through
// sing-box's DNS it went out over the route in use, so a check of this route
// failed whenever that other route was slow or its DNS broken, and the time
// it took counted against this route's probe.
func (o *Outbound) destination(ctx context.Context, tnet *netstack.Net, d M.Socksaddr) (netip.AddrPort, error) {
	if d.IsIP() {
		return netip.AddrPortFrom(d.Addr.Unmap(), d.Port), nil
	}
	if len(tunnelResolvers(o.options)) > 0 {
		addr, err := lookupIn(ctx, tnet, d.Fqdn)
		if err == nil {
			return netip.AddrPortFrom(addr, d.Port), nil
		}
		var dnsErr *net.DNSError
		if ctx.Err() != nil || (errors.As(err, &dnsErr) && dnsErr.IsTimeout) {
			// Nothing came back through the tunnel: the tunnel does not
			// answer, which is not a name that does not resolve.
			return netip.AddrPort{}, fmt.Errorf("amneziawg: no answer through the tunnel (looking up %s): %w", d.Fqdn,
				context.DeadlineExceeded)
		}
		if errors.As(err, &dnsErr) && dnsErr.IsNotFound {
			return netip.AddrPort{}, err
		}
		// The resolvers refused or failed: sing-box's DNS may still know.
	}
	if o.dnsRouter == nil {
		return netip.AddrPort{}, errors.New("amneziawg: cannot resolve " + d.Fqdn)
	}
	addrs, err := o.dnsRouter.Lookup(ctx, d.Fqdn, adapter.DNSQueryOptions{})
	if err != nil || len(addrs) == 0 {
		return netip.AddrPort{}, fmt.Errorf("amneziawg: resolve %s: %v", d.Fqdn, err)
	}
	return netip.AddrPortFrom(addrs[0], d.Port), nil
}

// lookupIn resolves host through the tunnel's resolvers, an IPv4 address
// first (as sing-box's DNS gives them: the tunnel may carry no IPv6).
func lookupIn(ctx context.Context, tnet *netstack.Net, host string) (netip.Addr, error) {
	found, err := tnet.LookupContextHost(ctx, host)
	if err != nil {
		return netip.Addr{}, err
	}
	var first netip.Addr
	for _, s := range found {
		a, err := netip.ParseAddr(s)
		if err != nil {
			continue
		}
		if a.Unmap().Is4() {
			return a.Unmap(), nil
		}
		if !first.IsValid() {
			first = a
		}
	}
	if !first.IsValid() {
		return netip.Addr{}, &net.DNSError{Err: "no address", Name: host, IsNotFound: true}
	}
	return first, nil
}

// DialContext opens a connection through the tunnel.
func (o *Outbound) DialContext(ctx context.Context, network string, destination M.Socksaddr) (net.Conn, error) {
	tnet, err := o.net(ctx)
	if err != nil {
		return nil, err
	}
	addr, err := o.destination(ctx, tnet, destination)
	if err != nil {
		return nil, err
	}
	// A failed dial returns a nil net.Conn, never a nil *gonet.TCPConn in a
	// non-nil interface (a caller that closes "the connection" on error
	// would crash on it).
	switch N.NetworkName(network) {
	case N.NetworkTCP:
		c, err := tnet.DialContextTCPAddrPort(ctx, addr)
		if err != nil {
			return nil, err
		}
		kept := &tcpConn{c, o}
		if !o.keep(kept) {
			return nil, net.ErrClosed
		}
		return kept, nil
	case N.NetworkUDP:
		c, err := tnet.DialUDPAddrPort(netip.AddrPort{}, addr)
		if err != nil {
			return nil, err
		}
		kept := &udpConn{c, o}
		if !o.keep(kept) {
			return nil, net.ErrClosed
		}
		return kept, nil
	default:
		return nil, fmt.Errorf("amneziawg: network %s is not supported", network)
	}
}

// ListenPacket opens a UDP socket inside the tunnel.
func (o *Outbound) ListenPacket(ctx context.Context, destination M.Socksaddr) (net.PacketConn, error) {
	tnet, err := o.net(ctx)
	if err != nil {
		return nil, err
	}
	var dst netip.Addr
	if destination.IsIP() {
		dst = destination.Addr.Unmap()
	}
	c, err := tnet.ListenUDPFor(dst)
	if err != nil {
		return nil, err
	}
	kept := &udpConn{c, o}
	if !o.keep(kept) {
		return nil, net.ErrClosed
	}
	return kept, nil
}

// tcpConn and udpConn are connections of one outbound through the tunnel.
type tcpConn struct {
	*gonet.TCPConn
	o *Outbound
}

func (c *tcpConn) Close() error {
	c.o.forget(c)
	return c.TCPConn.Close()
}

type udpConn struct {
	*gonet.UDPConn
	o *Outbound
}

func (c *udpConn) Close() error {
	c.o.forget(c)
	return c.UDPConn.Close()
}

// keep remembers an open connection. When the outbound was closed while the
// connection was being made, it closes it and says false.
func (o *Outbound) keep(c io.Closer) bool {
	o.mu.Lock()
	closed := o.closed
	if !closed {
		if o.conns == nil {
			o.conns = map[io.Closer]struct{}{}
		}
		o.conns[c] = struct{}{}
	}
	o.mu.Unlock()
	if closed {
		_ = c.Close()
	}
	return !closed
}

func (o *Outbound) forget(c io.Closer) {
	o.mu.Lock()
	delete(o.conns, c)
	o.mu.Unlock()
}

// InterfaceUpdated tells the tunnel that the network changed.
func (o *Outbound) InterfaceUpdated(context.Context) {
	o.mu.Lock()
	t := o.tunnel
	o.mu.Unlock()
	if t != nil {
		t.networkChanged()
	}
}

var _ adapter.InterfaceUpdateListener = (*Outbound)(nil)

// Close ends the outbound's connections and leaves the tunnel, which goes
// down with the last outbound that uses it. A second caller waits for the
// first: once sing-box has closed, the outbound is off the tunnel.
func (o *Outbound) Close() error {
	o.ending.Do(o.end)
	return nil
}

func (o *Outbound) end() {
	o.mu.Lock()
	o.closed = true
	t, conns := o.tunnel, o.conns
	o.tunnel, o.conns = nil, nil
	if t == nil {
		close(o.joined)
	}
	o.mu.Unlock()
	for c := range conns {
		_ = c.Close()
	}
	if t != nil {
		t.leave(o)
	}
}

// check validates what a config must have.
func (opts Options) check() error {
	if opts.Server == "" || opts.ServerPort == 0 {
		return errors.New("amneziawg: server and server_port are required")
	}
	if len(opts.Address) == 0 {
		return errors.New("amneziawg: address (the tunnel's own IP) is required")
	}
	for name, key := range map[string]string{"private_key": opts.PrivateKey, "peer_public_key": opts.PeerPublicKey} {
		if b, err := base64.StdEncoding.DecodeString(key); err != nil || len(b) != 32 {
			return fmt.Errorf("amneziawg: %s is not a 32-byte base64 key", name)
		}
	}
	if opts.PreSharedKey != "" {
		if b, err := base64.StdEncoding.DecodeString(opts.PreSharedKey); err != nil || len(b) != 32 {
			return errors.New("amneziawg: pre_shared_key is not a 32-byte base64 key")
		}
	}
	if opts.MTU != 0 && (opts.MTU < 68 || opts.MTU > 65535) {
		return errors.New("amneziawg: mtu must be between 68 and 65535")
	}
	return opts.Amnezia.check()
}

// uapi is the device's configuration in amneziawg-go's text protocol.
func (opts Options) uapi(peer netip.AddrPort) (string, error) {
	hexKey := func(b64 string) string {
		b, _ := base64.StdEncoding.DecodeString(b64)
		return hex.EncodeToString(b)
	}
	var b strings.Builder
	fmt.Fprintf(&b, "private_key=%s", hexKey(opts.PrivateKey))
	b.WriteString(opts.Amnezia.uapi())
	fmt.Fprintf(&b, "\npublic_key=%s", hexKey(opts.PeerPublicKey))
	if opts.PreSharedKey != "" {
		fmt.Fprintf(&b, "\npreshared_key=%s", hexKey(opts.PreSharedKey))
	}
	fmt.Fprintf(&b, "\nendpoint=%s", peer)
	if opts.PersistentKeepalive != 0 {
		fmt.Fprintf(&b, "\npersistent_keepalive_interval=%d", opts.PersistentKeepalive)
	}
	allowed := opts.AllowedIPs
	if len(allowed) == 0 {
		allowed = []netip.Prefix{netip.MustParsePrefix("0.0.0.0/0"), netip.MustParsePrefix("::/0")}
	}
	for _, p := range allowed {
		fmt.Fprintf(&b, "\nallowed_ip=%s", p)
	}
	return b.String() + "\n", nil
}

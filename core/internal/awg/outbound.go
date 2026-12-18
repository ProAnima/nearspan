package awg

import (
	"context"
	"encoding/base64"
	"encoding/hex"
	"errors"
	"fmt"
	"net"
	"net/netip"
	"strings"
	"sync"
	"time"

	"github.com/ProAnima/nearspan/core/internal/awg/netstack"
	"github.com/amnezia-vpn/amneziawg-go/device"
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
// sing-box's own dialer (so it never loops back into the VPN tunnel).
type Outbound struct {
	outbound.Adapter
	ctx       context.Context
	logger    log.ContextLogger
	options   Options
	dialer    N.Dialer
	dnsRouter adapter.DNSRouter

	mu   sync.Mutex
	dev  *device.Device
	tnet *netstack.Net
	bind *bind
	// tunnelDNS are the resolvers asked through the tunnel (tunnelResolvers).
	tunnelDNS []netip.Addr
	// err is why the last start failed; fails counts the failed starts in a
	// row, and retryAt is when the next may be made (see net).
	err     error
	fails   int
	retryAt time.Time
	// ready closes once the first start has ended; restart is the start
	// under way after it, if any.
	ready   chan struct{}
	restart chan struct{}
	closed  bool
	// now is the clock of the retries (tests replace it).
	now func() time.Time
}

// retryDelays space the starts of a tunnel that failed to start: the
// first comes back within a second (a network that is coming up after a
// boot or a wake), then they thin out to one in half a minute.
var retryDelays = []time.Duration{time.Second, 2 * time.Second, 5 * time.Second, 10 * time.Second, 30 * time.Second}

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
	return &Outbound{
		Adapter:   outbound.NewAdapterWithDialerOptions(Type, tag, []string{N.NetworkTCP, N.NetworkUDP}, options.DialerOptions),
		ctx:       ctx,
		logger:    logger,
		options:   options,
		dialer:    outboundDialer,
		dnsRouter: service.FromContext[adapter.DNSRouter](ctx),
		tunnelDNS: tunnelResolvers(options),
		ready:     make(chan struct{}),
		now:       time.Now,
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

// Start brings the tunnel up once the router runs (the peer's name may
// need sing-box's DNS).
func (o *Outbound) Start(stage adapter.StartStage, _ *adapter.Scope) error {
	if stage != adapter.StartStatePostStart {
		return nil
	}
	go o.up()
	return nil
}

func (o *Outbound) up() {
	o.try()
	close(o.ready)
}

// try makes one start and keeps its outcome: a failure is retried, by the
// first connection after retryAt (net) or by a change of network
// (InterfaceUpdated). A start that failed once - no network yet right
// after a boot or a wake, the server's name not resolving yet - used to
// leave the route dead until the VPN restarted, probed and found down
// every minute for hours.
func (o *Outbound) try() {
	err := o.startGuarded()
	o.mu.Lock()
	fails := o.fails
	if err == nil {
		o.err, o.fails, o.retryAt = nil, 0, time.Time{}
	} else {
		o.err = err
		o.retryAt = o.now().Add(retryDelays[min(o.fails, len(retryDelays)-1)])
		o.fails++
	}
	o.mu.Unlock()
	switch {
	case err != nil && fails == 0:
		o.logger.Error("amneziawg: ", err)
	case err != nil:
		o.logger.Debug("amneziawg: start ", fails+1, ": ", err)
	case fails > 0:
		o.logger.Info("amneziawg: up after ", fails, " failed starts")
	}
}

// retry starts the tunnel again in the background, unless a start is under
// way already; it returns the channel that closes when that start ends.
// Caller holds mu.
func (o *Outbound) retry() chan struct{} {
	if o.restart == nil {
		done := make(chan struct{})
		o.restart = done
		go func() {
			o.try()
			o.mu.Lock()
			o.restart = nil
			o.mu.Unlock()
			close(done)
		}()
	}
	return o.restart
}

// startGuarded is start that cannot take the process down: it runs in a
// goroutine of its own, and amneziawg-go has panicked on settings before
// (its template parser). A panic is this route failing, nothing more.
func (o *Outbound) startGuarded() (err error) {
	defer func() {
		if r := recover(); r != nil {
			err = fmt.Errorf("amneziawg: start failed: %v", r)
		}
	}()
	return o.start()
}

func (o *Outbound) start() error {
	peer, err := o.resolvePeer()
	if err != nil {
		return err
	}
	var locals []netip.Addr
	for _, p := range o.options.Address {
		locals = append(locals, p.Addr())
	}
	mtu := int(o.options.MTU)
	if mtu == 0 {
		mtu = 1420
	}
	tunDev, tnet, err := netstack.CreateNetTUN(locals, o.tunnelDNS, mtu)
	if err != nil {
		return fmt.Errorf("amneziawg: network stack: %w", err)
	}
	b := &bind{ctx: o.ctx, dialer: o.dialer, peer: peer}
	logger := &device.Logger{
		Verbosef: func(string, ...any) {},
		Errorf: func(format string, args ...any) {
			o.logger.Debug("amneziawg: " + strings.ToLower(fmt.Sprintf(format, args...)))
		},
	}
	dev := device.NewDevice(tunDev, b, logger)
	conf, err := o.options.uapi(peer)
	if err != nil {
		dev.Close()
		return err
	}
	if err := dev.IpcSet(conf); err != nil {
		dev.Close()
		return fmt.Errorf("amneziawg: configure: %w", err)
	}
	if err := dev.Up(); err != nil {
		dev.Close()
		return fmt.Errorf("amneziawg: up: %w", err)
	}
	o.mu.Lock()
	defer o.mu.Unlock()
	if o.closed {
		dev.Close()
		return net.ErrClosed
	}
	o.dev, o.tnet, o.bind = dev, tnet, b
	return nil
}

func (o *Outbound) resolvePeer() (netip.AddrPort, error) {
	if addr := M.ParseAddr(o.options.Server); addr.IsValid() {
		return netip.AddrPortFrom(addr, o.options.ServerPort), nil
	}
	if o.dnsRouter == nil {
		return netip.AddrPort{}, errors.New("amneziawg: no DNS to resolve " + o.options.Server)
	}
	addrs, err := o.dnsRouter.Lookup(o.ctx, o.options.Server, adapter.DNSQueryOptions{})
	if err != nil || len(addrs) == 0 {
		return netip.AddrPort{}, fmt.Errorf("amneziawg: resolve %s: %v", o.options.Server, err)
	}
	return netip.AddrPortFrom(addrs[0], o.options.ServerPort), nil
}

// net waits for the tunnel. When the last start failed and its wait is over
// (retryAt), the caller has it started again and waits for that start.
func (o *Outbound) net(ctx context.Context) (*netstack.Net, error) {
	select {
	case <-o.ready:
	case <-ctx.Done():
		return nil, ctx.Err()
	}
	o.mu.Lock()
	var restart chan struct{}
	if o.tnet == nil && !o.closed && (o.restart != nil || !o.now().Before(o.retryAt)) {
		restart = o.retry()
	}
	o.mu.Unlock()
	if restart != nil {
		select {
		case <-restart:
		case <-ctx.Done():
			return nil, ctx.Err()
		}
	}
	o.mu.Lock()
	defer o.mu.Unlock()
	switch {
	case o.tnet != nil:
		return o.tnet, nil
	case o.closed || o.err == nil:
		return nil, net.ErrClosed
	}
	return nil, o.err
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
	if len(o.tunnelDNS) > 0 {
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
		return c, nil
	case N.NetworkUDP:
		c, err := tnet.DialUDPAddrPort(netip.AddrPort{}, addr)
		if err != nil {
			return nil, err
		}
		return c, nil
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
	return c, nil
}

// InterfaceUpdated rebinds the tunnel's socket after the network changed
// (Wi-Fi <-> cable, resume): the old socket is tied to the interface it
// was opened on. A tunnel that failed to start is started again at once:
// the new network may be what it lacked.
func (o *Outbound) InterfaceUpdated(context.Context) {
	o.mu.Lock()
	dev := o.dev
	select {
	case <-o.ready:
		if dev == nil && !o.closed {
			o.retryAt = time.Time{}
			o.retry()
		}
	default:
	}
	o.mu.Unlock()
	if dev != nil {
		if err := dev.BindUpdate(); err != nil {
			o.logger.Debug("amneziawg: rebind: ", err)
		}
	}
}

var _ adapter.InterfaceUpdateListener = (*Outbound)(nil)

// Close takes the tunnel down.
func (o *Outbound) Close() error {
	o.mu.Lock()
	o.closed = true
	dev := o.dev
	o.dev, o.tnet = nil, nil
	o.mu.Unlock()
	if dev != nil {
		dev.Close()
	}
	return nil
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

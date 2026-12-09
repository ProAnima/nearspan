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

	mu     sync.Mutex
	dev    *device.Device
	tnet   *netstack.Net
	bind   *bind
	err    error
	ready  chan struct{}
	closed bool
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
	return &Outbound{
		Adapter:   outbound.NewAdapterWithDialerOptions(Type, tag, []string{N.NetworkTCP, N.NetworkUDP}, options.DialerOptions),
		ctx:       ctx,
		logger:    logger,
		options:   options,
		dialer:    outboundDialer,
		dnsRouter: service.FromContext[adapter.DNSRouter](ctx),
		ready:     make(chan struct{}),
	}, nil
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
	err := o.startGuarded()
	o.mu.Lock()
	o.err = err
	o.mu.Unlock()
	if err != nil {
		o.logger.Error("amneziawg: ", err)
	}
	close(o.ready)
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
	tunDev, tnet, err := netstack.CreateNetTUN(locals, nil, mtu)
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

// net waits for the tunnel (or its failure).
func (o *Outbound) net(ctx context.Context) (*netstack.Net, error) {
	select {
	case <-o.ready:
	case <-ctx.Done():
		return nil, ctx.Err()
	}
	o.mu.Lock()
	defer o.mu.Unlock()
	if o.err != nil {
		return nil, o.err
	}
	if o.tnet == nil {
		return nil, net.ErrClosed
	}
	return o.tnet, nil
}

func (o *Outbound) destination(ctx context.Context, d M.Socksaddr) (netip.AddrPort, error) {
	if d.IsIP() {
		return netip.AddrPortFrom(d.Addr.Unmap(), d.Port), nil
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

// DialContext opens a connection through the tunnel.
func (o *Outbound) DialContext(ctx context.Context, network string, destination M.Socksaddr) (net.Conn, error) {
	tnet, err := o.net(ctx)
	if err != nil {
		return nil, err
	}
	addr, err := o.destination(ctx, destination)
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
// was opened on.
func (o *Outbound) InterfaceUpdated(context.Context) {
	o.mu.Lock()
	dev := o.dev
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

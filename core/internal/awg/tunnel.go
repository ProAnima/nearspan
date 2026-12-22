package awg

import (
	"context"
	"crypto/sha256"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"net/netip"
	"slices"
	"strings"
	"sync"
	"sync/atomic"
	"time"

	"github.com/ProAnima/nearspan/core/internal/awg/netstack"
	"github.com/amnezia-vpn/amneziawg-go/device"
	"github.com/sagernet/sing-box/adapter"
	M "github.com/sagernet/sing/common/metadata"
	N "github.com/sagernet/sing/common/network"
)

// tunnel is one AmneziaWG device and the outbounds that use it: every
// outbound of this process with the same options.
//
// A WireGuard server knows a peer by its key alone. It keeps one session
// with it, that of the last handshake, and one address, that of its last
// packet. On Windows and Linux the VPN and the private network are two
// sing-box instances with the same routes, and each used to have a device of
// its own with the route's one key. After a handshake of either, the server
// answered both with the keys of that one, and the other could not read the
// answers until its own next handshake: the checks of a route that worked
// failed about every third minute, on every AmneziaWG route at once.
type tunnel struct {
	id        tunnelID
	options   Options
	tunnelDNS []netip.Addr
	now       func() time.Time

	// host is the outbound whose sing-box carries the tunnel's UDP,
	// resolves the peer's name and keeps its log: one of users (pick).
	host atomic.Pointer[Outbound]

	mu    sync.Mutex
	users []*Outbound
	dev   *device.Device
	tnet  *netstack.Net
	bind  *bind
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
}

// tunnelID tells tunnels apart by all of their options: the same key with
// another server is another route, whose checks must not pass through this
// one.
type tunnelID [sha256.Size]byte

func (opts Options) id() (tunnelID, error) {
	b, err := json.Marshal(opts)
	if err != nil {
		return tunnelID{}, err
	}
	return sha256.Sum256(b), nil
}

// tunnels are the tunnels in use. Lock order: tunnels, then a tunnel's mu.
var tunnels = struct {
	sync.Mutex
	byID map[tunnelID]*tunnel
}{byID: map[tunnelID]*tunnel{}}

// pick makes the first user whose sockets are bound to the physical network
// the host, or the first of all when there is none, and says whether that is
// another one than before. The speed test's sing-box, which runs while the
// VPN is off, binds none: a tunnel left on its socket would run into the VPN
// when that is turned on meanwhile. Caller holds mu.
func (t *tunnel) pick() bool {
	host := t.users[0]
	if i := slices.IndexFunc(t.users, func(o *Outbound) bool { return o.bound }); i >= 0 {
		host = t.users[i]
	}
	return t.host.Swap(host) != host
}

// carry takes the running tunnel to a socket of the present host.
func (t *tunnel) carry(dev *device.Device, b *bind) {
	b.move()
	// The server answers the address of the last packet it had: tell it the
	// new one now, not at the next keepalive.
	dev.SendKeepalivesToPeersWithCurrentKeypair()
}

// join gives the outbound its tunnel: the one that runs already, or a new
// one, which starts in the background.
func join(o *Outbound) *tunnel {
	id, err := o.options.id()
	tunnels.Lock()
	defer tunnels.Unlock()
	t := tunnels.byID[id]
	fresh := t == nil || err != nil
	if fresh {
		t = &tunnel{
			id: id, options: o.options, tunnelDNS: tunnelResolvers(o.options),
			now: o.now, ready: make(chan struct{}),
		}
		if err == nil {
			tunnels.byID[id] = t
		}
	}
	t.mu.Lock()
	t.users = append(t.users, o)
	moved, dev, b := t.pick(), t.dev, t.bind
	t.mu.Unlock()
	switch {
	case fresh:
		go t.up()
	case moved && dev != nil:
		go t.carry(dev, b)
	}
	return t
}

// leave takes the outbound off the tunnel. The last one takes the tunnel
// down; when it was the host, the next one carries the tunnel on, with its
// session and the connections of the others.
func (t *tunnel) leave(o *Outbound) {
	tunnels.Lock()
	t.mu.Lock()
	i := slices.Index(t.users, o)
	if i < 0 {
		t.mu.Unlock()
		tunnels.Unlock()
		return
	}
	t.users = slices.Delete(t.users, i, i+1)
	dev, b, last, moved := t.dev, t.bind, len(t.users) == 0, false
	if last {
		t.closed = true
		t.dev, t.tnet, t.bind = nil, nil, nil
		if tunnels.byID[t.id] == t {
			delete(tunnels.byID, t.id)
		}
	} else {
		moved = t.pick()
	}
	t.mu.Unlock()
	tunnels.Unlock()
	switch {
	case dev == nil:
	case last:
		dev.Close()
	case moved:
		t.carry(dev, b)
	}
}

// via is the host's way to the network (bind.via).
func (t *tunnel) via() (context.Context, N.Dialer) {
	host := t.host.Load()
	return host.ctx, host.dialer
}

func (t *tunnel) up() {
	t.try()
	close(t.ready)
}

// retryDelays space the starts of a tunnel that failed to start: the
// first comes back within a second (a network that is coming up after a
// boot or a wake), then they thin out to one in half a minute.
var retryDelays = []time.Duration{time.Second, 2 * time.Second, 5 * time.Second, 10 * time.Second, 30 * time.Second}

// try makes one start and keeps its outcome: a failure is retried, by the
// first connection after retryAt (net) or by a change of network
// (networkChanged). A start that failed once - no network yet right
// after a boot or a wake, the server's name not resolving yet - used to
// leave the route dead until the VPN restarted, probed and found down
// every minute for hours.
func (t *tunnel) try() {
	logger := t.host.Load().logger
	err := t.startGuarded()
	t.mu.Lock()
	fails := t.fails
	if err == nil {
		t.err, t.fails, t.retryAt = nil, 0, time.Time{}
	} else {
		t.err = err
		t.retryAt = t.now().Add(retryDelays[min(t.fails, len(retryDelays)-1)])
		t.fails++
		if len(t.users) > 1 {
			// The next start is made by another sing-box: what kept this
			// one from the server (its DNS, say) may not be in its way.
			host := t.host.Load()
			if i := slices.Index(t.users, host); i >= 0 {
				t.users = append(slices.Delete(t.users, i, i+1), host)
			}
			t.pick()
		}
	}
	t.mu.Unlock()
	switch {
	case err != nil && fails == 0:
		logger.Error("amneziawg: ", err)
	case err != nil:
		logger.Debug("amneziawg: start ", fails+1, ": ", err)
	case fails > 0:
		logger.Info("amneziawg: up after ", fails, " failed starts")
	}
}

// retry starts the tunnel again in the background, unless a start is under
// way already; it returns the channel that closes when that start ends.
// Caller holds mu.
func (t *tunnel) retry() chan struct{} {
	if t.restart == nil {
		done := make(chan struct{})
		t.restart = done
		go func() {
			t.try()
			t.mu.Lock()
			t.restart = nil
			t.mu.Unlock()
			close(done)
		}()
	}
	return t.restart
}

// startGuarded is start that cannot take the process down: it runs in a
// goroutine of its own, and amneziawg-go has panicked on settings before
// (its template parser). A panic is this route failing, nothing more.
func (t *tunnel) startGuarded() (err error) {
	defer func() {
		if r := recover(); r != nil {
			err = fmt.Errorf("amneziawg: start failed: %v", r)
		}
	}()
	return t.start()
}

func (t *tunnel) start() error {
	host := t.host.Load()
	peer, err := t.resolvePeer()
	if err != nil {
		return err
	}
	var locals []netip.Addr
	for _, p := range t.options.Address {
		locals = append(locals, p.Addr())
	}
	mtu := int(t.options.MTU)
	if mtu == 0 {
		mtu = 1420
	}
	tunDev, tnet, err := netstack.CreateNetTUN(locals, t.tunnelDNS, mtu)
	if err != nil {
		return fmt.Errorf("amneziawg: network stack: %w", err)
	}
	b := &bind{via: t.via, peer: peer}
	logger := &device.Logger{
		Verbosef: func(string, ...any) {},
		Errorf: func(format string, args ...any) {
			t.host.Load().logger.Debug("amneziawg: " + strings.ToLower(fmt.Sprintf(format, args...)))
		},
	}
	dev := device.NewDevice(tunDev, b, logger)
	conf, err := t.options.uapi(peer)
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
	t.mu.Lock()
	closed := t.closed
	if !closed {
		t.dev, t.tnet, t.bind = dev, tnet, b
	}
	moved := t.host.Load() != host
	t.mu.Unlock()
	switch {
	case closed:
		dev.Close()
		return net.ErrClosed
	case moved:
		// The host changed during the start: the socket may be the old one's.
		t.carry(dev, b)
	}
	return nil
}

func (t *tunnel) resolvePeer() (netip.AddrPort, error) {
	if addr := M.ParseAddr(t.options.Server); addr.IsValid() {
		return netip.AddrPortFrom(addr, t.options.ServerPort), nil
	}
	host := t.host.Load()
	if host.dnsRouter == nil {
		return netip.AddrPort{}, errors.New("amneziawg: no DNS to resolve " + t.options.Server)
	}
	addrs, err := host.dnsRouter.Lookup(host.ctx, t.options.Server, adapter.DNSQueryOptions{})
	if err != nil || len(addrs) == 0 {
		return netip.AddrPort{}, fmt.Errorf("amneziawg: resolve %s: %v", t.options.Server, err)
	}
	return netip.AddrPortFrom(addrs[0], t.options.ServerPort), nil
}

// net waits for the tunnel. When the last start failed and its wait is over
// (retryAt), the caller has it started again and waits for that start.
func (t *tunnel) net(ctx context.Context) (*netstack.Net, error) {
	select {
	case <-t.ready:
	case <-ctx.Done():
		return nil, ctx.Err()
	}
	t.mu.Lock()
	var restart chan struct{}
	if t.tnet == nil && !t.closed && (t.restart != nil || !t.now().Before(t.retryAt)) {
		restart = t.retry()
	}
	t.mu.Unlock()
	if restart != nil {
		select {
		case <-restart:
		case <-ctx.Done():
			return nil, ctx.Err()
		}
	}
	t.mu.Lock()
	defer t.mu.Unlock()
	switch {
	case t.tnet != nil:
		return t.tnet, nil
	case t.closed || t.err == nil:
		return nil, net.ErrClosed
	}
	return nil, t.err
}

// networkChanged rebinds the tunnel's socket after the network changed
// (Wi-Fi <-> cable, resume): the old socket is tied to the interface it
// was opened on. A tunnel that failed to start is started again at once:
// the new network may be what it lacked.
func (t *tunnel) networkChanged() {
	t.mu.Lock()
	dev := t.dev
	select {
	case <-t.ready:
		if dev == nil && !t.closed {
			t.retryAt = time.Time{}
			t.retry()
		}
	default:
	}
	t.mu.Unlock()
	if dev != nil {
		t.rebind(dev)
	}
}

func (t *tunnel) rebind(dev *device.Device) {
	if err := dev.BindUpdate(); err != nil {
		t.host.Load().logger.Debug("amneziawg: rebind: ", err)
	}
}

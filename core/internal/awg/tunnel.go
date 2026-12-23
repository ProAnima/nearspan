package awg

import (
	"context"
	"crypto/sha256"
	"encoding/json"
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
	// under way after it, if any. again: something changed meanwhile, and a
	// start that fails is followed by another at once; abort ends its lookup
	// of the server's name (see wake).
	ready   chan struct{}
	restart chan struct{}
	again   bool
	abort   context.CancelFunc
	closed  bool
	// The watch over a tunnel that runs, and the lock of those who look for
	// its server (peer.go); taken before mu.
	watch  watch
	search sync.Mutex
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
	if !fresh && t.idle() {
		// The others could not start it. This one has a way of its own, so
		// it makes the next start, and does not sit out their wait.
		t.users = slices.Insert(t.users, 0, o)
	} else {
		t.users = append(t.users, o)
	}
	moved, dev, b := t.pick(), t.dev, t.bind
	if !fresh {
		t.wake(false)
	}
	t.mu.Unlock()
	switch {
	case fresh:
		go t.up()
	case dev != nil:
		go func() {
			if moved {
				t.carry(dev, b)
			}
			t.follow(dev, b)
		}()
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
	} else if moved = t.pick(); moved {
		t.wake(true)
	}
	if last && t.abort != nil {
		t.abort()
	}
	t.mu.Unlock()
	tunnels.Unlock()
	switch {
	case dev == nil:
	case last:
		b.shut()
		dev.Close()
	case moved:
		// At once, but for a route that goes through the proxy: the end of
		// this engine does not wait for the other one's connection to that.
		carried := make(chan struct{})
		go func() { t.carry(dev, b); close(carried) }()
		select {
		case <-carried:
		case <-time.After(time.Second):
		}
	}
}

// via is the host's way to the network (bind.via).
func (t *tunnel) via() (context.Context, N.Dialer) {
	host := t.host.Load()
	return host.ctx, host.dialer
}

func (t *tunnel) up() { t.starts(func() { close(t.ready) }) }

// starts makes a start, and another one for as long as one fails after
// something changed that may let the next succeed (wake). ended is called
// with mu held.
func (t *tunnel) starts(ended func()) {
	for {
		t.try()
		t.mu.Lock()
		if !t.again || t.dev != nil || t.closed {
			ended()
			t.mu.Unlock()
			return
		}
		t.mu.Unlock()
	}
}

// idle: the tunnel is down, and no start is under way. Caller holds mu.
func (t *tunnel) idle() bool {
	select {
	case <-t.ready:
		return t.dev == nil && t.restart == nil && !t.closed
	default:
		return false
	}
}

// wake starts a tunnel that is down at once: another engine joined it, the
// one that carried it left, or the network changed. A start under way is
// followed by another if it fails; stale says that it can only fail now, and
// ends its wait for the server's name. Caller holds mu.
func (t *tunnel) wake(stale bool) {
	if t.dev != nil || t.closed {
		return
	}
	idle := t.idle()
	t.again, t.fails = true, 0
	if stale && t.abort != nil {
		t.abort()
	}
	if idle {
		t.retry()
	}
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
	t.mu.Lock()
	t.again = false
	starter := t.host.Load()
	t.mu.Unlock()
	logger := starter.logger
	err := t.startGuarded(starter)
	t.mu.Lock()
	fails, quiet := t.fails, t.again || t.closed
	if err == nil {
		t.err, t.fails, t.retryAt = nil, 0, time.Time{}
	} else {
		t.err = err
		t.retryAt = t.now().Add(retryDelays[min(t.fails, len(retryDelays)-1)])
		t.fails++
		if i := slices.Index(t.users, starter); i >= 0 && len(t.users) > 1 {
			// The next start is made by another sing-box: what kept this
			// one from the server (its DNS, say) may not be in its way.
			t.users = append(slices.Delete(t.users, i, i+1), starter)
			t.pick()
		}
	}
	t.mu.Unlock()
	switch {
	case err != nil && fails == 0 && !quiet:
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
		go t.starts(func() { t.restart = nil; close(done) })
	}
	return t.restart
}

// startGuarded is start that cannot take the process down: it runs in a
// goroutine of its own, and amneziawg-go has panicked on settings before
// (its template parser). A panic is this route failing, nothing more.
func (t *tunnel) startGuarded(host *Outbound) (err error) {
	defer func() {
		if r := recover(); r != nil {
			err = fmt.Errorf("amneziawg: start failed: %v", r)
		}
	}()
	return t.start(host)
}

func (t *tunnel) start(host *Outbound) error {
	ctx, cancel := context.WithCancel(host.ctx)
	defer cancel()
	t.mu.Lock()
	if t.closed || t.again {
		cancel()
	}
	t.abort = cancel
	t.mu.Unlock()
	peers, err := t.lookup(ctx, host)
	t.mu.Lock()
	t.abort = nil
	t.mu.Unlock()
	if err != nil {
		return err
	}
	peer := peers[0]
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
		t.look()
		return t.tnet, nil
	case t.closed || t.err == nil:
		return nil, net.ErrClosed
	}
	return nil, t.err
}

// networkChanged rebinds the tunnel's socket after the network changed
// (Wi-Fi <-> cable, resume): the old socket is tied to the interface it
// was opened on. A tunnel that is down is started again at once: the new
// network may be what it lacked.
func (t *tunnel) networkChanged() {
	t.mu.Lock()
	dev, b := t.dev, t.bind
	t.wake(true)
	t.mu.Unlock()
	if dev != nil {
		t.rebind(dev)
		go t.follow(dev, b)
	}
}

func (t *tunnel) rebind(dev *device.Device) {
	if err := dev.BindUpdate(); err != nil {
		t.host.Load().logger.Debug("amneziawg: rebind: ", err)
	}
}

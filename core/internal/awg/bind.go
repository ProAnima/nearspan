package awg

import (
	"context"
	"errors"
	"net"
	"net/netip"
	"sync"
	"time"

	"github.com/amnezia-vpn/amneziawg-go/conn"
	M "github.com/sagernet/sing/common/metadata"
	N "github.com/sagernet/sing/common/network"
)

// bind carries the tunnel's UDP through a sing-box dialer: on a VPN it is
// bound to the physical network, so the tunnel never routes into itself.
//
// A read that fails is never handed to amneziawg-go: its receive goroutine
// ends for good on any error that is not temporary (and after ten temporary
// ones in a row), and the tunnel then sends but never receives again until
// the next change of network rebinds it. Here the socket that failed is
// replaced by a new one and the reading goes on; only Close ends it.
//
// Nor does a rebind (device.BindUpdate: Close, then Open) fail once the
// tunnel has started. amneziawg-go gives up on the first error of either and
// leaves the tunnel without a socket, and a change of network made both:
// sing-box closes every socket before it says that the network changed, so
// Close met one that was closed already, and after a wake there may be no
// network to open one on yet. The tunnel then stayed dead until the change
// after that, hours later or never. So Close has no errors, and an Open
// without a network leaves it to the reader to open the socket once there is
// one.
//
// Opening a socket may take many seconds: a route that goes through the proxy
// connects to that first. It is never done under mu, and it ends with the
// bind, so the end of an engine does not wait for it.
type bind struct {
	// via is the sing-box whose dialer opens the sockets, and its context.
	// It changes when the one that carried the tunnel stops (tunnel.leave).
	via func() (context.Context, N.Dialer)
	// pause is how long a reader waits before it replaces a socket that
	// failed, doubling up to 16 times that while it keeps failing; zero
	// uses defaultPause.
	pause time.Duration

	mu sync.Mutex
	// peer is the server's address, which the sockets are opened for.
	peer netip.AddrPort
	open bool
	// pc is nil while the bind is open but no socket could be opened yet.
	pc net.PacketConn
	// gen counts the Opens: the reader of an earlier one has ended. life
	// ends with the current one (end), moves counts the moves.
	gen, moves uint64
	life       context.Context
	end        context.CancelFunc
	// redial ends the reader's own attempt at a new socket (replace).
	redial context.CancelFunc
	// began: an Open had a socket, so the tunnel has started.
	began bool
	// over: the tunnel is going down, nothing is opened any more.
	over bool
}

// socket is an open socket and the context it was opened with, which ends
// when it is closed: what carries it may live by that context.
type socket struct {
	net.PacketConn
	cancel context.CancelFunc
}

func (s *socket) Close() error {
	err := s.PacketConn.Close()
	s.cancel()
	return err
}

// defaultPause: see bind.pause.
const defaultPause = 250 * time.Millisecond

var _ conn.Bind = (*bind)(nil)

// errNoSocket: the bind is open, and waits for a network to open a socket on.
var errNoSocket = errors.New("amneziawg: no network to send on yet")

// dial opens a socket of the present via for peer, unless life ends first.
// Caller does not hold mu.
func (b *bind) dial(life context.Context, peer netip.AddrPort) (net.PacketConn, error) {
	ctx, dialer := b.via()
	ctx, cancel := context.WithCancel(ctx)
	stop := context.AfterFunc(life, cancel)
	pc, err := dialer.ListenPacket(ctx, M.SocksaddrFromNetIP(peer))
	if err != nil {
		stop()
		cancel()
		return nil, err
	}
	return &socket{pc, func() { stop(); cancel() }}, nil
}

// put makes pc the bind's socket if it is wanted still (asked under mu), and
// closes the one that is not needed: the one before it, or pc itself.
func (b *bind) put(pc net.PacketConn, wanted func() bool) {
	b.mu.Lock()
	unneeded := pc
	if b.open && wanted() {
		unneeded, b.pc = b.pc, pc
	}
	b.mu.Unlock()
	if unneeded != nil {
		_ = unneeded.Close()
	}
}

// move takes the tunnel to a new socket, of the present via and for the
// present peer. When none can be opened yet the open one stays: once it
// fails, the reader replaces it.
func (b *bind) move() {
	b.mu.Lock()
	if !b.open {
		b.mu.Unlock()
		return
	}
	b.moves++
	gen, move, life, peer := b.gen, b.moves, b.life, b.peer
	b.mu.Unlock()
	pc, err := b.dial(life, peer)
	if err != nil {
		return
	}
	b.put(pc, func() bool {
		if b.gen != gen || b.moves != move {
			return false // a later one is on its way
		}
		if b.redial != nil {
			b.redial() // the reader need not wait for a socket of its own
		}
		return true
	})
}

// server is the address the sockets are opened for; toward changes it, for
// the next one.
func (b *bind) server() netip.AddrPort {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.peer
}

func (b *bind) toward(peer netip.AddrPort) {
	b.mu.Lock()
	defer b.mu.Unlock()
	b.peer = peer
}

// shut ends what is being opened, for good: the tunnel is about to close.
func (b *bind) shut() {
	b.mu.Lock()
	defer b.mu.Unlock()
	b.over = true
	if b.end != nil {
		b.end()
	}
}

func (b *bind) Open(uint16) ([]conn.ReceiveFunc, uint16, error) {
	b.mu.Lock()
	switch {
	case b.over:
		b.mu.Unlock()
		return nil, 0, net.ErrClosed
	case b.open:
		b.mu.Unlock()
		return nil, 0, conn.ErrBindAlreadyOpen
	}
	b.open = true
	b.gen++
	b.life, b.end = context.WithCancel(context.Background())
	gen, life, peer, began := b.gen, b.life, b.peer, b.began
	b.mu.Unlock()
	pc, err := b.dial(life, peer)
	switch {
	case err == nil:
		b.put(pc, func() bool {
			b.began = true
			return b.gen == gen && b.pc == nil
		})
	case !began:
		// The tunnel's start tells why, and is made again (tunnel.try).
		_ = b.Close()
		return nil, 0, err
	}
	receive := func(packets [][]byte, sizes []int, eps []conn.Endpoint) (int, error) {
		for failures := 0; ; failures++ {
			pc, open := b.reader(gen)
			if !open {
				return 0, net.ErrClosed
			}
			if pc != nil {
				n, from, err := pc.ReadFrom(packets[0])
				if err == nil {
					sizes[0] = n
					eps[0] = endpoint(M.SocksaddrFromNet(from).AddrPort())
					return 1, nil
				}
			}
			if !b.replace(gen, life, pc, failures) {
				return 0, net.ErrClosed
			}
		}
	}
	return []conn.ReceiveFunc{receive}, 0, nil
}

// reader is the socket the reader of Open number gen reads, nil while there
// is none yet; false once that Open has been closed.
func (b *bind) reader(gen uint64) (net.PacketConn, bool) {
	b.mu.Lock()
	defer b.mu.Unlock()
	if b.gen != gen || !b.open {
		return nil, false
	}
	return b.pc, true
}

// replace puts a new socket in place of failed (nil: none could be opened
// yet) after a pause, unless one is there already (move), or the bind was
// closed meanwhile (false: the reader ends). When no new socket can be opened
// yet (the network is still coming up), the reader comes back here, a longer
// pause later.
func (b *bind) replace(gen uint64, life context.Context, failed net.PacketConn, failures int) bool {
	pause := b.pause
	if pause <= 0 {
		pause = defaultPause
	}
	if pc, open := b.reader(gen); !open || pc != failed {
		return open
	}
	timer := time.NewTimer(pause << min(failures, 4))
	defer timer.Stop()
	select {
	case <-timer.C:
	case <-life.Done():
		return false
	}
	b.mu.Lock()
	if b.gen != gen || !b.open || b.pc != failed {
		open := b.gen == gen && b.open
		b.mu.Unlock()
		return open
	}
	if b.redial != nil {
		b.redial() // the last one, whose socket has failed
	}
	attempt, cancel := context.WithCancel(life)
	b.redial = cancel
	peer := b.peer
	b.mu.Unlock()
	if pc, err := b.dial(attempt, peer); err == nil {
		b.put(pc, func() bool { return b.gen == gen && b.pc == failed })
	}
	return true
}

func (b *bind) Close() error {
	b.mu.Lock()
	if !b.open {
		b.mu.Unlock()
		return nil
	}
	b.open = false
	b.end()
	pc := b.pc
	b.pc, b.redial = nil, nil
	b.mu.Unlock()
	if pc != nil {
		_ = pc.Close() // see bind: an error would end the tunnel
	}
	return nil
}

func (b *bind) SetMark(uint32) error { return nil }

func (b *bind) Send(bufs [][]byte, ep conn.Endpoint) error {
	b.mu.Lock()
	pc, open := b.pc, b.open
	b.mu.Unlock()
	switch {
	case !open:
		return net.ErrClosed
	case pc == nil:
		return errNoSocket
	}
	to := net.UDPAddrFromAddrPort(netip.AddrPort(ep.(endpoint)))
	for _, buf := range bufs {
		if _, err := pc.WriteTo(buf, to); err != nil {
			return err
		}
	}
	return nil
}

func (b *bind) ParseEndpoint(s string) (conn.Endpoint, error) {
	ap, err := netip.ParseAddrPort(s)
	if err != nil {
		return nil, err
	}
	return endpoint(ap), nil
}

func (b *bind) BatchSize() int { return 1 }

// endpoint is a peer's address.
type endpoint netip.AddrPort

func (e endpoint) ClearSrc()           {}
func (e endpoint) SrcToString() string { return "" }
func (e endpoint) DstToString() string { return netip.AddrPort(e).String() }
func (e endpoint) DstToBytes() []byte {
	b, _ := netip.AddrPort(e).MarshalBinary()
	return b
}
func (e endpoint) DstIP() netip.Addr { return netip.AddrPort(e).Addr() }
func (e endpoint) SrcIP() netip.Addr { return netip.Addr{} }

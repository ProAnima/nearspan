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
type bind struct {
	// via is the sing-box whose dialer opens the sockets, and its context.
	// It changes when the one that carried the tunnel stops (tunnel.leave).
	via  func() (context.Context, N.Dialer)
	peer netip.AddrPort
	// pause is how long a reader waits before it replaces a socket that
	// failed, doubling up to 16 times that while it keeps failing; zero
	// uses defaultPause.
	pause time.Duration

	mu   sync.Mutex
	open bool
	// pc is nil while the bind is open but no socket could be opened yet.
	pc net.PacketConn
	// gen counts the Opens: the reader of an earlier one has ended. done
	// closes with the current one.
	gen  uint64
	done chan struct{}
}

// defaultPause: see bind.pause.
const defaultPause = 250 * time.Millisecond

var _ conn.Bind = (*bind)(nil)

// errNoSocket: the bind is open, and waits for a network to open a socket on.
var errNoSocket = errors.New("amneziawg: no network to send on yet")

func (b *bind) listen() (net.PacketConn, error) {
	ctx, dialer := b.via()
	return dialer.ListenPacket(ctx, M.SocksaddrFromNetIP(b.peer))
}

// renew puts a new socket of the present via in the place of the present
// one, if any. When none can be opened yet that one stays: once it fails,
// its reader tries again. Caller holds mu.
func (b *bind) renew() {
	pc, err := b.listen()
	if err != nil {
		return
	}
	if b.pc != nil {
		_ = b.pc.Close()
	}
	b.pc = pc
}

// move takes the tunnel to a socket of the present via: the open one belongs
// to another sing-box.
func (b *bind) move() {
	b.mu.Lock()
	defer b.mu.Unlock()
	if b.open {
		b.renew()
	}
}

func (b *bind) Open(uint16) ([]conn.ReceiveFunc, uint16, error) {
	b.mu.Lock()
	defer b.mu.Unlock()
	if b.open {
		return nil, 0, conn.ErrBindAlreadyOpen
	}
	pc, err := b.listen()
	switch {
	case err == nil:
		b.pc = pc
	case b.gen == 0:
		// The tunnel's start tells why, and is made again (tunnel.try).
		return nil, 0, err
	}
	b.open = true
	b.gen++
	b.done = make(chan struct{})
	gen, done := b.gen, b.done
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
			if !b.replace(gen, done, pc, failures) {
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
func (b *bind) replace(gen uint64, done <-chan struct{}, failed net.PacketConn, failures int) bool {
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
	case <-done:
		return false
	}
	b.mu.Lock()
	defer b.mu.Unlock()
	if b.gen != gen || !b.open {
		return false
	}
	if b.pc == failed {
		b.renew()
	}
	return true
}

func (b *bind) Close() error {
	b.mu.Lock()
	defer b.mu.Unlock()
	if !b.open {
		return nil
	}
	b.open = false
	close(b.done)
	if b.pc != nil {
		_ = b.pc.Close() // see bind: an error would end the tunnel
		b.pc = nil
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

package awg

import (
	"context"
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
type bind struct {
	// via is the sing-box whose dialer opens the sockets, and its context.
	// It changes when the one that carried the tunnel stops (tunnel.leave).
	via  func() (context.Context, N.Dialer)
	peer netip.AddrPort
	// pause is how long a reader waits before it replaces a socket that
	// failed, doubling up to 16 times that while it keeps failing; zero
	// uses defaultPause.
	pause time.Duration

	mu sync.Mutex
	pc net.PacketConn
	// gen counts the Opens: the reader of an earlier one has ended. done
	// closes with the current one.
	gen  uint64
	done chan struct{}
}

// defaultPause: see bind.pause.
const defaultPause = 250 * time.Millisecond

var _ conn.Bind = (*bind)(nil)

func (b *bind) listen() (net.PacketConn, error) {
	ctx, dialer := b.via()
	return dialer.ListenPacket(ctx, M.SocksaddrFromNetIP(b.peer))
}

// move puts a socket of the present via in the place of the open one, which
// belongs to a sing-box that stops. When none can be opened yet the old one
// stays: once it fails, its reader replaces it. False: no socket is open.
func (b *bind) move() bool {
	b.mu.Lock()
	defer b.mu.Unlock()
	if b.pc == nil {
		return false
	}
	if pc, err := b.listen(); err == nil {
		_ = b.pc.Close()
		b.pc = pc
	}
	return true
}

func (b *bind) Open(uint16) ([]conn.ReceiveFunc, uint16, error) {
	b.mu.Lock()
	defer b.mu.Unlock()
	if b.pc != nil {
		return nil, 0, conn.ErrBindAlreadyOpen
	}
	pc, err := b.listen()
	if err != nil {
		return nil, 0, err
	}
	b.pc = pc
	b.gen++
	b.done = make(chan struct{})
	gen, done := b.gen, b.done
	receive := func(packets [][]byte, sizes []int, eps []conn.Endpoint) (int, error) {
		for failures := 0; ; failures++ {
			pc := b.reader(gen)
			if pc == nil {
				return 0, net.ErrClosed
			}
			n, from, err := pc.ReadFrom(packets[0])
			if err == nil {
				sizes[0] = n
				eps[0] = endpoint(M.SocksaddrFromNet(from).AddrPort())
				return 1, nil
			}
			if !b.replace(gen, done, pc, failures) {
				return 0, net.ErrClosed
			}
		}
	}
	return []conn.ReceiveFunc{receive}, 0, nil
}

// reader is the socket the reader of Open number gen reads; nil once that
// Open has been closed.
func (b *bind) reader(gen uint64) net.PacketConn {
	b.mu.Lock()
	defer b.mu.Unlock()
	if b.gen != gen {
		return nil
	}
	return b.pc
}

// replace puts a new socket in place of failed after a pause, unless one is
// there already (move), or the bind was closed meanwhile (false: the reader
// ends). When no new socket can be opened yet (the network is still coming
// up) the old one stays, and the next read that fails tries again, a longer
// pause later.
func (b *bind) replace(gen uint64, done <-chan struct{}, failed net.PacketConn, failures int) bool {
	pause := b.pause
	if pause <= 0 {
		pause = defaultPause
	}
	if pc := b.reader(gen); pc != nil && pc != failed {
		return true
	}
	ctx, _ := b.via()
	timer := time.NewTimer(pause << min(failures, 4))
	select {
	case <-timer.C:
	case <-done:
		timer.Stop()
		return false
	case <-ctx.Done():
		timer.Stop()
		if now, _ := b.via(); now.Err() != nil {
			return false
		}
		// Another sing-box carries the tunnel now.
	}
	b.mu.Lock()
	defer b.mu.Unlock()
	if b.gen != gen || b.pc == nil {
		return false
	}
	if b.pc != failed {
		return true
	}
	pc, err := b.listen()
	if err != nil {
		return true
	}
	_ = failed.Close()
	b.pc = pc
	return true
}

func (b *bind) Close() error {
	b.mu.Lock()
	defer b.mu.Unlock()
	if b.pc == nil {
		return nil
	}
	err := b.pc.Close()
	b.pc = nil
	close(b.done)
	return err
}

func (b *bind) SetMark(uint32) error { return nil }

func (b *bind) Send(bufs [][]byte, ep conn.Endpoint) error {
	b.mu.Lock()
	pc := b.pc
	b.mu.Unlock()
	if pc == nil {
		return net.ErrClosed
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

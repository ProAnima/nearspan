package awg

import (
	"context"
	"crypto/ecdh"
	"crypto/rand"
	"encoding/base64"
	"errors"
	"net"
	"net/netip"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/amnezia-vpn/amneziawg-go/conn"
	"github.com/sagernet/sing-box/adapter"
	"github.com/sagernet/sing-box/log"
	M "github.com/sagernet/sing/common/metadata"
	N "github.com/sagernet/sing/common/network"
)

// flakyDialer hands out sockets: none while refusing (no network yet),
// then the conns queued in next, then real loopback UDP sockets.
type flakyDialer struct {
	mu       sync.Mutex
	refusing atomic.Bool
	next     []net.PacketConn
	calls    atomic.Int32
}

func (d *flakyDialer) DialContext(context.Context, string, M.Socksaddr) (net.Conn, error) {
	return nil, errors.New("not used")
}

func (d *flakyDialer) ListenPacket(context.Context, M.Socksaddr) (net.PacketConn, error) {
	d.calls.Add(1)
	if d.refusing.Load() {
		return nil, errors.New("no available network interface")
	}
	d.mu.Lock()
	defer d.mu.Unlock()
	if len(d.next) > 0 {
		pc := d.next[0]
		d.next = d.next[1:]
		return pc, nil
	}
	return net.ListenPacket("udp", "127.0.0.1:0")
}

// brokenConn fails its first read the way a socket of a network that went
// away does (not temporary), and records that it was closed.
type brokenConn struct {
	net.PacketConn
	failed atomic.Bool
	closed atomic.Bool
}

type permanentError struct{}

func (permanentError) Error() string   { return "wsarecvfrom: the network name is no longer available" }
func (permanentError) Timeout() bool   { return false }
func (permanentError) Temporary() bool { return false }

func (c *brokenConn) ReadFrom(p []byte) (int, net.Addr, error) {
	if c.failed.CompareAndSwap(false, true) {
		return 0, nil, permanentError{}
	}
	return c.PacketConn.ReadFrom(p)
}

func (c *brokenConn) Close() error {
	c.closed.Store(true)
	return c.PacketConn.Close()
}

func viaDialer(d *flakyDialer) func() (context.Context, N.Dialer) {
	return func() (context.Context, N.Dialer) { return context.Background(), d }
}

// A read error that is not the bind's own Close never reaches amneziawg-go,
// whose receive goroutine would end on it for good: the socket is replaced
// and the next packet is read from the new one.
func TestBindReadsOnAfterASocketFails(t *testing.T) {
	first, err := net.ListenPacket("udp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	broken := &brokenConn{PacketConn: first}
	second, err := net.ListenPacket("udp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	d := &flakyDialer{next: []net.PacketConn{broken, second}}
	b := &bind{via: viaDialer(d), peer: netip.MustParseAddrPort("127.0.0.1:9"), pause: time.Millisecond}
	recv, _, err := b.Open(0)
	if err != nil {
		t.Fatal(err)
	}
	defer b.Close()

	sender, err := net.ListenPacket("udp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer sender.Close()
	go func() {
		// Until the reader is on the new socket.
		for range 200 {
			_, _ = sender.WriteTo([]byte("handshake"), second.LocalAddr())
			time.Sleep(10 * time.Millisecond)
		}
	}()
	packets, sizes, eps := [][]byte{make([]byte, 64)}, []int{0}, []conn.Endpoint{nil}
	n, err := recv[0](packets, sizes, eps)
	if err != nil || n != 1 || string(packets[0][:sizes[0]]) != "handshake" {
		t.Fatalf("read after a failed socket: n=%d err=%v %q", n, err, packets[0][:sizes[0]])
	}
	if !broken.closed.Load() {
		t.Fatal("the socket that failed was not closed")
	}
}

// Close ends a reader at once, also one that waits to replace a socket.
func TestBindCloseEndsTheReader(t *testing.T) {
	first, err := net.ListenPacket("udp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	d := &flakyDialer{next: []net.PacketConn{&brokenConn{PacketConn: first}}}
	b := &bind{via: viaDialer(d), peer: netip.MustParseAddrPort("127.0.0.1:9"), pause: time.Hour}
	recv, _, err := b.Open(0)
	if err != nil {
		t.Fatal(err)
	}
	ended := make(chan error, 1)
	go func() {
		_, err := recv[0]([][]byte{make([]byte, 64)}, []int{0}, []conn.Endpoint{nil})
		ended <- err
	}()
	time.Sleep(50 * time.Millisecond) // the reader is in its pause
	_ = b.Close()
	select {
	case err := <-ended:
		if !errors.Is(err, net.ErrClosed) {
			t.Fatalf("a closed bind's reader returned %v", err)
		}
	case <-time.After(5 * time.Second):
		t.Fatal("Close did not end the reader")
	}

	// Opened again (a rebind), the new reader reads the new socket.
	if _, _, err := b.Open(0); err != nil {
		t.Fatal(err)
	}
	_ = b.Close()
}

func testOptions(t *testing.T) Options {
	key := func() string {
		k, err := ecdh.X25519().GenerateKey(rand.Reader)
		if err != nil {
			t.Fatal(err)
		}
		return base64.StdEncoding.EncodeToString(k.Bytes())
	}
	return Options{
		Server: "127.0.0.1", ServerPort: 9,
		Address:    []netip.Prefix{netip.MustParsePrefix("10.66.0.2/32")},
		PrivateKey: key(), PeerPublicKey: key(),
	}
}

// fakeClock is the outbound's clock, moved by hand.
type fakeClock struct{ at atomic.Int64 }

func (c *fakeClock) now() time.Time      { return time.Unix(0, c.at.Load()) }
func (c *fakeClock) add(d time.Duration) { c.at.Add(int64(d)) }

func newFakeClock() *fakeClock {
	c := &fakeClock{}
	c.at.Store(time.Date(2026, 12, 18, 9, 0, 0, 0, time.UTC).UnixNano())
	return c
}

// failed is why the last start failed and how many failed in a row.
func (t *tunnel) failed() (error, int) {
	t.mu.Lock()
	defer t.mu.Unlock()
	return t.err, t.fails
}

// newTestOutbound is an outbound of a sing-box instance of its own.
func newTestOutbound(t *testing.T, opts Options, d *flakyDialer, c *fakeClock) *Outbound {
	t.Helper()
	ctx, cancel := context.WithCancel(context.Background())
	o := &Outbound{
		ctx: ctx, logger: log.NewNOPFactory().Logger(), options: opts, dialer: d,
		joined: make(chan struct{}), now: c.now,
	}
	t.Cleanup(func() { _ = o.Close(); cancel() })
	return o
}

// started runs the outbound's Start and waits for the first start of its
// tunnel to end.
func started(t *testing.T, o *Outbound) *tunnel {
	t.Helper()
	if err := o.Start(adapter.StartStatePostStart, adapter.NewScope(o.ctx, o.logger)); err != nil {
		t.Fatal(err)
	}
	select {
	case <-o.tunnel.ready:
	case <-time.After(5 * time.Second):
		t.Fatal("the first start did not end")
	}
	return o.tunnel
}

// A tunnel that could not start (no network yet after a boot or a wake) is
// started again once its wait is over, by the next connection that needs it,
// instead of staying down until the VPN restarts.
func TestFailedStartIsRetried(t *testing.T) {
	c := newFakeClock()
	d := &flakyDialer{}
	d.refusing.Store(true)
	o := newTestOutbound(t, testOptions(t), d, c)
	tun := started(t, o)
	if err, fails := tun.failed(); err == nil || fails != 1 {
		t.Fatalf("the first start was set up to fail: err=%v fails=%d", err, fails)
	}

	// Within the wait the failure is told at once; nothing is started.
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	asked := d.calls.Load()
	if _, err := o.net(ctx); err == nil {
		t.Fatal("the tunnel is not up yet")
	}
	if got := d.calls.Load(); got != asked {
		t.Fatalf("a start was made before its time: %d sockets asked for, %d before", got, asked)
	}

	// The wait is over: the next connection starts it again; that fails
	// too, and the wait grows.
	c.add(retryDelays[0])
	if _, err := o.net(ctx); err == nil {
		t.Fatal("the second start was set up to fail")
	}
	if _, fails := tun.failed(); fails != 2 {
		t.Fatalf("failed starts: %d, want 2", fails)
	}
	c.add(retryDelays[0])
	asked = d.calls.Load()
	if _, err := o.net(ctx); err == nil || d.calls.Load() != asked {
		t.Fatalf("the second wait is longer than the first: %v", err)
	}
	d.refusing.Store(false) // the network is up
	c.add(retryDelays[1])
	tnet, err := o.net(ctx)
	if err != nil || tnet == nil {
		t.Fatalf("the third start should bring the tunnel up: %v", err)
	}
	if err, fails := tun.failed(); err != nil || fails != 0 {
		t.Fatalf("after a start that worked: err=%v fails=%d", err, fails)
	}
}

// A change of network starts a tunnel that failed to start at once.
func TestNetworkChangeRetriesAFailedStart(t *testing.T) {
	c := newFakeClock()
	d := &flakyDialer{}
	d.refusing.Store(true)
	o := newTestOutbound(t, testOptions(t), d, c)
	tun := started(t, o)
	d.refusing.Store(false)
	o.InterfaceUpdated(context.Background())
	deadline := time.Now().Add(5 * time.Second)
	for time.Now().Before(deadline) {
		tun.mu.Lock()
		up := tun.tnet != nil
		tun.mu.Unlock()
		if up {
			return
		}
		time.Sleep(10 * time.Millisecond)
	}
	t.Fatal("the network change did not start the tunnel")
}

func TestTunnelResolvers(t *testing.T) {
	o := testOptions(t)
	if got := tunnelResolvers(o); len(got) != 2 {
		t.Fatalf("a full tunnel reaches both resolvers: %v", got)
	}
	o.AllowedIPs = []netip.Prefix{netip.MustParsePrefix("10.0.0.0/8"), netip.MustParsePrefix("8.8.8.0/24")}
	if got := tunnelResolvers(o); len(got) != 1 || got[0] != netip.MustParseAddr("8.8.8.8") {
		t.Fatalf("only the resolvers inside the allowed IPs: %v", got)
	}
	o.AllowedIPs = []netip.Prefix{netip.MustParsePrefix("10.0.0.0/8")}
	if got := tunnelResolvers(o); len(got) != 0 {
		t.Fatalf("a split tunnel that reaches none: %v", got)
	}
	o.AllowedIPs = nil
	o.Address = []netip.Prefix{netip.MustParsePrefix("fd00::2/128")}
	if got := tunnelResolvers(o); len(got) != 0 {
		t.Fatalf("an IPv6-only tunnel cannot ask IPv4 resolvers: %v", got)
	}
}

package awg

import (
	"context"
	"errors"
	"net"
	"testing"
	"time"

	"github.com/sagernet/sing-box/adapter"
	M "github.com/sagernet/sing/common/metadata"
)

func running(id tunnelID) bool {
	tunnels.Lock()
	defer tunnels.Unlock()
	return tunnels.byID[id] != nil
}

func (b *bind) socket() net.PacketConn {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.pc
}

// Outbounds with the same options have one tunnel. It outlives the one that
// opened it, on a socket of the next one, and ends with the last.
func TestTunnelIsSharedUntilTheLastOutboundCloses(t *testing.T) {
	opts, c := testOptions(t), newFakeClock()
	vpnNet, meshNet := &flakyDialer{}, &flakyDialer{}
	vpn, mesh := newTestOutbound(t, opts, vpnNet, c), newTestOutbound(t, opts, meshNet, c)
	tun := started(t, vpn)
	if started(t, mesh) != tun {
		t.Fatal("the same route in two engines must be one tunnel")
	}
	if n := meshNet.calls.Load(); n != 0 {
		t.Fatalf("the second engine opened %d sockets for a tunnel that runs", n)
	}
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	stack, err := vpn.net(ctx)
	if err != nil {
		t.Fatal(err)
	}
	b, dev, first := tun.bind, tun.dev, tun.bind.socket()

	_ = vpn.Close()
	if _, err := vpn.net(ctx); !errors.Is(err, net.ErrClosed) {
		t.Fatalf("a closed outbound still gives the tunnel: %v", err)
	}
	if got, err := mesh.net(ctx); err != nil || got != stack || tun.dev != dev {
		t.Fatalf("the tunnel must go on as it was for the other engine: %v", err)
	}
	if b.socket() == first || meshNet.calls.Load() != 1 {
		t.Fatal("the socket of the engine that stopped must be replaced by one of the other engine")
	}
	if _, err := first.WriteTo([]byte{0}, first.LocalAddr()); !errors.Is(err, net.ErrClosed) {
		t.Fatalf("the old socket was left open: %v", err)
	}

	_ = mesh.Close()
	if running(tun.id) {
		t.Fatal("the tunnel is still there after its last outbound closed")
	}
	select {
	case <-dev.Wait():
	case <-time.After(5 * time.Second):
		t.Fatal("the device was not closed")
	}
}

// The other engine cannot open a socket at the moment it takes the tunnel
// over: the open one stays, and is replaced once it fails.
func TestTunnelTakenOverWithoutANetwork(t *testing.T) {
	opts, c := testOptions(t), newFakeClock()
	vpnNet, meshNet := &flakyDialer{}, &flakyDialer{}
	vpn, mesh := newTestOutbound(t, opts, vpnNet, c), newTestOutbound(t, opts, meshNet, c)
	tun := started(t, vpn)
	started(t, mesh)
	first := tun.bind.socket()
	meshNet.refusing.Store(true)
	_ = vpn.Close()
	if tun.bind.socket() != first {
		t.Fatal("the open socket must stay while no other can be opened")
	}
	meshNet.refusing.Store(false)
	_ = first.Close() // what the end of its engine may do to it
	deadline := time.Now().Add(5 * time.Second)
	for tun.bind.socket() == first {
		if time.Now().After(deadline) {
			t.Fatal("the socket that failed was not replaced")
		}
		time.Sleep(10 * time.Millisecond)
	}
}

// An engine that cannot start the tunnel does not keep it down for the
// other one: the next start is made by that one.
func TestFailedStartGoesToTheOtherEngine(t *testing.T) {
	opts, c := testOptions(t), newFakeClock()
	vpnNet, meshNet := &flakyDialer{}, &flakyDialer{}
	meshNet.refusing.Store(true)
	mesh, vpn := newTestOutbound(t, opts, meshNet, c), newTestOutbound(t, opts, vpnNet, c)
	started(t, mesh)
	started(t, vpn)
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	var err error
	for range 3 {
		c.add(retryDelays[len(retryDelays)-1])
		if _, err = vpn.net(ctx); err == nil {
			break
		}
	}
	if err != nil || vpnNet.calls.Load() == 0 {
		t.Fatalf("the VPN's own network works, the tunnel must come up through it: %v", err)
	}
}

// The network is gone when the tunnel is told that it changed (a computer
// that wakes up before its Wi-Fi does), and nothing tells it when it is back.
func TestRebindWithoutANetworkComesBackByItself(t *testing.T) {
	d := &flakyDialer{}
	o := newTestOutbound(t, testOptions(t), d, newFakeClock())
	tun := started(t, o)
	first := tun.bind.socket()
	d.refusing.Store(true)
	_ = first.Close() // sing-box closes the sockets before it tells
	o.InterfaceUpdated(context.Background())
	if tun.bind.socket() != nil {
		t.Fatal("no socket can be open without a network")
	}
	if err := tun.bind.Send([][]byte{{0}}, endpoint(tun.bind.server())); !errors.Is(err, errNoSocket) {
		t.Fatalf("a packet without a socket to send it from: %v", err)
	}
	d.refusing.Store(false)
	deadline := time.Now().Add(5 * time.Second)
	for tun.bind.socket() == nil {
		if time.Now().After(deadline) {
			t.Fatal("the tunnel has no socket though the network is back")
		}
		time.Sleep(10 * time.Millisecond)
	}
}

// The speed test (VPN off) has a sing-box whose sockets are not bound to the
// physical network. The VPN turned on during it takes the tunnel's socket
// over at once: left as it was, the tunnel would run into the VPN's own
// interface.
func TestTunnelRunsOnTheSocketOfABoundEngine(t *testing.T) {
	opts, c := testOptions(t), newFakeClock()
	probeNet, vpnNet := &flakyDialer{}, &flakyDialer{}
	probe, vpn := newTestOutbound(t, opts, probeNet, c), newTestOutbound(t, opts, vpnNet, c)
	vpn.bound = true
	tun := started(t, probe)
	started(t, vpn)
	deadline := time.Now().Add(5 * time.Second)
	for vpnNet.calls.Load() == 0 {
		if time.Now().After(deadline) {
			t.Fatal("the tunnel stayed on the socket of the speed test")
		}
		time.Sleep(10 * time.Millisecond)
	}
	if tun.host.Load() != vpn {
		t.Fatal("the VPN must be the host")
	}
	// The speed test ends, or another begins: nothing changes for the VPN.
	_ = probe.Close()
	started(t, newTestOutbound(t, opts, probeNet, c))
	if tun.host.Load() != vpn || vpnNet.calls.Load() != 1 || probeNet.calls.Load() != 1 {
		t.Fatalf("the VPN lost the tunnel: %d sockets of its own, %d of the speed test",
			vpnNet.calls.Load(), probeNet.calls.Load())
	}
}

// An engine that hangs while it closes, in a component whose turn is before
// the outbound's, does not keep the tunnel: the other engine carries it on.
func TestEngineStuckInItsCloseGivesTheTunnelUp(t *testing.T) {
	opts, c := testOptions(t), newFakeClock()
	stuckNet, otherNet := &flakyDialer{}, &flakyDialer{}
	stuck, other := newTestOutbound(t, opts, stuckNet, c), newTestOutbound(t, opts, otherNet, c)
	scope := adapter.NewScope(stuck.ctx, stuck.logger)
	if err := stuck.Start(adapter.StartStatePostStart, scope); err != nil {
		t.Fatal(err)
	}
	<-stuck.tunnel.ready
	tun := started(t, other)
	if tun.host.Load() != stuck {
		t.Fatal("the first engine carries the tunnel")
	}
	release, closed := make(chan struct{}), make(chan struct{})
	scope.Add(func() error { <-release; return nil }) // closed before the outbound
	go func() { _ = scope.Close(); close(closed) }()
	defer func() { close(release); <-closed }()
	deadline := time.Now().Add(5 * time.Second)
	for otherNet.calls.Load() == 0 {
		if time.Now().After(deadline) {
			t.Fatal("the tunnel stayed with the engine that hangs")
		}
		time.Sleep(10 * time.Millisecond)
	}
	if tun.host.Load() != other {
		t.Fatal("the other engine must be the host")
	}
}

// Another server, or another key, is another tunnel, whatever else is equal.
func TestTunnelsOfOtherRoutesAreApart(t *testing.T) {
	opts, c := testOptions(t), newFakeClock()
	relayed := opts
	relayed.ServerPort++
	a := started(t, newTestOutbound(t, opts, &flakyDialer{}, c))
	b := started(t, newTestOutbound(t, relayed, &flakyDialer{}, c))
	d := started(t, newTestOutbound(t, testOptions(t), &flakyDialer{}, c))
	if a == b || a == d || b == d {
		t.Fatal("different routes share a tunnel")
	}
}

// Closing an outbound ends its connections though the tunnel goes on, and
// leaves those of the other outbound alone.
func TestCloseEndsOnlyItsOwnConnections(t *testing.T) {
	opts, c := testOptions(t), newFakeClock()
	vpn, mesh := newTestOutbound(t, opts, &flakyDialer{}, c), newTestOutbound(t, opts, &flakyDialer{}, c)
	started(t, vpn)
	started(t, mesh)
	open := func(o *Outbound) chan error {
		pc, err := o.ListenPacket(context.Background(), socksaddr("192.0.2.1:53"))
		if err != nil {
			t.Fatal(err)
		}
		ended := make(chan error, 1)
		go func() {
			_, _, err := pc.ReadFrom(make([]byte, 64))
			ended <- err
		}()
		return ended
	}
	ofVPN, ofMesh := open(vpn), open(mesh)
	_ = vpn.Close()
	select {
	case <-ofVPN:
	case <-time.After(5 * time.Second):
		t.Fatal("the connection outlived its outbound")
	}
	select {
	case err := <-ofMesh:
		t.Fatalf("the other engine's connection ended too: %v", err)
	case <-time.After(100 * time.Millisecond):
	}
}

// An outbound of a config that was only checked (built and closed, never
// started) has no tunnel and does not keep a caller waiting.
func TestCloseWithoutAStart(t *testing.T) {
	o := newTestOutbound(t, testOptions(t), &flakyDialer{}, newFakeClock())
	_ = o.Close()
	if _, err := o.net(context.Background()); !errors.Is(err, net.ErrClosed) {
		t.Fatalf("net of an outbound that never started: %v", err)
	}
	if err := o.Close(); err != nil {
		t.Fatal(err)
	}
}

func socksaddr(s string) M.Socksaddr { return M.ParseSocksaddr(s) }

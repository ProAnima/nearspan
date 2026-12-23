package awg

import (
	"context"
	"errors"
	"net"
	"net/netip"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/sagernet/sing-box/adapter"
	M "github.com/sagernet/sing/common/metadata"
)

// names answers the lookups of a server's name.
type names struct {
	adapter.DNSRouter
	mu    sync.Mutex
	addrs []netip.Addr
	calls atomic.Int32
	// hang keeps a lookup waiting for as long as its caller does.
	hang atomic.Bool
}

func (n *names) set(addrs ...string) {
	n.mu.Lock()
	defer n.mu.Unlock()
	n.addrs = nil
	for _, a := range addrs {
		n.addrs = append(n.addrs, netip.MustParseAddr(a))
	}
}

func (n *names) Lookup(ctx context.Context, _ string, _ adapter.DNSQueryOptions) ([]netip.Addr, error) {
	n.calls.Add(1)
	if n.hang.Load() {
		<-ctx.Done()
		return nil, ctx.Err()
	}
	n.mu.Lock()
	defer n.mu.Unlock()
	if len(n.addrs) == 0 {
		return nil, errors.New("no such name")
	}
	return n.addrs, nil
}

// endpointOf is where the running device sends to.
func endpointOf(t *testing.T, tun *tunnel) string {
	t.Helper()
	state, err := tun.dev.IpcGet()
	if err != nil {
		t.Fatal(err)
	}
	for line := range strings.Lines(state) {
		if v, ok := strings.CutPrefix(line, "endpoint="); ok {
			return strings.TrimSpace(v)
		}
	}
	return ""
}

func eventually(t *testing.T, what string, is func() bool) {
	t.Helper()
	for deadline := time.Now().Add(5 * time.Second); !is(); time.Sleep(10 * time.Millisecond) {
		if time.Now().After(deadline) {
			t.Fatal(what)
		}
	}
}

func byName(t *testing.T, opts Options, dns *names, d *flakyDialer, c *fakeClock) *Outbound {
	t.Helper()
	o := newTestOutbound(t, opts, d, c)
	o.dnsRouter = dns
	return o
}

// The server moved to another address while the private network kept the
// tunnel up. The VPN turned off and on finds it there, as it did when it had
// a tunnel of its own; so does a change of network.
func TestServerThatMovedIsFoundAgain(t *testing.T) {
	opts, c, dns := testOptions(t), newFakeClock(), &names{}
	opts.Server = "awg.example.com"
	dns.set("127.0.0.1")
	mesh := byName(t, opts, dns, &flakyDialer{}, c)
	tun := started(t, mesh)
	first := tun.bind.socket()

	dns.set("127.0.0.2", "127.0.0.1")
	asked := dns.calls.Load()
	vpn := byName(t, opts, dns, &flakyDialer{}, c)
	started(t, vpn)
	eventually(t, "the name was not looked up again", func() bool { return dns.calls.Load() > asked })
	time.Sleep(50 * time.Millisecond)
	if got := endpointOf(t, tun); got != "127.0.0.1:9" || tun.bind.socket() != first {
		t.Fatalf("the server has another address besides, the tunnel must stay at its own: %s", got)
	}
	_ = vpn.Close()

	dns.set("127.0.0.2")
	started(t, byName(t, opts, dns, &flakyDialer{}, c))
	eventually(t, "the VPN turned on again did not find the server", func() bool {
		return endpointOf(t, tun) == "127.0.0.2:9" && tun.bind.server().Addr().String() == "127.0.0.2"
	})
	dns.set("127.0.0.3")
	mesh.InterfaceUpdated(context.Background())
	eventually(t, "the change of network did not find the server", func() bool { return endpointOf(t, tun) == "127.0.0.3:9" })
}

// A server that stops answering is looked for by the tunnel itself, at the
// addresses of its name in turn and from a new socket each time. Nobody has
// to turn anything off and on.
func TestSilentServerIsLookedForInTurn(t *testing.T) {
	opts, c, dns := testOptions(t), newFakeClock(), &names{}
	opts.Server = "awg.example.com"
	dns.set("127.0.0.1", "127.0.0.2")
	o := byName(t, opts, dns, &flakyDialer{}, c)
	tun := started(t, o)
	use := func() {
		t.Helper()
		if _, err := o.net(context.Background()); err != nil {
			t.Fatal(err)
		}
		eventually(t, "the look at the last handshake did not end", func() bool {
			tun.mu.Lock()
			defer tun.mu.Unlock()
			return !tun.watch.busy
		})
	}
	first := tun.bind.socket()
	use() // in use from now on, and no handshake
	c.add(answersWithin / 2)
	use()
	if got := endpointOf(t, tun); got != "127.0.0.1:9" || tun.bind.socket() != first {
		t.Fatalf("too early to give the server up: %s", got)
	}
	for _, want := range []string{"127.0.0.2:9", "127.0.0.1:9", "127.0.0.2:9"} {
		before := tun.bind.socket()
		c.add(answersWithin)
		use()
		if got := endpointOf(t, tun); got != want || tun.bind.socket() == before {
			t.Fatalf("the tunnel looks for its server at %s, want %s from a new socket", got, want)
		}
	}
}

// What counts as silence: use without a handshake, not an old handshake.
func TestSilentOnlyWhileInUseWithoutAHandshake(t *testing.T) {
	now := time.Date(2026, 12, 23, 9, 0, 0, 0, time.UTC)
	at := func(s int) time.Time { return now.Add(time.Duration(s) * time.Second) }
	for name, looks := range map[string][]struct {
		now, last int
		silent    bool
	}{
		"in use all along":              {{0, -60, false}, {60, 30, false}, {120, 90, false}},
		"used again after a long pause": {{0, -7200, false}, {31, 1, false}, {3600, 1, false}, {3631, 3601, false}},
		"the server is gone":            {{0, -170, false}, {30, -170, false}, {61, -170, true}, {75, -170, false}, {92, -170, true}, {125, 95, false}},
	} {
		tun := &tunnel{}
		for i, l := range looks {
			if got := tun.silent(at(l.now), at(l.last)); got != l.silent {
				t.Errorf("%s: look %d says silent = %v", name, i+1, got)
			}
		}
	}
}

// The private network could not start the tunnel for a while and waits half a
// minute between its tries. The VPN turned on now has a way of its own: it
// does not sit out that wait.
func TestEngineThatJoinsADeadTunnelStartsItAtOnce(t *testing.T) {
	opts, c := testOptions(t), newFakeClock()
	meshNet, vpnNet := &flakyDialer{}, &flakyDialer{}
	meshNet.refusing.Store(true)
	mesh, vpn := newTestOutbound(t, opts, meshNet, c), newTestOutbound(t, opts, vpnNet, c)
	tun := started(t, mesh)
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	for range retryDelays {
		c.add(retryDelays[len(retryDelays)-1])
		_, _ = mesh.net(ctx)
	}
	if _, fails := tun.failed(); fails <= len(retryDelays) {
		t.Fatalf("only %d starts failed", fails)
	}
	started(t, vpn) // the clock of the retries stands still from here
	if _, err := vpn.net(ctx); err != nil {
		t.Fatalf("the VPN waits for the private network's next try: %v", err)
	}
}

// A start that waits for the server's name on a network that is gone ends
// when the network changes, and the next one is made at once.
func TestNetworkChangeDuringAStart(t *testing.T) {
	opts, c, dns := testOptions(t), newFakeClock(), &names{}
	opts.Server = "awg.example.com"
	dns.set("127.0.0.1")
	dns.hang.Store(true)
	o := byName(t, opts, dns, &flakyDialer{}, c)
	if err := o.Start(adapter.StartStatePostStart, adapter.NewScope(o.ctx, o.logger)); err != nil {
		t.Fatal(err)
	}
	eventually(t, "the start does not look the name up", func() bool { return dns.calls.Load() == 1 })
	dns.hang.Store(false)
	o.InterfaceUpdated(context.Background())
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	if _, err := o.net(ctx); err != nil {
		t.Fatalf("the new network has the server's name: %v", err)
	}
}

// The engine whose DNS the start waits for stops: the other one makes the
// next start, and those who wait for the tunnel get that one's outcome.
func TestEngineThatLeavesDuringItsStart(t *testing.T) {
	opts, c, dead, alive := testOptions(t), newFakeClock(), &names{}, &names{}
	opts.Server = "awg.example.com"
	dead.hang.Store(true)
	alive.set("127.0.0.1")
	leaving, staying := byName(t, opts, dead, &flakyDialer{}, c), byName(t, opts, alive, &flakyDialer{}, c)
	for _, o := range []*Outbound{leaving, staying} {
		if err := o.Start(adapter.StartStatePostStart, adapter.NewScope(o.ctx, o.logger)); err != nil {
			t.Fatal(err)
		}
	}
	eventually(t, "the start does not look the name up", func() bool { return dead.calls.Load() == 1 })
	_ = leaving.Close()
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	if _, err := staying.net(ctx); err != nil {
		t.Fatalf("the engine that stays got the outcome of the other's start: %v", err)
	}
}

// slowDialer opens real sockets until it is slow; then it waits, the way a
// route that goes through a proxy which does not answer does.
type slowDialer struct {
	flakyDialer
	slow    atomic.Bool
	waiting atomic.Int32
	// over ends every wait, so that a test that fails ends too.
	over chan struct{}
}

// slowly gives o a slowDialer.
func slowly(t *testing.T, o *Outbound) *slowDialer {
	d := &slowDialer{over: make(chan struct{})}
	t.Cleanup(func() { close(d.over) })
	o.dialer = d
	return d
}

func (d *slowDialer) ListenPacket(ctx context.Context, to M.Socksaddr) (net.PacketConn, error) {
	if d.slow.Load() {
		d.waiting.Add(1)
		defer d.waiting.Add(-1)
		select {
		case <-ctx.Done():
			return nil, ctx.Err()
		case <-d.over:
			return nil, net.ErrClosed
		}
	}
	return d.flakyDialer.ListenPacket(ctx, to)
}

// An engine that stops waits for no socket that is being opened: neither
// the reader's, nor a rebind's, nor the one of the engine that takes over.
func TestCloseDoesNotWaitForASocket(t *testing.T) {
	quick := func(what string, o *Outbound) {
		t.Helper()
		closed := make(chan struct{})
		go func() { _ = o.Close(); close(closed) }()
		select {
		case <-closed:
		case <-time.After(3 * time.Second):
			t.Fatalf("%s: the engine's stop waits for it", what)
		}
	}
	for what, blocks := range map[string]func(o *Outbound, tun *tunnel){
		"the reader's socket": func(_ *Outbound, tun *tunnel) { _ = tun.bind.socket().Close() },
		"a rebind's socket":   func(o *Outbound, _ *tunnel) { go o.InterfaceUpdated(context.Background()) },
	} {
		o := newTestOutbound(t, testOptions(t), nil, newFakeClock())
		d := slowly(t, o)
		tun := started(t, o)
		d.slow.Store(true)
		blocks(o, tun)
		eventually(t, what+" is not being opened", func() bool { return d.waiting.Load() > 0 })
		quick(what, o)
		eventually(t, what+" is still being opened", func() bool { return d.waiting.Load() == 0 })
	}

	opts, c := testOptions(t), newFakeClock()
	first, second := newTestOutbound(t, opts, &flakyDialer{}, c), newTestOutbound(t, opts, nil, c)
	d := slowly(t, second)
	started(t, first)
	started(t, second)
	d.slow.Store(true)
	quick("the other engine's socket", first)
	quick("the last engine", second)
	eventually(t, "a socket is still being opened", func() bool { return d.waiting.Load() == 0 })
}

// A socket that the reader is opening gives way to the one of the engine
// that takes the tunnel over.
func TestReaderTakesTheSocketOfTheNextEngine(t *testing.T) {
	opts, c := testOptions(t), newFakeClock()
	first, second := newTestOutbound(t, opts, nil, c), newTestOutbound(t, opts, &flakyDialer{}, c)
	d := slowly(t, first)
	tun := started(t, first)
	started(t, second)
	d.slow.Store(true)
	_ = tun.bind.socket().Close()
	eventually(t, "the reader opens no socket", func() bool { return d.waiting.Load() > 0 })
	_ = first.Close()
	eventually(t, "the reader still waits for its own", func() bool { return d.waiting.Load() == 0 })
	if pc := tun.bind.socket(); pc == nil {
		t.Fatal("no socket")
	} else if _, err := pc.WriteTo([]byte{0}, pc.LocalAddr()); err != nil {
		t.Fatalf("the tunnel's socket is not open: %v", err)
	}
}

package fallbackdns

import (
	"context"
	"errors"
	"fmt"
	"net"
	"net/netip"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	mDNS "github.com/miekg/dns"
)

// dnsServer answers every A question with addr, or SERVFAIL when addr is
// empty; asked counts the questions.
func dnsServer(t *testing.T, addr string) (*net.Resolver, *atomic.Int32) {
	t.Helper()
	pc, err := net.ListenPacket("udp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	asked := new(atomic.Int32)
	server := &mDNS.Server{PacketConn: pc, Handler: mDNS.HandlerFunc(func(w mDNS.ResponseWriter, q *mDNS.Msg) {
		asked.Add(1)
		m := new(mDNS.Msg)
		m.SetReply(q)
		switch {
		case addr == "":
			m.Rcode = mDNS.RcodeServerFailure
		case q.Question[0].Qtype == mDNS.TypeA:
			rr, err := mDNS.NewRR(fmt.Sprintf("%s 60 IN A %s", q.Question[0].Name, addr))
			if err != nil {
				t.Error(err)
			}
			m.Answer = append(m.Answer, rr)
		}
		_ = w.WriteMsg(m)
	})}
	go func() { _ = server.ActivateAndServe() }()
	t.Cleanup(func() { _ = server.Shutdown() })
	resolver := &net.Resolver{PreferGo: true, Dial: func(ctx context.Context, network, _ string) (net.Conn, error) {
		var d net.Dialer
		return d.DialContext(ctx, "udp", pc.LocalAddr().String())
	}}
	return resolver, asked
}

func listener(t *testing.T) (net.Listener, string) {
	t.Helper()
	l, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { l.Close() })
	go func() {
		for {
			c, err := l.Accept()
			if err != nil {
				return
			}
			c.Close()
		}
	}()
	_, port, _ := net.SplitHostPort(l.Addr().String())
	return l, port
}

func ctx(t *testing.T) context.Context {
	c, cancel := context.WithTimeout(context.Background(), 20*time.Second)
	t.Cleanup(cancel)
	return c
}

func TestFallsBackWhenTheSystemServerFails(t *testing.T) {
	t.Parallel()
	system, _ := dnsServer(t, "")
	fallback, asked := dnsServer(t, "127.0.0.1")
	_, port := listener(t)
	d := &Dialer{System: system, Fallback: fallback}
	conn, err := d.DialContext(ctx(t), "tcp", "hub.example.com:"+port)
	if err != nil {
		t.Fatalf("dial: %v", err)
	}
	conn.Close()
	if asked.Load() == 0 {
		t.Fatal("the public servers were not asked")
	}
}

func TestSystemAnswerIsUsedAlone(t *testing.T) {
	t.Parallel()
	system, _ := dnsServer(t, "127.0.0.1")
	fallback, asked := dnsServer(t, "192.0.2.1")
	_, port := listener(t)
	d := &Dialer{System: system, Fallback: fallback}
	conn, err := d.DialContext(ctx(t), "tcp", "hub.example.com:"+port)
	if err != nil {
		t.Fatalf("dial: %v", err)
	}
	conn.Close()
	if n := asked.Load(); n != 0 {
		t.Fatalf("the public servers were asked %d times", n)
	}
}

func TestBothFailingIsUnreachable(t *testing.T) {
	t.Parallel()
	system, _ := dnsServer(t, "")
	fallback, _ := dnsServer(t, "")
	d := &Dialer{System: system, Fallback: fallback}
	_, err := d.DialContext(ctx(t), "tcp", "hub.example.com:443")
	if err == nil {
		t.Fatal("dial succeeded")
	}
	if !strings.Contains(err.Error(), "public DNS") {
		t.Errorf("the error does not say the public servers failed too: %v", err)
	}
	var dnsErr *net.DNSError
	if !errors.As(err, &dnsErr) {
		t.Errorf("the error is not a DNS error: %v", err)
	}
	if !Unreachable(err) {
		t.Errorf("Unreachable(%v) = false", err)
	}
}

func TestAddressesAreDialledDirectly(t *testing.T) {
	t.Parallel()
	system, asked := dnsServer(t, "")
	l, _ := listener(t)
	d := &Dialer{System: system, Fallback: system}
	conn, err := d.DialContext(ctx(t), "tcp", l.Addr().String())
	if err != nil {
		t.Fatalf("dial: %v", err)
	}
	conn.Close()
	if n := asked.Load(); n != 0 {
		t.Fatalf("an address was looked up (%d questions)", n)
	}
}

func TestUnreachable(t *testing.T) {
	t.Parallel()
	for _, tc := range []struct {
		err  error
		want bool
	}{
		{nil, false},
		{errors.New("update: hub answered 500 Internal Server Error"), false},
		{fmt.Errorf("update: hub: %w", &net.DNSError{Err: "server misbehaving", Name: "hub.example.com"}), true},
		{fmt.Errorf("update: hub: %w", &net.OpError{Op: "dial", Net: "tcp", Err: errors.New("connection refused")}), true},
		{fmt.Errorf("update: hub: %w", context.DeadlineExceeded), true},
	} {
		if got := Unreachable(tc.err); got != tc.want {
			t.Errorf("Unreachable(%v) = %v, want %v", tc.err, got, tc.want)
		}
	}
}

func TestIPv4First(t *testing.T) {
	t.Parallel()
	got := order([]netip.Addr{netip.MustParseAddr("2001:db8::1"), netip.MustParseAddr("192.0.2.1")})
	if len(got) != 2 || !got[0].Is4() {
		t.Fatalf("order = %v, want IPv4 first", got)
	}
}

// quietServer takes every question and never answers, like the router's
// DNS behind another VPN's strict routing; asked counts the questions.
func quietServer(t *testing.T) (*net.Resolver, *atomic.Int32) {
	t.Helper()
	pc, err := net.ListenPacket("udp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { pc.Close() })
	asked := new(atomic.Int32)
	go func() {
		buf := make([]byte, 1500)
		for {
			if _, _, err := pc.ReadFrom(buf); err != nil {
				return
			}
			asked.Add(1)
		}
	}()
	resolver := &net.Resolver{PreferGo: true, Dial: func(ctx context.Context, network, _ string) (net.Conn, error) {
		var d net.Dialer
		return d.DialContext(ctx, "udp", pc.LocalAddr().String())
	}}
	return resolver, asked
}

func lookupOne(t *testing.T, d *Dialer) (string, time.Duration) {
	t.Helper()
	start := time.Now()
	addrs, err := d.Lookup(ctx(t), "ip", "relay.example.com")
	took := time.Since(start)
	if err != nil {
		t.Fatalf("lookup after %v: %v", took, err)
	}
	return addrs[0].String(), took
}

// Another VPN with strict routing (Throne): the adapter's server, asked by
// Go's resolver, never answers, while Windows' own client does, through
// that VPN. The answer comes from Windows' client, as before 0.6.0, without
// waiting for the quiet server and without the public servers.
func TestTheSystemClientAnswersWhenTheAdaptersServerKeepsQuiet(t *testing.T) {
	t.Parallel()
	adapter, _ := quietServer(t)
	client, _ := dnsServer(t, "192.0.2.10")
	public, asked := dnsServer(t, "198.51.100.10")
	d := &Dialer{systems: []*net.Resolver{client, adapter}, Fallback: public, HedgeAfter: 5 * time.Second}
	got, took := lookupOne(t, d)
	if got != "192.0.2.10" || took > 3*time.Second {
		t.Fatalf("got %s after %v, want Windows' client's answer at once", got, took)
	}
	if n := asked.Load(); n != 0 {
		t.Fatalf("the public servers were asked %d times", n)
	}
}

// The kill switch on: Windows' client is blocked (it fails), Go's resolver
// still reaches the adapter's server.
func TestTheCoresOwnResolverAnswersWhenTheSystemClientFails(t *testing.T) {
	t.Parallel()
	client, _ := dnsServer(t, "")
	adapter, _ := dnsServer(t, "192.0.2.11")
	public, asked := dnsServer(t, "198.51.100.11")
	d := &Dialer{systems: []*net.Resolver{client, adapter}, Fallback: public, HedgeAfter: 5 * time.Second}
	if got, _ := lookupOne(t, d); got != "192.0.2.11" {
		t.Fatalf("got %s, want the adapter's server's answer", got)
	}
	if n := asked.Load(); n != 0 {
		t.Fatalf("the public servers were asked %d times", n)
	}
}

// Nothing of the system answers: the public servers are asked after the
// head start, not after Go's resolver gives up (ten seconds), and right
// away while the system counts as quiet.
func TestQuietSystemServersAreNotWaitedFor(t *testing.T) {
	t.Parallel()
	system, _ := quietServer(t)
	public, _ := dnsServer(t, "198.51.100.12")
	d := &Dialer{System: system, Fallback: public, HedgeAfter: 300 * time.Millisecond}
	got, took := lookupOne(t, d)
	if got != "198.51.100.12" || took < 300*time.Millisecond || took > 3*time.Second {
		t.Fatalf("got %s after %v, want the public answer after the head start", got, took)
	}
	if d.quiet.Load() <= time.Now().UnixNano() {
		t.Fatal("the system's servers do not count as quiet")
	}
	d.HedgeAfter = 10 * time.Second
	if got, took := lookupOne(t, d); got != "198.51.100.12" || took > 3*time.Second {
		t.Fatalf("while quiet: got %s after %v, want the public answer at once", got, took)
	}
}

// The system's servers answer again: they are used, and no longer count as
// quiet.
func TestSystemServersThatAnswerAgainAreUsed(t *testing.T) {
	t.Parallel()
	system, _ := dnsServer(t, "192.0.2.13")
	public, _ := quietServer(t)
	d := &Dialer{System: system, Fallback: public}
	d.quiet.Store(time.Now().Add(time.Minute).UnixNano())
	if got, _ := lookupOne(t, d); got != "192.0.2.13" {
		t.Fatalf("got %s, want the system's answer", got)
	}
	if d.quiet.Load() != 0 {
		t.Fatal("the system's servers still count as quiet")
	}
}

// A lookup gives up with its context, also while every server is quiet.
func TestALookupEndsWithItsContext(t *testing.T) {
	t.Parallel()
	system, _ := quietServer(t)
	public, _ := quietServer(t)
	d := &Dialer{System: system, Fallback: public, HedgeAfter: 50 * time.Millisecond}
	c, cancel := context.WithTimeout(context.Background(), 500*time.Millisecond)
	defer cancel()
	start := time.Now()
	if _, err := d.Lookup(c, "ip", "relay.example.com"); err == nil {
		t.Fatal("lookup succeeded")
	}
	if took := time.Since(start); took > 3*time.Second {
		t.Fatalf("gave up after %v", took)
	}
}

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

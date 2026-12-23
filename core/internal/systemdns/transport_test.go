package systemdns

import (
	"context"
	"errors"
	"fmt"
	"net"
	"net/netip"
	"sync/atomic"
	"testing"
	"time"

	"github.com/sagernet/sing-box/adapter"
	"github.com/sagernet/sing-box/dns"
	"github.com/sagernet/sing/service"

	mDNS "github.com/miekg/dns"
)

const name = "hs.example.com."

// upstream is the config's own DNS server: it knows name by one address of
// each family, or is out of reach.
type upstream struct {
	adapter.DNSTransport
	away  bool
	asked atomic.Int32
}

func (u *upstream) Exchange(ctx context.Context, q *mDNS.Msg) (*mDNS.Msg, error) {
	u.asked.Add(1)
	if u.away {
		<-ctx.Done()
		return nil, ctx.Err()
	}
	if q.Question[0].Qtype == mDNS.TypeTXT {
		return dns.FixedResponseTXT(q.Id, q.Question[0], []string{"text"}, 1), nil
	}
	return dns.FixedResponse(q.Id, q.Question[0],
		[]netip.Addr{netip.MustParseAddr("203.0.113.1"), netip.MustParseAddr("2001:db8::1")}, 1), nil
}

type manager struct {
	adapter.DNSTransportManager
	up adapter.DNSTransport
}

func (m manager) Transport(tag string) (adapter.DNSTransport, bool) { return m.up, tag == "up" }

// system is a machine's DNS server: it knows name by addr, answers with an
// error when addr is empty, or keeps quiet.
func system(t *testing.T, addr string, quiet bool) *net.Resolver {
	t.Helper()
	pc, err := net.ListenPacket("udp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	server := &mDNS.Server{PacketConn: pc, Handler: mDNS.HandlerFunc(func(w mDNS.ResponseWriter, q *mDNS.Msg) {
		if quiet {
			return
		}
		m := new(mDNS.Msg)
		m.SetReply(q)
		switch {
		case addr == "":
			m.Rcode = mDNS.RcodeNameError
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
	return &net.Resolver{PreferGo: true, Dial: func(ctx context.Context, _, _ string) (net.Conn, error) {
		var d net.Dialer
		return d.DialContext(ctx, "udp", pc.LocalAddr().String())
	}}
}

// silentAAAA answers about IPv4 and says nothing when asked about IPv6.
func silentAAAA(t *testing.T, addr string) *net.Resolver {
	t.Helper()
	pc, err := net.ListenPacket("udp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	server := &mDNS.Server{PacketConn: pc, Handler: mDNS.HandlerFunc(func(w mDNS.ResponseWriter, q *mDNS.Msg) {
		if q.Question[0].Qtype != mDNS.TypeA {
			return
		}
		_ = w.WriteMsg(dns.FixedResponse(q.Id, q.Question[0], []netip.Addr{netip.MustParseAddr(addr)}, 60))
	})}
	go func() { _ = server.ActivateAndServe() }()
	t.Cleanup(func() { _ = server.Shutdown() })
	return &net.Resolver{PreferGo: true, Dial: func(ctx context.Context, _, _ string) (net.Conn, error) {
		var d net.Dialer
		return d.DialContext(ctx, "udp", pc.LocalAddr().String())
	}}
}

// A resolver that keeps quiet about IPv6 leaves the name found, though the
// other server is out of reach.
func TestAResolverThatDropsIPv6Questions(t *testing.T) {
	tr := transport(t, silentAAAA(t, "10.1.2.3"), &upstream{away: true})
	for kind, want := range map[uint16]struct {
		addrs string
		took  time.Duration
	}{mDNS.TypeA: {"[10.1.2.3]", time.Second}, mDNS.TypeAAAA: {"[]", silentFamily + 900*time.Millisecond}} {
		started := time.Now()
		got, err := ask(t, tr, kind)
		if took := time.Since(started); err != nil || fmt.Sprint(got) != want.addrs || took > want.took {
			t.Errorf("%s: %v %v after %s, want %s", mDNS.TypeToString[kind], got, err, took, want.addrs)
		}
	}
}

func transport(t *testing.T, own *net.Resolver, up *upstream) *Transport {
	t.Helper()
	ctx := service.ContextWith[adapter.DNSTransportManager](context.Background(), manager{up: up})
	made, err := New(ctx, nil, "dns-system", Options{Upstream: "up"})
	if err != nil {
		t.Fatal(err)
	}
	tr := made.(*Transport)
	tr.dialer.System, tr.dialer.HedgeAfter = own, 50*time.Millisecond
	return tr
}

func ask(t *testing.T, tr *Transport, kind uint16) ([]netip.Addr, error) {
	t.Helper()
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	q := new(mDNS.Msg)
	q.SetQuestion(name, kind)
	type answer struct {
		m   *mDNS.Msg
		err error
	}
	got := make(chan answer, 1)
	tr.ExchangeAsync(ctx, q, func(m *mDNS.Msg, err error) { got <- answer{m, err} })
	a := <-got
	if a.err != nil {
		return nil, a.err
	}
	if a.m.Id != q.Id || !a.m.Response || a.m.Rcode != mDNS.RcodeSuccess {
		t.Errorf("not an answer to the question: %v", a.m)
	}
	return dns.MessageToAddresses(a.m), nil
}

// A name the machine's DNS knows is answered without the other server, which
// may be out of reach - also when it has no address of the family asked for.
func TestTheMachinesOwnDNSComesFirst(t *testing.T) {
	up := &upstream{away: true}
	tr := transport(t, system(t, "10.1.2.3", false), up)
	// A busy computer must not make the machine's own DNS look quiet.
	tr.dialer.HedgeAfter = 10 * time.Second
	for kind, want := range map[uint16]string{mDNS.TypeA: "[10.1.2.3]", mDNS.TypeAAAA: "[]"} {
		started := time.Now()
		got, err := ask(t, tr, kind)
		if err != nil || fmt.Sprint(got) != want {
			t.Errorf("%s: %v %v, want %s", mDNS.TypeToString[kind], got, err, want)
		}
		if took := time.Since(started); took > 2*time.Second {
			t.Errorf("%s: waited %s for a server that is away", mDNS.TypeToString[kind], took)
		}
	}
	if n := up.asked.Load(); n != 0 {
		t.Errorf("the other server was asked %d times", n)
	}
}

// One that does not know the name, or keeps quiet, is no reason to stay out
// of the network.
func TestTheOtherServerHelps(t *testing.T) {
	for what, own := range map[string]*net.Resolver{"does not know": system(t, "", false), "quiet": system(t, "", true)} {
		tr := transport(t, own, &upstream{})
		for kind, want := range map[uint16]string{mDNS.TypeA: "[203.0.113.1]", mDNS.TypeAAAA: "[2001:db8::1]"} {
			if got, err := ask(t, tr, kind); err != nil || fmt.Sprint(got) != want {
				t.Errorf("%s, %s: %v %v, want %s", what, mDNS.TypeToString[kind], got, err, want)
			}
		}
	}
	// Neither helps: the error is the machine's own.
	tr := transport(t, system(t, "", false), &upstream{away: true})
	var dnsErr *net.DNSError
	if _, err := ask(t, tr, mDNS.TypeA); !errors.As(err, &dnsErr) {
		t.Errorf("no DNS error: %v", err)
	}
	// What is no address is the other server's to answer.
	up := &upstream{}
	tr = transport(t, system(t, "10.1.2.3", false), up)
	if _, err := ask(t, tr, mDNS.TypeTXT); err != nil || up.asked.Load() != 1 {
		t.Errorf("TXT: %v, asked %d times", err, up.asked.Load())
	}
}

func TestOptions(t *testing.T) {
	for _, o := range []Options{{}, {Upstream: "dns-system"}} {
		if _, err := New(context.Background(), nil, "dns-system", o); err == nil {
			t.Errorf("%+v was accepted", o)
		}
	}
}

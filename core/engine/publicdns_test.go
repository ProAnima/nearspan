package engine

import (
	"context"
	"fmt"
	"net"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	mDNS "github.com/miekg/dns"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/internal/publicdns"
)

// A route's server is resolved every time it connects. Through the
// "public-only" server a name that leads to this computer (or the local
// network) is refused there and then - whatever it resolved to when the
// route was added - and no connection is made; through a plain server the
// same name connects.
func TestPublicOnlyDNSKeepsARouteOffTheLocalNetwork(t *testing.T) {
	var accepted atomic.Int32
	listener, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer listener.Close()
	go func() {
		for {
			conn, err := listener.Accept()
			if err != nil {
				return
			}
			accepted.Add(1)
			_ = conn.Close()
		}
	}()
	port := listener.Addr().(*net.TCPAddr).Port
	config := fmt.Sprintf(`{
  "log": {"level": "error"},
  "dns": {"servers": [
    {"type": "hosts", "tag": "up", "predefined": {"router.rebind.example": "127.0.0.1"}},
    {"type": %q, "tag": %q, "upstream": "up"}
  ]},
  "inbounds": [{"type": "mixed", "tag": "mixed-in", "listen": "127.0.0.1", "listen_port": %d}],
  "outbounds": [
    {"type": "selector", "tag": "proxy", "outbounds": ["open", "guarded"], "default": "open", "interrupt_exist_connections": false},
    {"type": "http", "tag": "open", "server": "router.rebind.example", "server_port": %d, "domain_resolver": "up"},
    {"type": "http", "tag": "guarded", "server": "router.rebind.example", "server_port": %d, "domain_resolver": %q},
    {"type": "direct", "tag": "direct"}
  ],
  "route": {"final": "proxy"}
}`, publicdns.Type, configgen.TagDNSOwn, freePort(t), port, port, configgen.TagDNSOwn)
	e, err := Start(context.Background(), []byte(config), []string{"http://probe.example/generate_204"}, nil)
	if err != nil {
		t.Fatal(err)
	}
	defer e.Close()
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()

	if _, err := e.Probe(ctx, "open"); err == nil {
		t.Fatal("the listener is not a proxy: the probe cannot succeed")
	}
	if accepted.Load() == 0 {
		t.Fatal("through a plain server the name resolves and the route connects (the test's own premise)")
	}
	before := accepted.Load()
	_, err = e.Probe(ctx, "guarded")
	if err == nil || !strings.Contains(err.Error(), publicdns.ErrLocal.Error()) {
		t.Fatalf("a name that leads to the local network must be refused, got %v", err)
	}
	if accepted.Load() != before {
		t.Fatal("the guarded route connected to the local address")
	}
}

func TestPublicOnlyDNSAnswers(t *testing.T) {
	answer := func(records ...string) *mDNS.Msg {
		msg := new(mDNS.Msg)
		for _, text := range records {
			rr, err := mDNS.NewRR(text)
			if err != nil {
				t.Fatal(err)
			}
			msg.Answer = append(msg.Answer, rr)
		}
		return msg
	}
	for _, local := range [][]string{
		{"a.example. 60 IN A 192.168.1.1"},
		{"a.example. 60 IN A 10.0.0.1"},
		{"a.example. 60 IN A 127.0.0.1"},
		{"a.example. 60 IN A 169.254.169.254"},
		{"a.example. 60 IN A 100.64.0.1"},
		{"a.example. 60 IN A 0.0.0.0"},
		{"a.example. 60 IN AAAA ::1"},
		{"a.example. 60 IN AAAA fe80::1"},
		{"a.example. 60 IN AAAA fd00::1"},
		{"a.example. 60 IN AAAA ::ffff:192.168.1.1"},
		// One local record among public ones is enough: the dialer may pick it.
		{"a.example. 60 IN A 203.0.113.5", "a.example. 60 IN A 192.168.1.1"},
		{"a.example. 60 IN CNAME b.example.", "b.example. 60 IN A 192.168.1.1"},
	} {
		if err := publicdns.Check(answer(local...)); err == nil {
			t.Errorf("%v must be refused", local)
		}
	}
	for _, public := range [][]string{
		{"a.example. 60 IN A 203.0.113.5"},
		{"a.example. 60 IN A 8.8.8.8", "a.example. 60 IN AAAA 2001:4860:4860::8888"},
		{"a.example. 60 IN CNAME b.example.", "b.example. 60 IN A 1.1.1.1"},
		{},
	} {
		if err := publicdns.Check(answer(public...)); err != nil {
			t.Errorf("%v: %v", public, err)
		}
	}
	if err := publicdns.Check(nil); err != nil {
		t.Fatal(err)
	}
}

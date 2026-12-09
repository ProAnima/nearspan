package traffic

import (
	"context"
	"net"
	"testing"
	"time"

	"github.com/sagernet/sing-box/adapter"
	N "github.com/sagernet/sing/common/network"
)

// stubOutbound is an outbound that is only ever asked for its tag.
type stubOutbound struct {
	N.Dialer
	tag string
}

func (o stubOutbound) Type() string           { return "test" }
func (o stubOutbound) Tag() string            { return o.tag }
func (o stubOutbound) Network() []string      { return []string{"tcp"} }
func (o stubOutbound) Dependencies() []string { return nil }

func outbound(tag string) adapter.Outbound { return stubOutbound{tag: tag} }

// A listener learns of every connection that ends, with its final counts,
// and Received adds up what came back over a path - live connections too.
func TestClosedConnectionsAndReceivedBytes(t *testing.T) {
	l := New(100, time.Hour, nil)
	var closed []Record
	l.SetOnClose(func(r Record) { closed = append(closed, r) })

	open := func(path string) (app, remote net.Conn) {
		client, server := net.Pipe()
		t.Cleanup(func() { client.Close(); server.Close() })
		wrapped := l.RoutedConnection(context.Background(), server, adapter.InboundContext{Network: "tcp", Domain: "example.com"}, nil, outbound(path))
		return client, wrapped
	}
	answer := func(app, remote net.Conn, n int) {
		written := make(chan struct{})
		go func() { _, _ = remote.Write(make([]byte, n)); close(written) }()
		buf := make([]byte, n)
		for got := 0; got < n; {
			m, err := app.Read(buf[got:])
			if err != nil {
				t.Fatal(err)
			}
			got += m
		}
		<-written // the bytes are counted once the write has returned
	}

	_, quiet := open("vless-main")
	appB, live := open("vless-main")
	appC, other := open("hy2-main")
	if l.Received("vless-main") != 0 {
		t.Fatal("nothing has come back yet")
	}
	answer(appB, live, 1000)
	answer(appC, other, 500)
	if got := l.Received("vless-main"); got != 1000 {
		t.Fatalf("bytes of a connection that is still open count: %d", got)
	}
	if got := l.Received("hy2-main"); got != 500 {
		t.Fatalf("each path has its own count: %d", got)
	}

	_ = quiet.Close()
	_ = quiet.Close() // closing twice reports once
	if len(closed) != 1 || closed[0].Down != 0 || closed[0].Path != "vless-main" || closed[0].End.IsZero() {
		t.Fatalf("a connection that got nothing: %+v", closed)
	}
	_ = live.Close()
	if len(closed) != 2 || closed[1].Down != 1000 {
		t.Fatalf("the final counts are reported: %+v", closed)
	}
	if got := l.Received("vless-main"); got != 1000 {
		t.Fatalf("ended connections still count: %d", got)
	}
}

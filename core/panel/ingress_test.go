package panel

import (
	"context"
	"crypto/tls"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"slices"
	"testing"
	"time"
)

// The panel's own address is unreachable (a closed port stands in for an
// ISP block); the ingress forwards to the panel; requests still succeed and
// keep their host name.
func TestBlockedServerIsReachedThroughIngress(t *testing.T) {
	var gotHost string
	panelSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		gotHost = r.Host
		_, _ = io.WriteString(w, "ok")
	}))
	defer panelSrv.Close()

	closed, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	blockedAddr := closed.Addr().String()
	closed.Close()

	d := newIngressDialer([]string{panelSrv.Listener.Addr().String()}, func(string, string) bool { return true })
	client := &http.Client{Timeout: 10 * time.Second, Transport: &http.Transport{DialContext: d.DialContext}}

	for i := 0; i < 2; i++ {
		start := time.Now()
		resp, err := client.Get("http://" + blockedAddr + "/client/v1/config")
		if err != nil {
			t.Fatal(err)
		}
		body, _ := io.ReadAll(resp.Body)
		resp.Body.Close()
		if string(body) != "ok" || gotHost != blockedAddr {
			t.Fatalf("expected the panel through the ingress with the original host, got %q host %q", body, gotHost)
		}
		if i == 1 && time.Since(start) > time.Second {
			t.Fatal("a known-blocked direct path must be skipped, not retried")
		}
		client.CloseIdleConnections()
	}
}

// Only the panel's own hosts, on their own ports, go through the ingress:
// the enrolled base and its mirrors, nothing else.
func TestIngressCoversOnlyThePanelHosts(t *testing.T) {
	t.Setenv("NEARSPAN_INGRESS", "")
	c, err := New("https://Relay.example.com", Endpoints{
		Mirrors: []string{"https://mirror.example.net:8443"},
		Ingress: []string{"203.0.113.7:443", "[2001:db8::7]:8443", "not an address", "203.0.113.7:443"},
	})
	if err != nil {
		t.Fatal(err)
	}
	if want := []string{"203.0.113.7:443", "[2001:db8::7]:8443"}; !slices.Equal(c.dialer.ingress, want) {
		t.Fatalf("ingress = %q, want %q (bad entries and repeats dropped)", c.dialer.ingress, want)
	}
	for _, tc := range []struct {
		host, port string
		want       bool
	}{
		{"relay.example.com", "443", true},
		{"RELAY.example.com", "443", true},
		{"mirror.example.net", "8443", true},
		{"relay.example.com", "80", false},
		{"mirror.example.net", "443", false},
		{"evil-relay.example.com", "443", false},
		{"other.example.org", "443", false},
		{"203.0.113.7", "443", false},
	} {
		if got := c.dialer.covers(tc.host, tc.port); got != tc.want {
			t.Errorf("%s:%s: got %v want %v", tc.host, tc.port, got, tc.want)
		}
	}
}

// Without ingress from the relay the dialer goes straight to the panel;
// NEARSPAN_INGRESS still sets the list for development.
func TestIngressComesFromTheRelayOrTheOverride(t *testing.T) {
	t.Setenv("NEARSPAN_INGRESS", "")
	c, err := New("https://relay.example.com", Endpoints{})
	if err != nil {
		t.Fatal(err)
	}
	if len(c.dialer.ingress) != 0 {
		t.Fatalf("no built-in ingress: %q", c.dialer.ingress)
	}
	t.Setenv("NEARSPAN_INGRESS", " 198.51.100.4:8443 , 198.51.100.5:443")
	c, err = New("https://relay.example.com", Endpoints{Ingress: []string{"203.0.113.7:443"}})
	if err != nil {
		t.Fatal(err)
	}
	if want := []string{"198.51.100.4:8443", "198.51.100.5:443"}; !slices.Equal(c.dialer.ingress, want) {
		t.Fatalf("override: %q, want %q", c.dialer.ingress, want)
	}
}

// Clients built one after another share what they learned about blocked
// paths (the service builds one per call).
func TestBlockedPathsAreSharedAcrossClients(t *testing.T) {
	a, _ := New("https://relay.example.com", Endpoints{})
	b, _ := New("https://relay.example.com", Endpoints{})
	a.dialer.markBlocked("relay.example.com:443")
	defer a.dialer.clearBlocked("relay.example.com:443")
	if !b.dialer.isBlocked("relay.example.com:443") {
		t.Fatal("a blocked path must be remembered across clients")
	}
}

func TestDirectPathIsPreferredWhenItWorks(t *testing.T) {
	direct := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = io.WriteString(w, "direct")
	}))
	defer direct.Close()
	d := newIngressDialer([]string{"127.0.0.1:1"}, func(string, string) bool { return true })
	conn, err := d.DialContext(context.Background(), "tcp", direct.Listener.Addr().String())
	if err != nil {
		t.Fatal(err)
	}
	conn.Close()
	if d.isBlocked(direct.Listener.Addr().String()) {
		t.Fatal("a working direct path must not be marked blocked")
	}
}

// TCP to the server goes through but its TLS stalls (a Russian ISP's DPI):
// the stalled direct path counts as blocked, the request goes through the
// ingress, still verifying the real host's certificate, and the next one
// skips the direct path at once.
func TestStalledTLSFallsBackToTheIngress(t *testing.T) {
	panelSrv := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = io.WriteString(w, "ok")
	}))
	defer panelSrv.Close()
	// Accepts TCP and then says nothing: the handshake never completes.
	stall, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer stall.Close()
	go func() {
		for {
			c, err := stall.Accept()
			if err != nil {
				return
			}
			defer c.Close()
		}
	}()

	old := directHandshake
	directHandshake = 300 * time.Millisecond
	defer func() { directHandshake = old }()
	roots := panelSrv.Client().Transport.(*http.Transport).TLSClientConfig.RootCAs
	d := newIngressDialer([]string{panelSrv.Listener.Addr().String()}, func(string, string) bool { return true })
	d.tlsConfig = func(host string) *tls.Config {
		return &tls.Config{ServerName: host, RootCAs: roots, NextProtos: []string{"http/1.1"}}
	}
	client := &http.Client{Timeout: 10 * time.Second, Transport: &http.Transport{DialTLSContext: d.DialTLSContext}}
	for i := 0; i < 2; i++ {
		start := time.Now()
		resp, err := client.Get("https://" + stall.Addr().String() + "/client/v1/config")
		if err != nil {
			t.Fatal(err)
		}
		body, _ := io.ReadAll(resp.Body)
		resp.Body.Close()
		if string(body) != "ok" {
			t.Fatalf("through the ingress: %q", body)
		}
		if i == 1 && time.Since(start) > 200*time.Millisecond {
			t.Fatal("a known-stalled direct path must be skipped")
		}
		client.CloseIdleConnections()
	}
}

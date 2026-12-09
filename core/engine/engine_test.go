package engine

import (
	"context"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/traffic"
)

func freePort(t *testing.T) int {
	t.Helper()
	l, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer l.Close()
	return l.Addr().(*net.TCPAddr).Port
}

// testConfig has two working routes ("good", "spare"), one dead route
// ("dead", a SOCKS server that does not exist) and a local mixed inbound,
// so the engine runs without administrator rights or a TUN device.
func testConfig(mixedPort, deadPort int) []byte {
	return []byte(fmt.Sprintf(`{
  "log": {"level": "error"},
  "inbounds": [{"type": "mixed", "tag": "mixed-in", "listen": "127.0.0.1", "listen_port": %d}],
  "outbounds": [
    {"type": "selector", "tag": "proxy", "outbounds": ["good", "spare", "dead"], "default": "good", "interrupt_exist_connections": false},
    {"type": "direct", "tag": "good"},
    {"type": "direct", "tag": "spare"},
    {"type": "socks", "tag": "dead", "server": "127.0.0.1", "server_port": %d},
    {"type": "direct", "tag": "direct"}
  ],
  "route": {"rules": [{"domain_suffix": ["direct.test"], "outbound": "direct"}], "final": "proxy"}
}`, mixedPort, deadPort))
}

func start(t *testing.T, log *traffic.Log) (*Engine, string, int) {
	t.Helper()
	target := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/generate_204" {
			w.WriteHeader(http.StatusNoContent)
			return
		}
		_, _ = io.WriteString(w, strings.Repeat("x", 4096))
	}))
	t.Cleanup(target.Close)
	mixed := freePort(t)
	e, err := Start(context.Background(), testConfig(mixed, freePort(t)), []string{target.URL + "/generate_204"}, log)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = e.Close() })
	if log != nil {
		log.SetPathResolver(e.PathFor)
	}
	return e, target.URL, mixed
}

func TestProbeDistinguishesWorkingAndDeadRoutes(t *testing.T) {
	e, _, _ := start(t, nil)
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	if _, err := e.Probe(ctx, "good"); err != nil {
		t.Fatalf("good route must answer: %v", err)
	}
	if _, err := e.Probe(ctx, "dead"); err == nil {
		t.Fatal("dead route must fail its probe")
	}
	if _, err := e.Probe(ctx, "missing"); err == nil {
		t.Fatal("unknown route must fail")
	}
}

func TestSwitchChangesSelectedRoute(t *testing.T) {
	e, _, _ := start(t, nil)
	if e.Selected() != "good" {
		t.Fatalf("default route = %q", e.Selected())
	}
	if err := e.Switch("spare"); err != nil {
		t.Fatal(err)
	}
	if e.Selected() != "spare" || e.PathFor("proxy") != "spare" || e.PathFor("direct") != "direct" {
		t.Fatalf("selected=%q", e.Selected())
	}
	if err := e.Switch("nope"); err == nil {
		t.Fatal("switching to an unknown route must fail")
	}
}

func TestTrafficLogRecordsPathBytesAndEnd(t *testing.T) {
	log := traffic.New(100, time.Hour, nil)
	e, targetURL, mixed := start(t, log)
	if err := e.Switch("spare"); err != nil {
		t.Fatal(err)
	}
	proxy, _ := url.Parse(fmt.Sprintf("http://127.0.0.1:%d", mixed))
	client := &http.Client{Transport: &http.Transport{Proxy: http.ProxyURL(proxy), DisableKeepAlives: true}, Timeout: 5 * time.Second}
	resp, err := client.Get(targetURL + "/payload")
	if err != nil {
		t.Fatal(err)
	}
	body, _ := io.ReadAll(resp.Body)
	resp.Body.Close()
	if len(body) != 4096 {
		t.Fatalf("payload size %d", len(body))
	}

	deadline := time.Now().Add(3 * time.Second)
	for time.Now().Before(deadline) {
		for _, r := range log.Since(0) {
			if r.Path == "spare" && r.Down >= 4096 && r.Up > 0 && !r.End.IsZero() {
				if r.Network != "tcp" || !strings.HasPrefix(r.Dest, "127.0.0.1") {
					t.Fatalf("unexpected record %+v", r)
				}
				return
			}
		}
		time.Sleep(50 * time.Millisecond)
	}
	t.Fatalf("no finished record through the selected route: %+v", log.Since(0))
}

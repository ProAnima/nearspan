package panel

import (
	"context"
	"crypto/tls"
	"encoding/json"
	"errors"
	"net"
	"net/http"
	"net/http/httptest"
	"slices"
	"strings"
	"testing"
	"time"
)

func TestEnrollAndFetchAgainstPanelShapes(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/client/v1/enroll":
			var body map[string]string
			_ = json.NewDecoder(r.Body).Decode(&body)
			if body["code"] != "7KQ4-PX2M" || body["platform"] != "windows" {
				w.WriteHeader(http.StatusNotFound)
				_, _ = w.Write([]byte(`{"detail":"Enrollment code is invalid or expired"}`))
				return
			}
			_, _ = w.Write([]byte(`{"device":{"id":"dev_1","name":"pc"},"device_token":"tok","mesh_auth_key":"hskey","config":{"schema":"x"}}`))
		case "/client/v1/config":
			if r.Header.Get("Authorization") != "Bearer tok" {
				w.WriteHeader(http.StatusUnauthorized)
				_, _ = w.Write([]byte(`{"detail":"Unknown or revoked device"}`))
				return
			}
			_, _ = w.Write([]byte(`{"schema":"x","revision":"r2"}`))
		case "/client/v1/enroll-codes":
			_, _ = w.Write([]byte(`{"code":"ABCD-EFGH","expires_at":123}`))
		}
	}))
	defer srv.Close()
	c, err := New(srv.URL, Endpoints{})
	if err != nil {
		t.Fatal(err)
	}
	ctx := context.Background()
	if _, err := c.Enroll(ctx, "WRONG-CODE", "pc", "windows"); !errors.Is(err, ErrInvalidCode) {
		t.Fatalf("wrong code: %v", err)
	}
	e, err := c.Enroll(ctx, "7KQ4-PX2M", "pc", "windows")
	if err != nil || e.DeviceToken != "tok" || e.MeshAuthKey != "hskey" || string(e.Config) != `{"schema":"x"}` {
		t.Fatalf("enroll: %+v %v", e, err)
	}
	if raw, err := c.FetchConfig(ctx, "tok"); err != nil || string(raw) != `{"schema":"x","revision":"r2"}` {
		t.Fatalf("config: %s %v", raw, err)
	}
	if _, err := c.FetchConfig(ctx, "other"); !errors.Is(err, ErrRevoked) {
		t.Fatalf("revoked: %v", err)
	}
	if code, err := c.IssueCode(ctx, "tok"); err != nil || code.Code != "ABCD-EFGH" {
		t.Fatalf("code: %+v %v", code, err)
	}
}

func TestMirrorsAreTriedOnlyForOutages(t *testing.T) {
	down := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { w.WriteHeader(http.StatusBadGateway) }))
	defer down.Close()
	calls := 0
	up := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		calls++
		_, _ = w.Write([]byte(`{"schema":"x"}`))
	}))
	defer up.Close()
	c := &Client{Bases: []string{"http://127.0.0.1:1", down.URL, up.URL}, HTTP: http.DefaultClient}
	if _, err := c.FetchConfig(context.Background(), "tok"); err != nil || calls != 1 {
		t.Fatalf("mirror fallback: calls=%d err=%v", calls, err)
	}

	// The relay's own 401 is a revocation, a proxy's in front of it is not.
	for body, want := range map[string]bool{`{"detail":"Unknown or revoked device"}`: true, "<h1>401 Authorization Required</h1>": false, "": false} {
		revoked := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.WriteHeader(http.StatusUnauthorized)
			_, _ = w.Write([]byte(body))
		}))
		c = &Client{Bases: []string{revoked.URL, up.URL}, HTTP: http.DefaultClient}
		if _, err := c.FetchConfig(context.Background(), "tok"); err == nil || errors.Is(err, ErrRevoked) != want || calls != 1 {
			t.Errorf("%q: calls=%d err=%v, want a revocation: %v", body, calls, err, want)
		}
		revoked.Close()
	}
}

func TestBaseValidation(t *testing.T) {
	for _, ok := range []string{"https://relay.example.com", "http://127.0.0.1:8088", "http://localhost:8088/"} {
		if err := ValidateBase(ok); err != nil {
			t.Errorf("%s: %v", ok, err)
		}
	}
	for _, bad := range []string{
		"http://relay.example.com", "ftp://x", "https://relay.example.com/sub/x", "relay.example.com",
		"https://user@relay.example.com", "https://relay.example.com?x=1", "https://relay.example.com:0",
		"https://relay.example.com:", "https://",
	} {
		if err := ValidateBase(bad); !errors.Is(err, ErrInvalidBase) {
			t.Errorf("%s must be rejected as an invalid base: %v", bad, err)
		}
	}
}

// There is no built-in panel: a client needs the address the person gave.
func TestNewNeedsABase(t *testing.T) {
	for _, empty := range []string{"", "  ", "/"} {
		if _, err := New(empty, Endpoints{}); !errors.Is(err, ErrNoBase) {
			t.Errorf("%q: %v, want ErrNoBase", empty, err)
		}
	}
	if _, err := New("http://relay.example.com", Endpoints{}); !errors.Is(err, ErrInvalidBase) {
		t.Errorf("plain http to a public host: %v", err)
	}
	c, err := New("https://relay.example.com/", Endpoints{})
	if err != nil || !slices.Equal(c.Bases, []string{"https://relay.example.com"}) {
		t.Fatalf("bases: %v %v", c.Bases, err)
	}
}

// The base comes first, then the relay's mirrors in their order; mirrors
// that are not https base URLs, and repeats, are left out.
func TestMirrorsFollowTheBase(t *testing.T) {
	c, err := New("https://relay.example.com", Endpoints{Mirrors: []string{
		"https://mirror-a.example.net/", "http://plain.example.net", "https://mirror-b.example.net:8443",
		"https://relay.example.com", "https://mirror-c.example.net/path", "https://MIRROR-A.example.net",
	}})
	if err != nil {
		t.Fatal(err)
	}
	want := []string{"https://relay.example.com", "https://mirror-a.example.net", "https://mirror-b.example.net:8443"}
	if !slices.Equal(c.Bases, want) {
		t.Fatalf("bases = %q, want %q", c.Bases, want)
	}
}

func TestNormalizeBase(t *testing.T) {
	for in, want := range map[string]string{
		"relay.example.com":              "https://relay.example.com",
		" Relay.Example.com/ ":           "https://relay.example.com",
		"relay.example.com:8443":         "https://relay.example.com:8443",
		"https://relay.example.com//":    "https://relay.example.com",
		"HTTPS://relay.example.com":      "https://relay.example.com",
		"203.0.113.10":                   "https://203.0.113.10",
		"[2001:db8::10]:8443":            "https://[2001:db8::10]:8443",
		"http://127.0.0.1:8088":          "http://127.0.0.1:8088",
		"http://localhost:8088/":         "http://localhost:8088",
		"https://relay.example.com:443/": "https://relay.example.com:443",
	} {
		if got, err := NormalizeBase(in); err != nil || got != want {
			t.Errorf("%q: %q %v, want %q", in, got, err, want)
		}
	}
	if _, err := NormalizeBase(" "); !errors.Is(err, ErrNoBase) {
		t.Errorf("empty: %v", err)
	}
	for _, bad := range []string{"http://relay.example.com", "relay.example.com/path", "relay.example.com:99999", "a b"} {
		if _, err := NormalizeBase(bad); !errors.Is(err, ErrInvalidBase) {
			t.Errorf("%q: %v, want ErrInvalidBase", bad, err)
		}
	}
}

// A panel whose own address cannot be reached answers through the ingress
// the relay gave, and the next mirror after that; TLS always names the
// panel's host.
func TestEndpointsFromTheRelayAreUsed(t *testing.T) {
	t.Setenv("NEARSPAN_INGRESS", "")
	var hosts []string
	srv := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		hosts = append(hosts, r.Host)
		_, _ = w.Write([]byte(`{"schema":"x"}`))
	}))
	defer srv.Close()
	roots := srv.Client().Transport.(*http.Transport).TLSClientConfig.RootCAs
	closed, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	blocked := closed.Addr().String()
	closed.Close()

	// Through the ingress: the base is blocked, the ingress forwards to it.
	c, err := New("https://"+blocked, Endpoints{Ingress: []string{srv.Listener.Addr().String()}})
	if err != nil {
		t.Fatal(err)
	}
	var named []string
	c.dialer.tlsConfig = func(host string) *tls.Config {
		named = append(named, host)
		return &tls.Config{ServerName: host, RootCAs: roots, NextProtos: []string{"http/1.1"}}
	}
	if _, err := c.FetchConfig(context.Background(), "tok"); err != nil {
		t.Fatalf("through the ingress: %v", err)
	}
	if len(hosts) != 1 || hosts[0] != blocked || len(named) == 0 || named[len(named)-1] != "127.0.0.1" {
		t.Fatalf("the request and its TLS name the panel, never the forwarder: %q %q", hosts, named)
	}

	// A mirror from the relay: the base is down and there is no ingress.
	c, err = New("https://"+blocked, Endpoints{Mirrors: []string{srv.URL}})
	if err != nil {
		t.Fatal(err)
	}
	c.dialer.tlsConfig = func(host string) *tls.Config {
		return &tls.Config{ServerName: host, RootCAs: roots, NextProtos: []string{"http/1.1"}}
	}
	if _, err := c.FetchConfig(context.Background(), "tok"); err != nil || len(hosts) != 2 {
		t.Fatalf("through the mirror: %v %q", err, hosts)
	}
}

// Every request says which route types this client runs, so a panel offers
// only those (an older client never gets an AmneziaWG route).
func TestRequestsCarryTheSupportedRouteTypes(t *testing.T) {
	var got []string
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		got = append(got, r.URL.Path+" "+r.Header.Get(OutboundsHeader))
		switch r.URL.Path {
		case "/client/v1/enroll":
			_, _ = w.Write([]byte(`{"device":{"id":"dev_1","name":"pc"},"device_token":"tok","config":{"schema":"x"}}`))
		default:
			_, _ = w.Write([]byte(`{"schema":"x"}`))
		}
	}))
	defer srv.Close()
	c := &Client{Bases: []string{srv.URL}, HTTP: srv.Client()}
	if _, err := c.Enroll(context.Background(), "7KQ4-PX2M", "pc", "windows"); err != nil {
		t.Fatal(err)
	}
	if _, err := c.FetchConfig(context.Background(), "tok"); err != nil {
		t.Fatal(err)
	}
	want := []string{"/client/v1/enroll vless,trojan,hysteria2,amneziawg", "/client/v1/config vless,trojan,hysteria2,amneziawg"}
	if len(got) != 2 || got[0] != want[0] || got[1] != want[1] {
		t.Fatalf("got %q, want %q", got, want)
	}
}

// Every request names the config features this client understands; without
// it the panel leaves out fields an older client would refuse.
func TestRequestsCarryTheConfigFeatures(t *testing.T) {
	var got []string
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		got = append(got, r.Header.Get(FeaturesHeader))
		_, _ = w.Write([]byte(`{"schema":"x"}`))
	}))
	defer srv.Close()
	c := &Client{Bases: []string{srv.URL}, HTTP: srv.Client()}
	if _, err := c.FetchConfig(context.Background(), "tok"); err != nil {
		t.Fatal(err)
	}
	if len(got) != 1 || got[0] != "route-reports,panel-endpoints,rule-set-apps" {
		t.Fatalf("features header = %q, want route-reports,panel-endpoints,rule-set-apps", got)
	}
}

// A server install names itself, and only it: a server key would make an
// ordinary device a server, or the other way round.
func TestAServerNamesItself(t *testing.T) {
	var got []string
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		got = append(got, r.Method+" "+r.URL.Path+" "+r.Header.Get(FeaturesHeader))
		_, _ = w.Write([]byte(`{"left": true}`))
	}))
	defer srv.Close()
	c := &Client{Bases: []string{srv.URL}, HTTP: srv.Client(), Server: true}
	if err := c.Leave(context.Background(), "tok"); err != nil {
		t.Fatal(err)
	}
	if want := "POST /client/v1/leave route-reports,panel-endpoints,rule-set-apps,server-mode"; len(got) != 1 || got[0] != want {
		t.Fatalf("got %q, want %q", got, want)
	}
}

// The panel's answers to a server key are told apart by their code.
func TestServerKeyAnswers(t *testing.T) {
	for _, c := range []struct {
		status int
		body   string
		want   error
	}{
		{410, `{"detail": "x", "code": "server_key_spent", "params": {}}`, ErrServerKeySpent},
		{400, `{"detail": "x", "code": "server_mode_required"}`, ErrServerModeRequired},
		{409, `{"detail": "x", "code": "mesh_rules_external"}`, ErrMeshRulesExternal},
		{409, `{"detail": "x", "code": "server_name_shared"}`, ErrServerNameShared},
		{409, `{"detail": "Device limit reached"}`, ErrDeviceLimit},
		{404, `{"detail": "The server key is unknown"}`, ErrInvalidCode},
		{404, `{"detail": "Enrollment code is invalid or expired"}`, ErrInvalidCode},
	} {
		if err := statusError(c.status, 0, []byte(c.body)); !errors.Is(err, c.want) {
			t.Errorf("%d %s: %v, want %v", c.status, c.body, err, c.want)
		}
	}
}

// The panel says how long to wait before the next try.
func TestRetryAfter(t *testing.T) {
	for _, c := range []struct {
		status int
		header string
		want   time.Duration
	}{
		{503, "600", 10 * time.Minute}, {429, "900", 15 * time.Minute}, {503, "", 0}, {429, "soon", 0}, {503, "-5", 0},
		{503, "172800", 24 * time.Hour}, {503, "99999999", 24 * time.Hour},
	} {
		srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
			w.Header().Set("Retry-After", c.header)
			w.WriteHeader(c.status)
		}))
		client := &Client{Bases: []string{srv.URL}, HTTP: srv.Client()}
		_, err := client.Enroll(context.Background(), "ABCD-EFGH", "pc", "linux")
		srv.Close()
		if got := RetryAfter(err); err == nil || got != c.want {
			t.Errorf("%d %q: %s, want %s (%v)", c.status, c.header, got, c.want, err)
		}
		if want := map[int]error{503: ErrUnavailable, 429: ErrRateLimited}[c.status]; !errors.Is(err, want) {
			t.Errorf("%d is %v", c.status, err)
		}
	}
	if RetryAfter(nil) != 0 || RetryAfter(ErrUnavailable) != 0 {
		t.Error("a wait nobody asked for")
	}
}

// An enrollment that reached the panel is not sent again to a mirror (the
// same panel): the panel may have used up the code before failing, and the
// mirror would answer "code invalid or expired" instead of the real reason.
// One that never reached a panel still moves on.
func TestEnrollIsNotRepeatedOnAMirror(t *testing.T) {
	codeUsed := false
	busy := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		codeUsed = true
		w.WriteHeader(http.StatusServiceUnavailable)
		_, _ = w.Write([]byte(`{"detail":"Mesh control plane is unavailable"}`))
	}))
	defer busy.Close()
	mirror := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if codeUsed {
			w.WriteHeader(http.StatusNotFound)
			_, _ = w.Write([]byte(`{"detail":"Enrollment code is invalid or expired"}`))
			return
		}
		_, _ = w.Write([]byte(`{"device":{"id":"dev_1","name":"pc"},"device_token":"t","config":{"schema":"x"}}`))
	}))
	defer mirror.Close()

	c := &Client{Bases: []string{busy.URL, mirror.URL}, HTTP: http.DefaultClient}
	_, err := c.Enroll(context.Background(), "ABCD-EFGH", "pc", "windows")
	if errors.Is(err, ErrInvalidCode) || !errors.Is(err, ErrUnavailable) || !strings.Contains(err.Error(), "Mesh control plane") {
		t.Fatalf("the panel's own answer, not the mirror's: %v", err)
	}

	codeUsed = false
	c = &Client{Bases: []string{"http://127.0.0.1:1", mirror.URL}, HTTP: http.DefaultClient}
	if e, err := c.Enroll(context.Background(), "ABCD-EFGH", "pc", "windows"); err != nil || e.DeviceID != "dev_1" {
		t.Fatalf("a panel that could not be reached is skipped: %+v %v", e, err)
	}
}

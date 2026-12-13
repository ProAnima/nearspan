package api

import (
	"context"
	"encoding/json"
	"fmt"
	"net"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/failover"
	"github.com/ProAnima/nearspan/core/rdp"
	"github.com/ProAnima/nearspan/core/service"
)

const token = "test-token"

// fakeRDP records the switch without touching the real system.
type fakeRDP struct {
	allowed, closed bool
	user            string
}

func (f *fakeRDP) Status(_ context.Context, user string) (rdp.Status, error) {
	return rdp.Status{Supported: true, Edition: "Professional", Allowed: f.allowed, BuiltinOpen: !f.closed,
		User: user, UserAllowed: user != "" && user == f.user}, nil
}
func (f *fakeRDP) Allow(_ context.Context, user string) error {
	f.allowed, f.user = true, user
	return nil
}
func (f *fakeRDP) Disallow(context.Context) error     { f.allowed = false; return nil }
func (f *fakeRDP) CloseBuiltin(context.Context) error { f.closed = true; return nil }

const serverConfig = `{
  "schema": "proanima.client-config/v1",
  "revision": "r1",
  "issued_at": "2026-11-26T10:00:00Z",
  "device": {"id": "dev_1", "name": "home-pc"},
  "routes": [
    {"id": "vless-main", "label": "VLESS Main", "outbound": {"type": "vless"}},
    {"id": "hy2-main", "label": "Hysteria2 Main", "outbound": {"type": "hysteria2"}}
  ],
  "probe": {"targets": ["https://www.gstatic.com/generate_204"]},
  "rule_sets": [],
  "mesh": {"control_url": "https://hs.example.net", "base_domain": "pa.internal"},
  "dns": {"remote": "1.1.1.1", "direct": "203.0.113.53"}
}`

func freePort(t *testing.T) int {
	l, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer l.Close()
	return l.Addr().(*net.TCPAddr).Port
}

// testBuild swaps TUN and real protocols for a loopback mixed inbound and
// direct outbounds tagged with the server's route ids, so the real engine,
// controller and API run without administrator rights.
func testBuild(t *testing.T) service.BuildFunc {
	port := freePort(t)
	return func(in configgen.Input) ([]byte, error) {
		ids := in.Server.RouteIDs()
		outbounds := []any{map[string]any{"type": "selector", "tag": "proxy", "outbounds": ids, "default": ids[0]}}
		for _, id := range ids {
			outbounds = append(outbounds, map[string]any{"type": "direct", "tag": id})
		}
		outbounds = append(outbounds, map[string]any{"type": "direct", "tag": "direct"})
		return json.Marshal(map[string]any{
			"log":       map[string]any{"level": "error"},
			"inbounds":  []any{map[string]any{"type": "mixed", "tag": "mixed-in", "listen": "127.0.0.1", "listen_port": port}},
			"outbounds": outbounds,
			"route":     map[string]any{"final": "proxy"},
		})
	}
}

type client struct {
	t    *testing.T
	base string
}

func (c client) do(method, path, body string, auth bool) (int, map[string]any) {
	c.t.Helper()
	req, _ := http.NewRequest(method, c.base+path, strings.NewReader(body))
	if auth {
		req.Header.Set("Authorization", "Bearer "+token)
	}
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		c.t.Fatal(err)
	}
	defer resp.Body.Close()
	var out map[string]any
	_ = json.NewDecoder(resp.Body).Decode(&out)
	return resp.StatusCode, out
}

func (c client) waitFor(desc string, pred func(map[string]any) bool) map[string]any {
	c.t.Helper()
	deadline := time.Now().Add(10 * time.Second)
	for time.Now().Before(deadline) {
		if _, st := c.do("GET", "/v1/status", "", true); pred(st) {
			return st
		}
		time.Sleep(50 * time.Millisecond)
	}
	_, st := c.do("GET", "/v1/status", "", true)
	c.t.Fatalf("timed out waiting for %s; last status %v", desc, st)
	return nil
}

func failoverOf(st map[string]any) map[string]any {
	f, _ := st["failover"].(map[string]any)
	return f
}

func TestAPIEndToEnd(t *testing.T) {
	probe := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { w.WriteHeader(http.StatusNoContent) }))
	defer probe.Close()

	stateDir := t.TempDir()
	svc, err := service.New(service.Options{
		StateDir: stateDir, Platform: configgen.Windows, Build: testBuild(t), BuildMesh: offlineMesh,
		Policy: failover.DefaultPolicy(), ProbeTargets: []string{probe.URL}, RDP: &fakeRDP{},
	})
	if err != nil {
		t.Fatal(err)
	}
	srv := httptest.NewServer(Handler(svc, token))
	defer srv.Close()
	defer svc.Disconnect()
	c := client{t, srv.URL}

	if code, _ := c.do("GET", "/v1/status", "", false); code != http.StatusUnauthorized {
		t.Fatalf("missing token: got %d", code)
	}
	req, _ := http.NewRequest("GET", srv.URL+"/v1/status", nil)
	req.Header.Set("Authorization", "Bearer "+token)
	req.Header.Set("Origin", "https://evil.example")
	if resp, err := http.DefaultClient.Do(req); err != nil || resp.StatusCode != http.StatusForbidden {
		t.Fatalf("browser origin must be refused: %v %v", resp, err)
	}

	if code, st := c.do("GET", "/v1/status", "", true); code != 200 || st["enrolled"] != false {
		t.Fatalf("fresh device: %d %v", code, st)
	}
	if code, _ := c.do("POST", "/v1/connect", "", true); code != http.StatusConflict {
		t.Fatalf("connect before enrollment must fail, got %d", code)
	}

	if code, _ := c.do("POST", "/v1/import", `{"config": {"schema": "v0"}}`, true); code != http.StatusBadRequest {
		t.Fatalf("invalid config must be rejected, got %d", code)
	}
	if code, st := c.do("POST", "/v1/import", `{"config": `+serverConfig+`}`, true); code != 200 || st["enrolled"] != true {
		t.Fatalf("import: %d %v", code, st)
	}
	if code, _ := c.do("POST", "/v1/connect", "", true); code != 200 {
		t.Fatalf("connect: %d", code)
	}
	c.waitFor("primary route", func(st map[string]any) bool {
		f := failoverOf(st)
		return st["connected"] == true && f["mode"] == "primary" && f["active"] == "vless-main"
	})

	if code, _ := c.do("PUT", "/v1/routes/pin", `{"route":"hy2-main"}`, true); code != 200 {
		t.Fatalf("pin: %d", code)
	}
	c.waitFor("pinned route", func(st map[string]any) bool {
		f := failoverOf(st)
		return f["mode"] == "pinned" && f["active"] == "hy2-main"
	})
	if code, _ := c.do("PUT", "/v1/routes/pin", `{"route":"nope"}`, true); code != http.StatusBadRequest {
		t.Fatalf("unknown route pin must fail, got %d", code)
	}
	if code, _ := c.do("DELETE", "/v1/routes/pin", "", true); code != 200 {
		t.Fatalf("unpin: %d", code)
	}
	c.waitFor("automatic again", func(st map[string]any) bool { return failoverOf(st)["mode"] == "primary" })

	bad := `{"rules":[{"kind":"domain","value":"not a domain","action":"direct"}],"rule_sets":{},"pinned_route":"","kill_switch":true}`
	if code, _ := c.do("PUT", "/v1/settings", bad, true); code != http.StatusBadRequest {
		t.Fatalf("invalid rule must be rejected, got %d", code)
	}
	good := `{"rules":[{"kind":"domain","value":"office.example.org","action":"direct"}],"rule_sets":{},"pinned_route":"","kill_switch":true}`
	if code, body := c.do("PUT", "/v1/settings", good, true); code != 200 || !strings.Contains(fmt.Sprint(body["rules"]), "office.example.org") {
		t.Fatalf("valid settings: %d %v", code, body)
	}
	c.waitFor("reconnected after settings change", func(st map[string]any) bool {
		return st["connected"] == true && failoverOf(st)["mode"] == "primary"
	})

	// A rule takes the place of one that had a route: it does not inherit
	// the route (the app leaves "route" out when there is none). Nor does a
	// list left out of the body change.
	two := `{"rules":[{"kind":"domain","value":"a.example.org","action":"proxy","route":"hy2-main"},` +
		`{"kind":"domain","value":"b.example.org","action":"direct"}]}`
	if code, body := c.do("PUT", "/v1/settings", two, true); code != 200 {
		t.Fatalf("two rules: %d %v", code, body)
	}
	if code, body := c.do("PUT", "/v1/settings", `{"rules":[{"kind":"domain","value":"b.example.org","action":"direct"}]}`, true); code != 200 {
		t.Fatalf("one rule: %d %v", code, body)
	}
	if rules := svc.Settings().Rules; len(rules) != 1 || rules[0].Value != "b.example.org" || rules[0].Route != "" {
		t.Fatalf("the remaining rule took the route of the removed one: %+v", rules)
	}
	if code, body := c.do("PUT", "/v1/settings", `{"kill_switch":true}`, true); code != 200 || len(svc.Settings().Rules) != 1 {
		t.Fatalf("rules not sent, rules kept: %d %v %+v", code, body, svc.Settings().Rules)
	}
	c.waitFor("reconnected after the rule changes", func(st map[string]any) bool {
		return st["connected"] == true && failoverOf(st)["mode"] == "primary"
	})

	code, tr := c.do("GET", "/v1/traffic?since=0", "", true)
	events, _ := tr["events"].([]any)
	if code != 200 || len(events) == 0 {
		t.Fatalf("traffic must include route events: %d %v", code, tr)
	}
	if code, _ := c.do("GET", "/v1/traffic?since=x", "", true); code != http.StatusBadRequest {
		t.Fatalf("bad since must fail, got %d", code)
	}

	if code, mesh := c.do("GET", "/v1/devices", "", true); code != 200 || mesh["state"] != "stopped" {
		t.Fatalf("no mesh endpoint in the test config: %d %v", code, mesh)
	}
	if code, _ := c.do("POST", "/v1/devices/ping", `{"ip":"not-an-ip"}`, true); code != http.StatusBadRequest {
		t.Fatalf("invalid ping target must be rejected, got %d", code)
	}
	if code, st := c.do("GET", "/v1/rdp", "", true); code != 200 || st["allowed"] != false || st["builtin_open"] != true {
		t.Fatalf("rdp status: %d %v", code, st)
	}
	if code, st := c.do("POST", "/v1/rdp/allow", "", true); code != 200 || st["allowed"] != true {
		t.Fatalf("rdp allow: %d %v", code, st)
	}
	if code, st := c.do("POST", "/v1/rdp/allow?user=PC%5Cowner", "", true); code != 200 || st["user_allowed"] != true || st["user"] != `PC\owner` {
		t.Fatalf("rdp allow for an account: %d %v", code, st)
	}
	if code, st := c.do("POST", "/v1/rdp/close-builtin", "", true); code != 200 || st["builtin_open"] != false {
		t.Fatalf("rdp close builtin: %d %v", code, st)
	}

	if code, st := c.do("POST", "/v1/disconnect", "", true); code != 200 || st["connected"] != false {
		t.Fatalf("disconnect: %d %v", code, st)
	}

	// Settings survive a restart of the core.
	again, err := service.New(service.Options{StateDir: stateDir, Platform: configgen.Windows})
	if err != nil {
		t.Fatal(err)
	}
	if st := again.Status(); !st.Enrolled || len(again.Settings().Rules) != 1 {
		t.Fatalf("state not persisted: %+v %+v", st, again.Settings())
	}
}

// TestPanelErrorsCarryStableCodes keeps the codes the UI translates.
func TestPanelErrorsCarryStableCodes(t *testing.T) {
	fakePanel := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.Header.Get("X-Case") {
		case "rate":
			w.WriteHeader(http.StatusTooManyRequests)
		default:
			w.WriteHeader(http.StatusNotFound)
			_, _ = w.Write([]byte(`{"detail":"Enrollment code is invalid or expired"}`))
		}
	}))
	defer fakePanel.Close()
	svc, err := service.New(service.Options{StateDir: t.TempDir(), Platform: configgen.Windows, RDP: &fakeRDP{}})
	if err != nil {
		t.Fatal(err)
	}
	srv := httptest.NewServer(Handler(svc, token))
	defer srv.Close()
	c := client{t, srv.URL}

	code, body := c.do("POST", "/v1/enroll", `{"server":"`+fakePanel.URL+`","code":"ZZZZ-ZZZZ"}`, true)
	if code != http.StatusBadRequest || body["code"] != "invalid_code" {
		t.Fatalf("wrong code: %d %v", code, body)
	}
	code, body = c.do("POST", "/v1/enroll", `{"server":"`+fakePanel.URL+`/","code":"ZZZZ-ZZZZ","via":["203.0.113.7:443"]}`, true)
	if code != http.StatusBadRequest || body["code"] != "invalid_code" {
		t.Fatalf("a link's via addresses are taken: %d %v", code, body)
	}
	code, body = c.do("POST", "/v1/enroll", `{"server":"http://127.0.0.1:1","code":"ZZZZ-ZZZZ"}`, true)
	if code != http.StatusServiceUnavailable || body["code"] != "panel_unavailable" {
		t.Fatalf("unreachable panel: %d %v", code, body)
	}
	// The request is checked before anything goes out.
	for _, tc := range []struct{ body, code string }{
		{`{"code":"ZZZZ-ZZZZ"}`, "server_required"},
		{`{"server":"  ","code":"ZZZZ-ZZZZ"}`, "server_required"},
		{`{"server":"http://relay.example.com","code":"ZZZZ-ZZZZ"}`, "invalid_server"},
		{`{"server":"relay.example.com/path","code":"ZZZZ-ZZZZ"}`, "invalid_server"},
		{`{"server":"relay.example.com"}`, "code_required"},
		{`{"server":"relay.example.com","code":"  "}`, "code_required"},
		{`{"server":"relay.example.com","code":"ZZZZ-ZZZZ","via":["203.0.113.7"]}`, "invalid_via"},
		{`{"server":"relay.example.com","code":"ZZZZ-ZZZZ","via":["https://ingress.example.net"]}`, "invalid_via"},
		{`{"server":"relay.example.com","code":"ZZZZ-ZZZZ","via":["192.0.2.1:443","192.0.2.2:443","192.0.2.3:443","192.0.2.4:443",` +
			`"192.0.2.5:443","192.0.2.6:443","192.0.2.7:443","192.0.2.8:443","192.0.2.9:443"]}`, "invalid_via"},
	} {
		if code, body := c.do("POST", "/v1/enroll", tc.body, true); code != http.StatusBadRequest || body["code"] != tc.code {
			t.Errorf("%s: %d %v, want 400 %s", tc.body, code, body, tc.code)
		}
	}
	// The old field is gone: there is no default panel to fall back on.
	if code, _ := c.do("POST", "/v1/enroll", `{"panel":"","code":"ZZZZ-ZZZZ"}`, true); code != http.StatusBadRequest {
		t.Fatalf("an unknown field must be refused: %d", code)
	}
	if code, body = c.do("POST", "/v1/config/refresh", "", true); code == http.StatusOK {
		t.Fatalf("refresh without enrollment must fail: %d %v", code, body)
	}
}

// offlineMesh keeps the private network out of the API test: no real Headscale.
func offlineMesh(configgen.Input) ([]byte, error) {
	return json.Marshal(map[string]any{
		"log":       map[string]any{"level": "error"},
		"outbounds": []any{map[string]any{"type": "direct", "tag": "direct"}},
	})
}

// A slow start (an adapter Windows is still releasing, a retry) does not
// hold the app's request: connect answers at once with "connecting", and
// Off pressed meanwhile wins once that start ends.
func TestSlowConnectCanBeTurnedOff(t *testing.T) {
	probe := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { w.WriteHeader(http.StatusNoContent) }))
	defer probe.Close()
	build := testBuild(t)
	slow := func(in configgen.Input) ([]byte, error) {
		time.Sleep(800 * time.Millisecond)
		return build(in)
	}
	svc, err := service.New(service.Options{
		StateDir: t.TempDir(), Platform: configgen.Windows, Build: slow, BuildMesh: offlineMesh,
		Policy: failover.DefaultPolicy(), ProbeTargets: []string{probe.URL}, RDP: &fakeRDP{},
	})
	if err != nil {
		t.Fatal(err)
	}
	old := connectWait
	connectWait = 100 * time.Millisecond
	defer func() { connectWait = old }()
	srv := httptest.NewServer(Handler(svc, token))
	defer srv.Close()
	defer svc.Disconnect()
	c := client{t, srv.URL}
	if code, _ := c.do("POST", "/v1/import", `{"config": `+serverConfig+`}`, true); code != 200 {
		t.Fatalf("import: %d", code)
	}

	start := time.Now()
	code, st := c.do("POST", "/v1/connect", "", true)
	if code != 200 || time.Since(start) > 600*time.Millisecond {
		t.Fatalf("connect must answer before the slow start ends: %d in %s", code, time.Since(start))
	}
	if st["wanted"] != true || st["connected"] == true {
		t.Fatalf("connecting: %v", st)
	}
	if code, _ := c.do("POST", "/v1/disconnect", "", true); code != 200 {
		t.Fatalf("disconnect: %d", code)
	}
	time.Sleep(time.Second) // the slow start has ended by now
	if _, st := c.do("GET", "/v1/status", "", true); st["wanted"] != false || st["connected"] != false {
		t.Fatalf("Off pressed during the start wins: %v", st)
	}
}

// The failures of adding own routes carry the codes the UI translates, and
// a route is shared as its link with a QR code.
func TestOwnRoutesCodesAndSharing(t *testing.T) {
	svc, err := service.New(service.Options{StateDir: t.TempDir(), Platform: configgen.Windows, RDP: &fakeRDP{}})
	if err != nil {
		t.Fatal(err)
	}
	srv := httptest.NewServer(Handler(svc, token))
	defer srv.Close()
	c := client{t, srv.URL}
	add := func(input string) (int, map[string]any) {
		body, _ := json.Marshal(map[string]string{"input": input})
		return c.do("POST", "/v1/routes/custom", string(body), true)
	}

	if code, body := add("what is this"); code != http.StatusBadRequest || body["code"] != "routes_unrecognized" {
		t.Fatalf("nothing recognised: %d %v", code, body)
	}
	chained := `{"outbounds": [{"type": "trojan", "tag": "Chained", "server": "example.org", "server_port": 443,
		"password": "p", "detour": "warp", "tls": {"enabled": true}}]}`
	if code, body := add(chained); code != http.StatusBadRequest || body["code"] != "route_invalid" ||
		!strings.Contains(body["error"].(string), "detour") {
		t.Fatalf("an unsafe field: %d %v", code, body)
	}
	const link = "trojan://pass@example.com:443?sni=example.com#Spare"
	config := `{"outbounds": [{"type": "hysteria2", "tag": "Hy2", "server": "hy.example.com", "server_port": 8443,
		"password": "secret", "tls": {"enabled": true, "server_name": "hy.example.com"}}, {"type": "direct", "tag": "direct"}]}`
	if code, body := add(link + "\n\n"); code != http.StatusOK || body["added"] != 1.0 {
		t.Fatalf("a link: %d %v", code, body)
	}
	if code, body := add(config); code != http.StatusOK || body["added"] != 1.0 {
		t.Fatalf("a sing-box config: %d %v", code, body)
	}

	ids := map[string]string{}
	for _, r := range svc.Settings().ExtraRoutes {
		ids[r.Label] = r.ID
	}
	code, shared := c.do("POST", "/v1/routes/share", `{"id": "`+ids["Spare"]+`"}`, true)
	if code != http.StatusOK || shared["link"] != link || shared["label"] != "Spare" {
		t.Fatalf("share a link route: %d %v", code, shared)
	}
	if rows, _ := shared["qr"].([]any); len(rows) < 21 || len(rows[0].(string)) != len(rows) {
		t.Fatalf("the QR code is a square of modules: %v", shared["qr"])
	}
	code, shared = c.do("POST", "/v1/routes/share", `{"id": "`+ids["Hy2"]+`"}`, true)
	if text, _ := shared["link"].(string); code != http.StatusOK || !strings.HasPrefix(text, "hysteria2://secret@hy.example.com:8443") {
		t.Fatalf("share a config route: %d %v", code, shared)
	}
	if code, _ := c.do("POST", "/v1/routes/share", `{"id": "u-0000000000"}`, true); code != http.StatusNotFound {
		t.Fatalf("an unknown route: %d", code)
	}
	if code, _ := c.do("POST", "/v1/routes/share", `{"id": "`+ids["Spare"]+`"}`, false); code != http.StatusUnauthorized {
		t.Fatalf("the link is a secret: no token, no link (%d)", code)
	}

	// The settings list the own routes without their secrets: those are
	// given out by /v1/routes/share only.
	code, settings := c.do("GET", "/v1/settings", "", true)
	listed, _ := settings["extra_routes"].([]any)
	if code != http.StatusOK || len(listed) != 2 {
		t.Fatalf("settings: %d %v", code, settings)
	}
	for _, item := range listed {
		route := item.(map[string]any)
		if route["id"] == "" || route["label"] == "" || route["link"] != nil || route["outbound"] != nil {
			t.Fatalf("a route in the settings: %v", route)
		}
	}
	if raw, _ := json.Marshal(settings); strings.Contains(string(raw), "secret") || strings.Contains(string(raw), "pass@") {
		t.Fatalf("a password in the settings: %s", raw)
	}

	// Own routes have one way in, where each is checked: the settings
	// endpoint neither adds nor removes them, whatever it is sent.
	for _, body := range []string{
		`{"extra_routes": []}`,
		`{"extra_routes": [{"id": "u-00000000aa", "label": "In by the back door", "link": "tuic://not-a-uuid:p@example.com:443"}]}`,
		`{"subscriptions": [{"url": "https://sub.example.com/x"}], "kill_switch": false}`,
	} {
		if code, answer := c.do("PUT", "/v1/settings", body, true); code != http.StatusOK {
			t.Fatalf("%s: %d %v", body, code, answer)
		}
	}
	after := svc.Settings()
	if len(after.ExtraRoutes) != 2 || after.ExtraRoutes[0].Link != link || len(after.Subscriptions) != 0 || after.KillSwitch {
		t.Fatalf("after the settings were written: %+v", after)
	}
}

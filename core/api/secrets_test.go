package api

import (
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"testing"

	"github.com/ProAnima/nearspan/core/access"
	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/service"
)

// What is secret in the own routes and subscriptions of the tests below.
const (
	secretUUID     = "11111111-2222-4333-8444-555555555555"
	secretPassword = "proxy-pass-7Q"
	secretToken    = "SUBTOKEN-41c7"
	// Nothing listens there: a refresh fails at once, and its error is told.
	subscriptionURL = "https://127.0.0.1:1/sub/" + secretToken
)

// ordinaryCalls are the calls a user who is not an administrator may make,
// in the order the test makes them. {id} is an own route's id, {sub} the
// subscription's.
var ordinaryCalls = []struct{ pattern, body string }{
	{"GET /v1/status", ""},
	{"GET /v1/settings", ""},
	{"PUT /v1/settings", `{"kill_switch": false}`},
	{"POST /v1/routes/groups/by-country", ""},
	{"PUT /v1/routes/group", `{"group": ""}`},
	{"PUT /v1/routes/pin", `{"route": "{id}"}`},
	{"DELETE /v1/routes/pin", ""},
	{"GET /v1/traffic", ""},
	{"GET /v1/devices", ""},
	{"GET /v1/enrollment", ""},
	{"PUT /v1/mode", `{"mode": "rules"}`},
	{"POST /v1/routes/known", `{"input": "vless://x"}`},
	{"PUT /v1/routes/custom/{id}", `{"services": true, "direct": false}`},
	{"PUT /v1/routes/custom/{id}/proxy", `{"type": "socks5", "host": "198.51.100.9", "port": 1080}`},
	{"POST /v1/subscriptions/refresh", ""},
	{"GET /v1/settings", ""},
	{"GET /v1/rule-sets", ""},
	{"GET /v1/rule-sets/{id}", ""},
	{"POST /v1/rule-sets", `{"name": "Mine", "action": "direct", "domains": ["example.com"]}`},
	{"PUT /v1/rule-sets/{id}", `{"name": "Mine", "action": "direct", "domains": ["example.com"]}`},
	{"DELETE /v1/rule-sets/{id}", ""},
	{"POST /v1/rule-sets/copy", `{"id": "none"}`},
	{"POST /v1/rule-sets/import", `{"sets": [], "dry_run": true}`},
	{"GET /v1/update", ""},
	{"GET /v1/debug/log", ""},
	{"DELETE /v1/routes/custom/{id}", ""},
	{"POST /v1/subscriptions/remove", `{"id": "{sub}"}`},
}

// notCalled are the ordinary calls the test leaves out: they start the VPN,
// reach the network or the system, or wait long. None may answer with
// settings that did not go through settingsView.
var notCalled = map[string]string{
	"POST /v1/connect":          "starts the VPN; answers with the status",
	"POST /v1/disconnect":       "acts on the VPN; answers with the status",
	"POST /v1/network-changed":  "acts on the network; no settings in the answer",
	"POST /v1/relay/leave":      "talks to the relay; answers with the status",
	"GET /v1/devices/peer":      "asks another device",
	"POST /v1/devices/ping":     "asks another device",
	"GET /v1/rdp":               "reads the system's Remote Desktop",
	"POST /v1/enroll":           "talks to the relay",
	"POST /v1/config/refresh":   "talks to the relay",
	"POST /v1/routes/custom":    "the test adds its routes with it and checks the answers",
	"PUT /v1/wifi":              "reports the device's Wi-Fi",
	"POST /v1/routes/speedtest": "measures over the network; answers with ids and times",
	"POST /v1/routes/exit":      "goes out through the route; answers with an address",
	"POST /v1/update/check":     "asks the Hub",
	"POST /v1/update/install":   "installs a release",
	"GET /v1/debug/stacks":      "goroutine stacks",
}

// No call open to an ordinary user of the computer answers with an own
// route's link, its outbound, a proxy's password or a subscription's URL,
// also not in an error: those are given out by POST /v1/routes/share, to
// administrators (sec-auth-object). A new call
// without admin(...) fails the test until it is put in one of the lists.
func TestOrdinaryCallsHideSecrets(t *testing.T) {
	source, err := os.ReadFile("api.go")
	if err != nil {
		t.Fatal(err)
	}
	listed := map[string]bool{}
	for _, c := range ordinaryCalls {
		listed[c.pattern] = true
	}
	for _, m := range regexp.MustCompile(`mux\.HandleFunc\("([^"]+)", (admin\()?`).FindAllStringSubmatch(string(source), -1) {
		if m[2] == "" && !listed[m[1]] && notCalled[m[1]] == "" {
			t.Errorf("%s is open to every user and in neither list of this test", m[1])
		}
	}

	// A subscription as a version before this rule stored it, with its URL in
	// the error too, and a route it brought.
	dir := t.TempDir()
	stored, err := json.Marshal(contract.LocalSettings{
		Subscriptions: []contract.Subscription{{URL: subscriptionURL, UpdatedAt: 1795000000,
			Error: `subscription unreachable: Get "` + subscriptionURL + `": dial tcp 127.0.0.1:1: connection refused`}},
		ExtraRoutes: []contract.ExtraRoute{{ID: "s-00000000aa", Label: "From the subscription", Source: subscriptionURL,
			Link: "trojan://" + secretPassword + "@203.0.113.8:443?sni=example.com"}},
	})
	if err == nil {
		err = os.WriteFile(filepath.Join(dir, "local-settings.json"), stored, 0o600)
	}
	if err != nil {
		t.Fatal(err)
	}
	svc, err := service.New(service.Options{StateDir: dir, Platform: configgen.Windows, RDP: &fakeRDP{}})
	if err != nil {
		t.Fatal(err)
	}
	srv := httptest.NewServer(HandlerFor(svc, users{"user-token": access.Caller{SID: "S-1-5-21-1-2-3-1001", Name: `PC\anna`}}))
	defer srv.Close()
	fill := strings.NewReplacer("{sub}", service.SubscriptionID(subscriptionURL))
	call := func(pattern, id, body string) int {
		t.Helper()
		method, path, _ := strings.Cut(pattern, " ")
		req, _ := http.NewRequest(method, srv.URL+strings.ReplaceAll(path, "{id}", id),
			strings.NewReader(fill.Replace(strings.ReplaceAll(body, "{id}", id))))
		req.Header.Set("Authorization", "Bearer user-token")
		resp, err := http.DefaultClient.Do(req)
		if err != nil {
			t.Fatal(err)
		}
		defer resp.Body.Close()
		out, _ := io.ReadAll(resp.Body)
		for _, secret := range []string{secretUUID, secretPassword, secretToken, `"link"`, `"outbound"`} {
			if strings.Contains(string(out), secret) {
				t.Errorf("a user: %s answers with %s", pattern, secret)
			}
		}
		return resp.StatusCode
	}
	for _, body := range []string{
		`{"input": "vless://` + secretUUID + `@203.0.113.7:443?encryption=none&security=tls&sni=example.com&type=tcp#Home"}`,
		`{"proxy": {"type": "socks5", "host": "198.51.100.9", "port": 1080, "username": "anna", "password": "` + secretPassword + `", "name": "Proxy"}}`,
	} {
		if code := call("POST /v1/routes/custom", "", body); code != http.StatusOK {
			t.Fatalf("adding a route: %d", code)
		}
	}
	routes := svc.Settings().ExtraRoutes
	if len(routes) != 3 || routes[0].Source != subscriptionURL || !strings.Contains(routes[1].Link, secretUUID) {
		t.Fatalf("the core does not keep the routes with their links: %d", len(routes))
	}
	for _, c := range ordinaryCalls {
		code := call(c.pattern, routes[2].ID, c.body)
		// These must work for the test to mean something.
		if (c.pattern == "POST /v1/routes/groups/by-country" || c.pattern == "POST /v1/subscriptions/remove") && code != http.StatusOK {
			t.Errorf("%s: %d; the test needs its answer", c.pattern, code)
		}
	}
	if left := svc.Settings(); len(left.Subscriptions) != 0 || len(left.ExtraRoutes) != 1 {
		t.Errorf("a subscription removed by its id: %d subscriptions, %d routes left", len(left.Subscriptions), len(left.ExtraRoutes))
	}
}

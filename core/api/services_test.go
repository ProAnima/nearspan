package api

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/service"
)

// A bought proxy over the API, with the real config generator behind it:
// added as a route for chosen services, given an own set and a rule,
// taken off them again, moved in and out of the ladder.
func TestServiceRoutesOverTheAPI(t *testing.T) {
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
	list := func(st map[string]any, key string) []map[string]any {
		var out []map[string]any
		items, _ := st[key].([]any)
		for _, item := range items {
			out = append(out, item.(map[string]any))
		}
		return out
	}
	status := func() map[string]any {
		_, st := c.do("GET", "/v1/status", "", true)
		return st
	}
	code, created := c.do("POST", "/v1/rule-sets", `{"name": "Services", "action": "proxy", "domains": ["example.com"]}`, true)
	setID, _ := created["rule_set"].(map[string]any)["id"].(string)
	if code != http.StatusOK || setID == "" {
		t.Fatalf("an own set: %d %v", code, created)
	}
	ownSet := func() map[string]any {
		for _, s := range list(status(), "rule_sets") {
			if s["id"] == setID {
				return s
			}
		}
		t.Fatal("the own set is in every status")
		return nil
	}

	if code, body := add("trojan://pass@example.com:443?sni=example.com#Own"); code != http.StatusOK || body["services"] != 0.0 {
		t.Fatalf("a VPN link is an ordinary route: %d %v", code, body)
	}
	code, body := add("gate.example.net:7000:user:secret")
	if code != http.StatusOK || body["added"] != 1.0 || body["services"] != 1.0 {
		t.Fatalf("a proxy, as its seller writes it: %d %v", code, body)
	}
	st := status()
	if len(list(st, "routes")) != 1 || len(list(st, "service_routes")) != 1 {
		t.Fatalf("one route in the ladder, the proxy beside it: %v", st)
	}
	proxy := list(st, "service_routes")[0]
	id, _ := proxy["id"].(string)
	if proxy["protocol"] != "http" || proxy["through_vpn"] != true {
		t.Fatalf("the proxy: %v", proxy)
	}
	_, settings := c.do("GET", "/v1/settings", "", true)
	for _, r := range list(settings, "extra_routes") {
		if r["link"] != "" && r["link"] != nil {
			t.Fatalf("the settings never hold a route's secret: %v", r)
		}
		if r["id"] == id && r["services"] != true {
			t.Fatalf("the settings say what the route is for: %v", r)
		}
	}

	// The settings a caller holds are its own: decoding a request must not
	// write into the running ones (the VPN would not see them change).
	before := svc.Settings()
	bind := `{"rule_sets": {"` + setID + `": true, "media": false}, "rule_set_routes": {"` + setID + `": "` + id + `"},
		"rules": [{"kind": "domain", "value": "ai.example.com", "action": "proxy", "route": "` + id + `"}]}`
	if code, body := c.do("PUT", "/v1/settings", bind, true); code != http.StatusOK {
		t.Fatalf("bind the set and a rule: %d %v", code, body)
	}
	if _, touched := before.RuleSets["media"]; touched || len(before.RuleSetRoutes) != 0 {
		t.Fatalf("a request was decoded into settings read earlier: %v %v", before.RuleSets, before.RuleSetRoutes)
	}
	if g := ownSet(); g["enabled"] != true || g["route"] != id || g["source"] != "own" {
		t.Fatalf("the own set goes through the proxy: %v", g)
	}
	if code, body := c.do("PUT", "/v1/settings", `{"rules": [{"kind": "domain", "value": "x.com", "action": "direct", "route": "`+id+`"}]}`, true); code != http.StatusBadRequest {
		t.Fatalf("a direct rule cannot name a route: %d %v", code, body)
	}
	if code, _ := c.do("PUT", "/v1/settings", `{"rule_set_routes": {"`+setID+`": ""}}`, true); code != http.StatusOK {
		t.Fatalf("take the set off its route: %d", code)
	}
	if g := ownSet(); g["enabled"] != true || g["route"] != nil {
		t.Fatalf("still on, through the VPN's own route: %v", g)
	}

	use := func(route, body string) (int, map[string]any) {
		return c.do("PUT", "/v1/routes/custom/"+route, body, true)
	}
	if code, st := use(id, `{"services": true, "direct": true}`); code != http.StatusOK ||
		list(st, "service_routes")[0]["through_vpn"] == true {
		t.Fatalf("reached directly: %d %v", code, st)
	}
	own, _ := list(status(), "routes")[0]["id"].(string)
	if code, body := use(own, `{"services": true}`); code != http.StatusBadRequest || body["code"] != "last_route" {
		t.Fatalf("the only route of the ladder stays in it: %d %v", code, body)
	}
	if code, st := use(id, `{"services": false}`); code != http.StatusOK || len(list(st, "routes")) != 2 ||
		len(list(st, "service_routes")) != 0 {
		t.Fatalf("back in the ladder: %d %v", code, st)
	}
	if code, _ := use("u-0000000000", `{"services": true}`); code != http.StatusBadRequest {
		t.Fatalf("an unknown route: %d", code)
	}

	if code, body := c.do("POST", "/v1/routes/exit", `{"id": "`+id+`"}`, true); code != http.StatusBadGateway || body["code"] != "vpn_off" {
		t.Fatalf("the exit is asked through the running VPN: %d %v", code, body)
	}
	if code, _ := c.do("POST", "/v1/routes/exit", `{"id": "`+id+`"}`, false); code != http.StatusUnauthorized {
		t.Fatalf("no token, no answer: %d", code)
	}
}

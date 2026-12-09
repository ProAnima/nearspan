package api

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/service"
)

// A proxy by its fields over the API, on a device with no relay: added for
// all traffic, listed with the fields of its form and never its password,
// edited in place, and refused with the codes the UI translates.
func TestProxyByFieldsOverTheAPI(t *testing.T) {
	svc, err := service.New(service.Options{StateDir: t.TempDir(), Platform: configgen.Windows, RDP: &fakeRDP{}})
	if err != nil {
		t.Fatal(err)
	}
	srv := httptest.NewServer(Handler(svc, token))
	defer srv.Close()
	c := client{t, srv.URL}
	// Made up, with every character that breaks a URL or a seller's line.
	const login, password = "buyer-17", `p@ss:w/ord "#%&?' ё`
	send := func(method, path string, proxy map[string]any, wrapped bool) (int, map[string]any) {
		var payload any = proxy
		if wrapped {
			payload = map[string]any{"proxy": proxy}
		}
		body, _ := json.Marshal(payload)
		return c.do(method, path, string(body), true)
	}
	add := func(proxy map[string]any) (int, map[string]any) {
		return send("POST", "/v1/routes/custom", proxy, true)
	}
	edit := func(id string, proxy map[string]any) (int, map[string]any) {
		return send("PUT", "/v1/routes/custom/"+id+"/proxy", proxy, false)
	}
	routes := func(st map[string]any, key string) []map[string]any {
		var out []map[string]any
		items, _ := st[key].([]any)
		for _, item := range items {
			out = append(out, item.(map[string]any))
		}
		return out
	}
	settings := func() ([]map[string]any, string) {
		code, body := c.do("GET", "/v1/settings", "", true)
		if code != http.StatusOK {
			t.Fatalf("settings: %d", code)
		}
		raw, _ := json.Marshal(body)
		return routes(body, "extra_routes"), string(raw)
	}
	leaks := func(text string) bool { return strings.Contains(text, "p@ss") || strings.Contains(text, "w/ord") }

	bought := map[string]any{"type": "http", "host": "gate.example.net", "port": 7000, "username": login, "password": password, "name": "Bought"}
	forServices := map[string]any{"type": "http", "host": "gate.example.net", "port": 7000, "services": true}
	if code, body := add(forServices); code != http.StatusBadRequest || body["code"] != "last_route" {
		t.Fatalf("with no other route a proxy cannot be kept for services: %d %v", code, body["code"])
	}
	code, body := add(bought)
	if code != http.StatusOK || body["added"] != 1.0 || body["services"] != 0.0 || len(body["service_ids"].([]any)) != 0 {
		t.Fatalf("a proxy for all traffic: %d added %v, for services %v", code, body["added"], body["services"])
	}
	st, _ := body["status"].(map[string]any)
	ladder := routes(st, "routes")
	if len(ladder) != 1 || ladder[0]["label"] != "Bought" || ladder[0]["protocol"] != "http" || ladder[0]["tcp_only"] != true ||
		st["can_connect"] != true {
		t.Fatalf("the only route of the device, TCP-only: %v", ladder)
	}
	id, _ := ladder[0]["id"].(string)
	if raw, _ := json.Marshal(body); leaks(string(raw)) {
		t.Fatal("the answer to an add holds the password")
	}

	code, body = add(map[string]any{"type": "https", "host": "198.51.100.7", "port": 8443, "username": login, "password": password, "services": true})
	ids, _ := body["service_ids"].([]any)
	if code != http.StatusOK || body["services"] != 1.0 || len(ids) != 1 {
		t.Fatalf("a second proxy, for chosen services: %d %v", code, body["service_ids"])
	}
	second, _ := ids[0].(string)

	listed, raw := settings()
	if len(listed) != 2 || leaks(raw) {
		t.Fatalf("the settings list both proxies and no password (%d routes)", len(listed))
	}
	for _, r := range listed {
		if r["link"] != nil || r["outbound"] != nil {
			t.Fatalf("a route in the settings comes without its link and outbound: %v", r["id"])
		}
	}
	form, _ := listed[0]["proxy"].(map[string]any)
	if listed[0]["id"] != id || len(form) != 5 || form["type"] != "http" || form["host"] != "gate.example.net" || form["port"] != 7000.0 ||
		form["username"] != login || form["has_password"] != true {
		t.Fatalf("the fields of the form: type %v, host %v, port %v, has a password %v", form["type"], form["host"], form["port"], form["has_password"])
	}
	if form, _ := listed[1]["proxy"].(map[string]any); form["type"] != "https" || listed[1]["services"] != true {
		t.Fatalf("the second proxy: %v, for services %v", form["type"], listed[1]["services"])
	}
	_, status := c.do("GET", "/v1/status", "", true)
	if raw, _ := json.Marshal(status); leaks(string(raw)) {
		t.Fatal("the status holds the password")
	}

	// Edited in place: the same id. Moved to another type, address and port,
	// the stored password is not sent to what may be another server: an
	// empty password field is refused, in words the form can show.
	moved := map[string]any{"type": "https", "host": "gate2.example.net", "port": 7443, "username": "buyer-18", "name": "Moving"}
	if code, body := edit(id, moved); code != http.StatusBadRequest || body["code"] != "route_invalid" ||
		!strings.Contains(body["error"].(string), "password") {
		t.Fatalf("a move with the password left empty: %d %v", code, body["code"])
	}
	moved["password"] = password
	if code, body := edit(id, moved); code != http.StatusOK {
		t.Fatalf("a move: %d %v", code, body["code"])
	}
	// On the same server the password is kept when it is not sent.
	code, body = edit(id, map[string]any{"type": "https", "host": "gate2.example.net", "port": 7443, "username": "buyer-18", "name": "Moved"})
	if code != http.StatusOK {
		t.Fatalf("an edit: %d %v", code, body["code"])
	}
	if got := routes(body, "routes"); len(got) != 1 || got[0]["id"] != id || got[0]["label"] != "Moved" {
		t.Fatalf("the status after the edit: %v", got)
	}
	listed, raw = settings()
	form, _ = listed[0]["proxy"].(map[string]any)
	if listed[0]["id"] != id || form["type"] != "https" || form["host"] != "gate2.example.net" || form["port"] != 7443.0 ||
		form["username"] != "buyer-18" || form["has_password"] != true || leaks(raw) {
		t.Fatalf("the edited proxy: type %v, host %v, port %v", form["type"], form["host"], form["port"])
	}
	// The share endpoint is the one place a password leaves by: asked for,
	// with the token.
	code, shared := c.do("POST", "/v1/routes/share", `{"id": "`+id+`"}`, true)
	link, _ := shared["link"].(string)
	if code != http.StatusOK || !strings.HasPrefix(link, "https://buyer-18:") || !strings.HasSuffix(link, "@gate2.example.net:7443#Moved") {
		t.Fatalf("the share link of the edited proxy: %d", code)
	}
	again, err := svc.Share(id, "")
	if err != nil || again.Link != link {
		t.Fatal("the share link is the stored proxy")
	}

	// Refusals, by their codes; none repeats the password.
	if _, err := svc.AddRoutes(t.Context(), "trojan://pass@example.com:443?sni=example.com#Own"); err != nil {
		t.Fatal(err)
	}
	own := svc.Settings().ExtraRoutes[2].ID
	for name, c := range map[string]struct {
		id     string
		proxy  map[string]any
		status int
		code   string
	}{
		"an unknown route":   {"u-0000000000", bought, http.StatusNotFound, "route_not_found"},
		"not a proxy":        {own, bought, http.StatusBadRequest, "not_proxy"},
		"no port":            {id, map[string]any{"type": "http", "host": "gate.example.net", "username": login, "password": password}, http.StatusBadRequest, "route_invalid"},
		"a URL for the host": {second, map[string]any{"type": "http", "host": "http://gate.example.net:80/", "port": 80, "username": login, "password": password}, http.StatusBadRequest, "route_invalid"},
	} {
		code, body := edit(c.id, c.proxy)
		text, _ := body["error"].(string)
		if code != c.status || body["code"] != c.code || text == "" || leaks(text) {
			t.Fatalf("%s: %d %v", name, code, body["code"])
		}
	}
	if code, body := add(map[string]any{"type": "socks4", "host": "gate.example.net", "port": 1080, "username": login, "password": password}); code != http.StatusBadRequest || body["code"] != "route_invalid" || leaks(body["error"].(string)) {
		t.Fatalf("an unknown type: %d %v", code, body["code"])
	}
	if code, _ := c.do("POST", "/v1/routes/custom", `{"proxy": {"type": "http", "host": "gate.example.net", "port": 80, "link": "x"}}`, true); code != http.StatusBadRequest {
		t.Fatalf("a field the form does not have: %d", code)
	}
	if code, _ := c.do("PUT", "/v1/routes/custom/"+id+"/proxy", `{"type": "http", "host": "gate.example.net", "port": 80}`, false); code != http.StatusUnauthorized {
		t.Fatalf("no token, no edit: %d", code)
	}
	if listed, _ := settings(); len(listed) != 3 || listed[0]["id"] != id || listed[2]["proxy"] != nil {
		t.Fatalf("refused requests change nothing; a route that is not a proxy has no form: %d routes", len(listed))
	}

	// A message that names nothing readable says what is read.
	code, body = c.do("POST", "/v1/routes/custom", `{"input": "what is this"}`, true)
	if text, _ := body["error"].(string); code != http.StatusBadRequest || body["code"] != "routes_unrecognized" ||
		!strings.Contains(text, "socks5://") || !strings.Contains(text, "host:port:login:password") {
		t.Fatalf("nothing recognised: %d %v", code, body)
	}
}

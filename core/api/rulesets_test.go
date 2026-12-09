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

func ruleSetsServer(t *testing.T) (client, *service.Service) {
	t.Helper()
	svc, err := service.New(service.Options{StateDir: t.TempDir(), Platform: configgen.Windows, RDP: &fakeRDP{}})
	if err != nil {
		t.Fatal(err)
	}
	srv := httptest.NewServer(Handler(svc, token))
	t.Cleanup(srv.Close)
	return client{t, srv.URL}, svc
}

// Every rule set route wants the token, like the rest of the API.
func TestRuleSetRoutesNeedTheToken(t *testing.T) {
	c, svc := ruleSetsServer(t)
	for _, route := range []struct{ method, path, body string }{
		{"GET", "/v1/rule-sets", ""},
		{"POST", "/v1/rule-sets", `{"name": "A", "action": "direct", "domains": ["example.com"]}`},
		{"POST", "/v1/rule-sets/copy", `{"id": "media"}`},
		{"POST", "/v1/rule-sets/import", `{"sets": []}`},
		{"GET", "/v1/rule-sets/own.a", ""},
		{"PUT", "/v1/rule-sets/own.a", `{"name": "A", "action": "direct", "domains": ["example.com"]}`},
		{"DELETE", "/v1/rule-sets/own.a", ""},
	} {
		if code, _ := c.do(route.method, route.path, route.body, false); code != http.StatusUnauthorized {
			t.Errorf("%s %s without the token: %d", route.method, route.path, code)
		}
	}
	if len(svc.OwnRuleSets()) != 0 {
		t.Fatal("nothing was stored")
	}
}

func TestRuleSetsOverTheAPI(t *testing.T) {
	c, svc := ruleSetsServer(t)
	code, body := c.do("POST", "/v1/rule-sets",
		`{"name": "Work", "action": "proxy", "domains": ["https://Example.com/a", "*.example.org"], "ips": ["192.0.2.1"]}`, true)
	set, _ := body["rule_set"].(map[string]any)
	id, _ := set["id"].(string)
	if code != http.StatusOK || !strings.HasPrefix(id, "own.work-") || body["status"] == nil {
		t.Fatalf("create: %d %v", code, body)
	}
	if code, body := c.do("GET", "/v1/rule-sets/"+id, "", true); code != http.StatusOK || body["name"] != "Work" ||
		len(body["domains"].([]any)) != 2 || body["ips"].([]any)[0] != "192.0.2.1/32" {
		t.Fatalf("one set with its entries: %d %v", code, body)
	}
	_, st := c.do("GET", "/v1/status", "", true)
	sets := st["rule_sets"].([]any)
	info := sets[0].(map[string]any)
	if len(sets) != 1 || info["id"] != id || info["source"] != "own" || info["count"] != 3.0 || info["domains"] != nil {
		t.Fatalf("the status lists the set without its entries: %v", sets)
	}

	for _, c2 := range []struct{ body, code, entry string }{
		{`{"name": "", "action": "direct", "domains": ["example.com"]}`, "set_name", ""},
		{`{"name": "A", "action": "allow", "domains": ["example.com"]}`, "set_action", ""},
		{`{"name": "A", "action": "direct"}`, "set_empty", ""},
		{`{"name": "A", "action": "direct", "domains": ["example.com", "bad domain"]}`, "set_domain", "bad domain"},
		{`{"name": "A", "action": "direct", "ips": ["192.0.2.999"]}`, "set_ip", "192.0.2.999"},
	} {
		code, body := c.do("POST", "/v1/rule-sets", c2.body, true)
		if code != http.StatusBadRequest || body["code"] != c2.code || (c2.entry != "" && body["entry"] != c2.entry) {
			t.Errorf("%s: %d %v", c2.body, code, body)
		}
	}
	if code, _ := c.do("POST", "/v1/rule-sets", `{"name": "A", "action": "direct", "domains": ["example.com"], "id": "own.x"}`, true); code != http.StatusBadRequest {
		t.Fatalf("the core gives the id, the caller does not: %d", code)
	}

	code, body = c.do("PUT", "/v1/rule-sets/"+id, `{"name": "Work 2", "action": "block", "domains": ["example.net"]}`, true)
	if code != http.StatusOK || body["rule_set"].(map[string]any)["id"] != id {
		t.Fatalf("update: %d %v", code, body)
	}
	if code, body := c.do("PUT", "/v1/rule-sets/own.missing", `{"name": "A", "action": "block", "domains": ["example.net"]}`, true); code != http.StatusNotFound || body["code"] != "set_not_found" {
		t.Fatalf("update of a missing set: %d %v", code, body)
	}

	// The settings neither show own sets nor take them.
	_, settings := c.do("GET", "/v1/settings", "", true)
	if _, has := settings["own_rule_sets"]; has {
		t.Fatalf("the settings leave the sets out: %v", settings)
	}
	injected := `{"own_rule_sets": [{"id": "own.sneaky", "name": "X", "action": "direct", "domains": ["example.com"]}],
		"rule_sets": {"` + id + `": false}}`
	if code, _ := c.do("PUT", "/v1/settings", injected, true); code != http.StatusOK {
		t.Fatalf("settings: %d", code)
	}
	if own := svc.OwnRuleSets(); len(own) != 1 || own[0].ID != id || svc.Settings().RuleSets[id] {
		t.Fatalf("sets change only through their own routes; the switch is a setting: %+v", own)
	}

	// Import: a dry run first, then for real.
	file := func(name, id, domain string) map[string]any {
		return map[string]any{"file": name, "set": map[string]any{"schema": "nearspan.rule-set/v1", "id": id,
			"name": name, "action": "direct", "domains": []string{domain}, "ips": []string{}}}
	}
	imp, _ := json.Marshal(map[string]any{"dry_run": true, "sets": []any{
		file("Work again", id, "example.org"), file("New", "", "example.com"),
		map[string]any{"file": "old.json", "set": map[string]any{"schema": "other/v1", "name": "X", "action": "direct",
			"domains": []string{"example.com"}}},
	}})
	code, body = c.do("POST", "/v1/rule-sets/import", string(imp), true)
	if code != http.StatusOK || len(body["added"].([]any)) != 1 || len(body["updated"].([]any)) != 1 ||
		body["rejected"].([]any)[0].(map[string]any)["code"] != "set_schema" {
		t.Fatalf("dry run: %d %v", code, body)
	}
	if len(svc.OwnRuleSets()) != 1 {
		t.Fatal("a dry run stores nothing")
	}
	code, body = c.do("POST", "/v1/rule-sets/import", strings.Replace(string(imp), `"dry_run":true`, `"dry_run":false`, 1), true)
	if code != http.StatusOK || len(body["added"].([]any)) != 1 || len(svc.OwnRuleSets()) != 2 || svc.OwnRuleSets()[0].Name != "Work again" {
		t.Fatalf("import: %d %v", code, body)
	}

	_, all := c.do("GET", "/v1/rule-sets", "", true)
	if list := all["rule_sets"].([]any); len(list) != 2 || list[0].(map[string]any)["domains"] == nil {
		t.Fatalf("every own set with its entries: %v", all)
	}

	if code, body := c.do("POST", "/v1/rule-sets/copy", `{"id": "media"}`, true); code != http.StatusNotFound || body["code"] != "set_relay_gone" {
		t.Fatalf("no relay, nothing to copy: %d %v", code, body)
	}
	if code, _ := c.do("DELETE", "/v1/rule-sets/"+id, "", true); code != http.StatusOK {
		t.Fatalf("delete: %d", code)
	}
	if code, body := c.do("GET", "/v1/rule-sets/"+id, "", true); code != http.StatusNotFound || body["code"] != "set_not_found" {
		t.Fatalf("gone: %d %v", code, body)
	}
}

// A set may be larger than other requests: up to 5000 entries.
func TestLargeRuleSetBody(t *testing.T) {
	c, _ := ruleSetsServer(t)
	label := func(c byte, n int) string { return strings.Repeat(string(c), n) }
	domains := make([]string, 5000)
	for i := range domains {
		a, b, c := byte('a'+i%26), byte('a'+(i/26)%26), byte('a'+(i/676)%26)
		domains[i] = label(a, 63) + "." + label(b, 63) + "." + label(c, 63) + "." + label('x', 48) + ".example.com"
	}
	body, _ := json.Marshal(map[string]any{"name": "Large", "action": "block", "domains": domains})
	if len(body) <= maxBody {
		t.Fatalf("the body must be over the usual limit: %d", len(body))
	}
	if code, out := c.do("POST", "/v1/rule-sets", string(body), true); code != http.StatusOK {
		t.Fatalf("%d %v", code, out)
	}
}

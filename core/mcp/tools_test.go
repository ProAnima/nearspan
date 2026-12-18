package mcp

import (
	"encoding/json"
	"strings"
	"testing"
)

func TestGetVPNStatus(t *testing.T) {
	f, client := newFake(t)
	got, msg := call(t, New(Options{API: client}), "get_vpn_status", nil)
	if msg != "" {
		t.Fatal(msg)
	}
	if got["state"] != "connected" || got["connected"] != true || got["mode"] != "primary" {
		t.Errorf("status: %v", got)
	}
	if got["active_route"].(map[string]any)["label"] != "Moscow ingress" {
		t.Errorf("active route: %v", got["active_route"])
	}
	ks := got["kill_switch"].(map[string]any)
	if ks["enabled"] != true || ks["blocking"] != false {
		t.Errorf("kill switch: %v", ks)
	}
	if got["last_error"] != "dial <link hidden> failed" {
		t.Errorf("last error: %v", got["last_error"])
	}
	if got["pinned_route"] != nil {
		t.Errorf("pinned: %v", got["pinned_route"])
	}
	if got["dns_error"] != nil {
		t.Errorf("dns error while names resolve: %v", got["dns_error"])
	}
	f.statusFn = func() map[string]any {
		return map[string]any{"connected": true, "failover": map[string]any{"mode": "primary"},
			"dns_error": "lookup www.gstatic.com: tls: failed to verify certificate"}
	}
	got, _ = call(t, New(Options{API: client}), "get_vpn_status", nil)
	if got["dns_error"] != "lookup www.gstatic.com: tls: failed to verify certificate" {
		t.Errorf("dns error: %v", got["dns_error"])
	}
	f.statusFn = func() map[string]any {
		return map[string]any{"connected": false, "wanted": true, "blocking": true, "failover": map[string]any{"mode": "reconnecting"}}
	}
	got, _ = call(t, New(Options{API: client}), "get_vpn_status", nil)
	if got["state"] != "retrying" || got["active_route"] != nil || got["mode"] != "reconnecting" ||
		got["kill_switch"].(map[string]any)["blocking"] != true {
		t.Errorf("retrying: %v", got)
	}
}

func TestListRoutes(t *testing.T) {
	_, client := newFake(t)
	got, msg := call(t, New(Options{API: client}), "list_routes", nil)
	if msg != "" {
		t.Fatal(msg)
	}
	routes := got["routes"].([]any)
	if len(routes) != 4 {
		t.Fatalf("routes: %v", routes)
	}
	first := routes[0].(map[string]any)
	if first["id"] != "vless-ingress" || first["role"] != "primary" || first["health"] != "up" ||
		first["latency_ms"].(float64) != 42 || first["active"] != true || first["priority"].(float64) != 1 {
		t.Errorf("primary: %v", first)
	}
	second := routes[1].(map[string]any)
	if second["role"] != "reserve" || second["health"] != "down" || second["latency_ms"] != nil {
		t.Errorf("reserve: %v", second)
	}
	own := routes[2].(map[string]any)
	if own["own"] != true || own["from_subscription"] != true || own["health"] != "unknown" ||
		!strings.Contains(own["unusable"].(string), "<link hidden>") {
		t.Errorf("own route: %v", own)
	}
	if routes[3].(map[string]any)["role"] != "services_only" {
		t.Errorf("service route: %v", routes[3])
	}
}

func TestConnectionLog(t *testing.T) {
	f, client := newFake(t)
	s := New(Options{API: client})
	got, msg := call(t, s, "get_connection_log", nil)
	if msg != "" {
		t.Fatal(msg)
	}
	conns := got["connections"].([]any)
	if len(conns) != 3 || conns[0].(map[string]any)["id"].(float64) != 9 || got["next_since"].(float64) != 9 {
		t.Fatalf("newest first: %v", got)
	}
	tg := conns[1].(map[string]any)
	if tg["why"] != "default route" || tg["path_label"] != "Moscow ingress" || tg["destination"] != "149.154.167.51:443" {
		t.Errorf("default route: %v", tg)
	}
	bank := conns[2].(map[string]any)
	if bank["why"] != "local:domain:bank.example" || bank["path"] != "direct" {
		t.Errorf("rule: %v", bank)
	}
	if ev := got["route_events"].([]any); len(ev) != 1 || ev[0].(map[string]any)["to"] != "vless-ingress" {
		t.Errorf("events: %v", ev)
	}

	got, _ = call(t, s, "get_connection_log", map[string]any{"app": "CHROME", "limit": 1, "since": 5})
	conns = got["connections"].([]any)
	if len(conns) != 1 || conns[0].(map[string]any)["id"].(float64) != 9 || got["next_since"].(float64) != 9 {
		t.Errorf("filtered: %v", got)
	}
	got, _ = call(t, s, "get_connection_log", map[string]any{"destination": "bank"})
	if conns = got["connections"].([]any); len(conns) != 1 {
		t.Errorf("by destination: %v", conns)
	}
	if _, msg := call(t, s, "get_connection_log", map[string]any{"limit": 1000}); !strings.Contains(msg, "limit") {
		t.Errorf("limit: %q", msg)
	}
	f.mu.Lock()
	defer f.mu.Unlock()
	if !strings.Contains(strings.Join(f.calls, ","), "GET /v1/traffic") {
		t.Errorf("calls: %v", f.calls)
	}
}

func TestListDevices(t *testing.T) {
	_, client := newFake(t)
	got, msg := call(t, New(Options{API: client}), "list_devices", nil)
	if msg != "" {
		t.Fatal(msg)
	}
	devs := got["devices"].([]any)
	if len(devs) != 2 || devs[0].(map[string]any)["this_computer"] != true {
		t.Fatalf("devices: %v", devs)
	}
	phone := devs[1].(map[string]any)
	if phone["online"] != false || phone["last_seen"] == nil || phone["addresses"].([]any)[0] != "100.64.0.2" {
		t.Errorf("phone: %v", phone)
	}
	if _, ok := got["auth_url"]; ok {
		t.Error("auth_url passed on")
	}
}

func TestRulesAndRuleSets(t *testing.T) {
	_, client := newFake(t)
	s := New(Options{API: client})
	got, _ := call(t, s, "list_exception_rules", nil)
	rules := got["rules"].([]any)
	if len(rules) != 1 || rules[0].(map[string]any)["value"] != "bank.example" {
		t.Errorf("rules: %v", rules)
	}
	got, _ = call(t, s, "list_rule_sets", nil)
	sets := got["rule_sets"].([]any)
	if len(sets) != 2 || sets[0].(map[string]any)["entries"].(float64) != 120 || sets[1].(map[string]any)["source"] != "own" {
		t.Errorf("sets: %v", sets)
	}
	got, msg := call(t, s, "get_rule_set", map[string]any{"id": "own.work"})
	if msg != "" || got["domains"].([]any)[0] != "corp.example" || len(got["apps"].([]any)) != 0 {
		t.Errorf("own set: %v %q", got, msg)
	}
	if _, msg := call(t, s, "get_rule_set", map[string]any{"id": "ru-direct"}); !strings.Contains(msg, "only the person's own") {
		t.Errorf("relay set: %q", msg)
	}
	if _, msg := call(t, s, "get_rule_set", map[string]any{"id": "../status"}); !strings.Contains(msg, "not an id") {
		t.Errorf("path in id: %q", msg)
	}
}

func TestPinAndUnpin(t *testing.T) {
	f, client := newFake(t)
	s := New(Options{API: client, AllowChanges: true})
	got, msg := call(t, s, "pin_route", map[string]any{"route": "hy2-direct"})
	if msg != "" {
		t.Fatal(msg)
	}
	if !strings.Contains(got["changed"].(string), `pinned route "hy2-direct"`) ||
		got["now"].(map[string]any)["pinned_route"] != "hy2-direct" {
		t.Errorf("pin: %v", got)
	}
	if f.bodies["PUT /v1/routes/pin"][0] != `{"route":"hy2-direct"}` {
		t.Errorf("pin body: %v", f.bodies)
	}
	if _, msg := call(t, s, "pin_route", map[string]any{"route": "nope"}); !strings.Contains(msg, "no route") {
		t.Errorf("unknown route: %q", msg)
	}
	if _, msg := call(t, s, "pin_route", map[string]any{}); !strings.Contains(msg, "not an id") {
		t.Errorf("no route: %q", msg)
	}
	got, msg = call(t, s, "unpin_route", nil)
	if msg != "" || f.pinned != "" || got["now"].(map[string]any)["pinned_route"] != nil {
		t.Errorf("unpin: %v %q", got, msg)
	}
	f.checkNoForbidden()
}

func TestAddExceptionRule(t *testing.T) {
	f, client := newFake(t)
	s := New(Options{API: client, AllowChanges: true})
	got, msg := call(t, s, "add_exception_rule", map[string]any{"kind": "domain", "value": " *.YouTube.com ",
		"action": "proxy", "route": "hy2-direct"})
	if msg != "" {
		t.Fatal(msg)
	}
	if f.rules[0] != (apiRule{Kind: "domain", Value: "youtube.com", Action: "proxy", Route: "hy2-direct"}) ||
		len(f.rules) != 2 {
		t.Errorf("the new rule goes first: %v", f.rules)
	}
	if !strings.HasPrefix(got["changed"].(string), "added rule") {
		t.Errorf("changed: %v", got["changed"])
	}
	// Only the rules are sent: every other setting stays with the core.
	var sent map[string]json.RawMessage
	_ = json.Unmarshal([]byte(f.bodies["PUT /v1/settings"][0]), &sent)
	if len(sent) != 1 || sent["rules"] == nil {
		t.Errorf("settings body: %s", f.bodies["PUT /v1/settings"][0])
	}

	got, _ = call(t, s, "add_exception_rule", map[string]any{"kind": "domain", "value": "bank.example", "action": "block"})
	if !strings.HasPrefix(got["changed"].(string), "replaced rule") || len(f.rules) != 2 || f.rules[0].Action != "block" {
		t.Errorf("replace: %v %v", got, f.rules)
	}
	got, _ = call(t, s, "add_exception_rule", map[string]any{"kind": "domain", "value": "bank.example", "action": "block"})
	if !strings.HasPrefix(got["changed"].(string), "nothing") || len(f.bodies["PUT /v1/settings"]) != 2 {
		t.Errorf("same rule again: %v", got)
	}

	bad := []map[string]any{
		{"kind": "url", "value": "x.example", "action": "direct"},
		{"kind": "domain", "value": "x.example", "action": "allow"},
		{"kind": "domain", "value": "x.example", "action": "direct", "route": "hy2-direct"},
		{"kind": "domain", "value": "https://x.example/", "action": "direct"},
		{"kind": "domain", "value": "a b", "action": "direct"},
		{"kind": "ip", "value": "300.1.1.1", "action": "direct"},
		{"kind": "app", "value": `C:\Apps\x.exe`, "action": "direct"},
		{"kind": "domain", "value": "x.example", "action": "proxy", "route": "missing-route"},
		{"kind": "domain", "value": "", "action": "direct"},
	}
	for _, args := range bad {
		if _, msg := call(t, s, "add_exception_rule", args); msg == "" {
			t.Errorf("accepted %v", args)
		}
	}
	if _, msg := call(t, s, "add_exception_rule", map[string]any{"kind": "ip", "value": "10.0.0.0/8",
		"action": "direct"}); msg != "" {
		t.Errorf("CIDR: %q", msg)
	}
	// The core's refusal reaches the agent, with any link in it hidden.
	f.refuse = "rules[0]: invalid app name; see vless://secret@h:1"
	_, msg = call(t, s, "add_exception_rule", map[string]any{"kind": "app", "value": "Telegram.exe", "action": "proxy"})
	if !strings.Contains(msg, "Nearspan refused: rules[0]") || strings.Contains(msg, "secret") {
		t.Errorf("refusal: %q", msg)
	}
	f.checkNoForbidden()
}

func TestRemoveExceptionRule(t *testing.T) {
	f, client := newFake(t)
	s := New(Options{API: client, AllowChanges: true})
	if _, msg := call(t, s, "remove_exception_rule", map[string]any{"kind": "domain", "value": "other.example"}); !strings.Contains(msg, "no domain rule") {
		t.Errorf("missing: %q", msg)
	}
	if _, msg := call(t, s, "remove_exception_rule", map[string]any{"kind": "domain", "value": "bank.example",
		"action": "direct"}); !strings.Contains(msg, "only kind and value") {
		t.Errorf("extra argument: %q", msg)
	}
	got, msg := call(t, s, "remove_exception_rule", map[string]any{"kind": "domain", "value": "Bank.Example"})
	if msg != "" || len(f.rules) != 0 || len(got["rules"].([]any)) != 0 {
		t.Errorf("remove: %v %q %v", got, msg, f.rules)
	}
	if f.bodies["PUT /v1/settings"][0] != `{"rules":[]}` {
		t.Errorf("an empty list is sent as []: %v", f.bodies["PUT /v1/settings"])
	}
}

func TestSetRuleSetEnabled(t *testing.T) {
	f, client := newFake(t)
	s := New(Options{API: client, AllowChanges: true})
	got, msg := call(t, s, "set_rule_set_enabled", map[string]any{"id": "own.work", "enabled": true})
	if msg != "" || !f.sets["own.work"] || !f.sets["ru-direct"] {
		t.Fatalf("on: %v %q %v", got, msg, f.sets)
	}
	if f.bodies["PUT /v1/settings"][0] != `{"rule_sets":{"own.work":true}}` {
		t.Errorf("only this set is sent: %v", f.bodies["PUT /v1/settings"])
	}
	got, _ = call(t, s, "set_rule_set_enabled", map[string]any{"id": "own.work", "enabled": true})
	if !strings.HasPrefix(got["changed"].(string), "nothing") {
		t.Errorf("again: %v", got)
	}
	if _, msg := call(t, s, "set_rule_set_enabled", map[string]any{"id": "ru-direct"}); !strings.Contains(msg, "enabled is required") {
		t.Errorf("no enabled: %q", msg)
	}
	if _, msg := call(t, s, "set_rule_set_enabled", map[string]any{"id": "nope", "enabled": false}); !strings.Contains(msg, "no rule set") {
		t.Errorf("unknown set: %q", msg)
	}
	call(t, s, "set_rule_set_enabled", map[string]any{"id": "ru-direct", "enabled": false})
	if f.sets["ru-direct"] {
		t.Error("off")
	}
	f.checkNoForbidden()
}

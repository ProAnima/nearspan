package mcp

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"maps"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/contract"
)

const testToken = "test-token-0123"

// fakeCore is the core's local API as far as the MCP server uses it, with
// state in memory. It records every request and fails the test on any
// endpoint outside allowedCalls (connect, share, the debug log, ...).
type fakeCore struct {
	t        *testing.T
	mu       sync.Mutex
	calls    []string
	bodies   map[string][]string
	rules    []apiRule
	sets     map[string]bool
	pinned   string
	group    string // the group the VPN keeps to
	refuse   string // an error the next settings PUT answers with
	statusFn func() map[string]any
}

func newFake(t *testing.T) (*fakeCore, *Client) {
	t.Helper()
	f := &fakeCore{
		t:      t,
		bodies: map[string][]string{},
		rules:  []apiRule{{Kind: "domain", Value: "bank.example", Action: "direct"}},
		sets:   map[string]bool{"ru-direct": true, "own.work": false},
	}
	srv := httptest.NewServer(http.HandlerFunc(f.serve))
	t.Cleanup(srv.Close)
	dir := t.TempDir()
	tokenFile := filepath.Join(dir, "api.token")
	if err := os.WriteFile(tokenFile, []byte(testToken+"\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	client, err := NewClient(strings.TrimPrefix(srv.URL, "http://"), filepath.Join(dir, "missing.token"), tokenFile)
	if err != nil {
		t.Fatal(err)
	}
	return f, client
}

func (f *fakeCore) status() map[string]any {
	if f.statusFn != nil {
		return f.statusFn()
	}
	sets := []map[string]any{
		{"id": "ru-direct", "label": "Russian sites direct", "action": "direct", "count": 120, "enabled": f.sets["ru-direct"],
			"source": "relay"},
		{"id": "own.work", "label": "Work", "action": "proxy", "count": 2, "enabled": f.sets["own.work"], "source": "own"},
	}
	mode := "primary"
	if f.pinned != "" {
		mode = "pinned"
	}
	return map[string]any{
		"enrolled": true, "connected": true, "wanted": true,
		"device": map[string]any{"id": "dev-secret-id", "name": "srv-test"},
		"routes": []map[string]any{
			{"id": "vless-ingress", "label": "Moscow ingress", "protocol": "vless"},
			{"id": "hy2-direct", "label": "Direct", "protocol": "hysteria2"},
			{"id": "u-0123456789", "label": "My server", "custom": true,
				"source": "https://sub.example/s/SUBTOKEN123", "protocol": "trojan",
				"error": "cannot build trojan://PASSWORD123@1.2.3.4:443: bad tls"},
		},
		"service_routes": []map[string]any{{"id": "s-0123456789", "label": "For games", "custom": true, "services": true}},
		"rule_sets":      sets,
		"failover": map[string]any{
			"mode": mode, "active": "vless-ingress",
			"routes": []map[string]any{
				{"id": "vless-ingress", "health": "up", "latency": int64(42 * time.Millisecond), "active": true,
					"last_check": "2026-12-12T10:00:00Z"},
				{"id": "hy2-direct", "health": "down", "latency": 0, "active": false},
			},
		},
		"blocking": false, "can_connect": true, "network": "relay",
		"last_error":     "dial vless://UUIDSECRET@host:443 failed",
		"selected_group": f.group,
		"groups":         []map[string]any{{"id": "g-00000000b2", "mode": "reserve", "active": "hy2-direct"}},
	}
}

// fakeGroups are the person's groups of routes in the fake settings.
var fakeGroups = []map[string]any{
	{"id": "g-00000000a1", "label": "Poland", "country": "PL", "auto": true,
		"routes": []string{"vless-ingress", "gone-route"}},
	{"id": "g-00000000b2", "label": "Work", "routes": []string{"hy2-direct"}, "when_down": "wait"},
}

func (f *fakeCore) serve(w http.ResponseWriter, r *http.Request) {
	f.mu.Lock()
	defer f.mu.Unlock()
	key := r.Method + " " + r.URL.Path
	f.calls = append(f.calls, key)
	if !allowedCall(key) {
		f.t.Errorf("the MCP server called %s, which it never needs", key)
	}
	if r.Header.Get("Authorization") != "Bearer "+testToken {
		w.WriteHeader(http.StatusUnauthorized)
		_, _ = io.WriteString(w, `{"error":"unauthorized"}`)
		return
	}
	body, _ := io.ReadAll(r.Body)
	if len(body) > 0 {
		f.bodies[key] = append(f.bodies[key], string(body))
	}
	reply := func(v any) {
		w.Header().Set("Content-Type", "application/json")
		_ = json.NewEncoder(w).Encode(v)
	}
	switch key {
	case "GET /v1/status":
		reply(f.status())
	case "GET /v1/settings":
		reply(map[string]any{
			"rules": f.rules, "rule_sets": f.sets, "pinned_route": f.pinned, "kill_switch": true, "auto_connect": true,
			"route_groups": fakeGroups, "selected_group": f.group,
			"extra_routes": []map[string]any{{"id": "u-0123456789", "label": "My server",
				"proxy": map[string]any{"host": "1.2.3.4", "has_password": true}}},
			"network": map[string]any{"kind": "headscale", "control_url": "https://hs.example"},
		})
	case "PUT /v1/settings":
		if f.refuse != "" {
			w.WriteHeader(http.StatusBadRequest)
			reply(map[string]string{"error": f.refuse})
			f.refuse = ""
			return
		}
		// Like the core: the body is laid over the current settings (a list
		// that is sent replaces the stored one), an unknown field is refused
		// and the result is validated.
		next := contract.LocalSettings{RuleSets: maps.Clone(f.sets)}
		var stored []contract.LocalRule
		for _, r := range f.rules {
			stored = append(stored, contract.LocalRule{Kind: contract.RuleKind(r.Kind), Value: r.Value,
				Action: contract.Action(r.Action), Route: r.Route, Group: r.Group})
		}
		dec := json.NewDecoder(bytes.NewReader(body))
		dec.DisallowUnknownFields()
		if err := dec.Decode(&next); err != nil {
			w.WriteHeader(http.StatusBadRequest)
			reply(map[string]string{"error": "invalid JSON body"})
			return
		}
		if next.Rules == nil {
			next.Rules = stored
		}
		if err := next.Validate(&contract.ServerConfig{}); err != nil {
			w.WriteHeader(http.StatusBadRequest)
			reply(map[string]string{"error": err.Error()})
			return
		}
		f.rules = nil
		for _, r := range next.Rules {
			f.rules = append(f.rules, apiRule{Kind: string(r.Kind), Value: r.Value, Action: string(r.Action),
				Route: r.Route, Group: r.Group})
		}
		f.sets = next.RuleSets
		reply(map[string]any{})
	case "PUT /v1/routes/pin":
		var b struct {
			Route string `json:"route"`
		}
		_ = json.Unmarshal(body, &b)
		f.pinned = b.Route
		reply(f.status())
	case "DELETE /v1/routes/pin":
		f.pinned = ""
		reply(f.status())
	case "PUT /v1/routes/group":
		var b struct {
			Group string `json:"group"`
		}
		_ = json.Unmarshal(body, &b)
		// Like the core: the choice of a group takes the pin off.
		f.group, f.pinned = b.Group, ""
		reply(f.status())
	case "GET /v1/traffic":
		reply(map[string]any{
			"connections": []map[string]any{
				{"id": 7, "start": "2026-12-12T10:00:00Z", "app": "chrome.exe", "dest": "bank.example:443",
					"network": "tcp", "path": "direct", "rule": "local:domain:bank.example", "up": 10, "down": 20},
				{"id": 8, "start": "2026-12-12T10:00:01Z", "app": "Telegram.exe", "dest": "149.154.167.51:443",
					"network": "tcp", "path": "vless-ingress", "up": 1, "down": 2},
				{"id": 9, "start": "2026-12-12T10:00:02Z", "app": "chrome.exe", "dest": "news.example:443",
					"network": "udp", "path": "vless-ingress", "up": 3, "down": 4},
			},
			"events": []map[string]any{{"at": "2026-12-12T09:59:00Z", "kind": "switched", "from": "hy2-direct",
				"to": "vless-ingress", "reason": "hy2-direct down"}},
		})
	case "GET /v1/devices":
		reply(map[string]any{
			"state": "running", "network": "relay", "name": "family",
			"auth_url":    "https://login.tailscale.com/a/SECRETAUTH",
			"control_url": "https://hs.example",
			"devices": []map[string]any{
				{"name": "srv-test", "dns_name": "srv-test.mesh", "os": "windows", "ips": []string{"100.64.0.1"},
					"online": true, "self": true},
				{"name": "phone", "os": "android", "ips": []string{"100.64.0.2"}, "online": false, "last_seen": 1765530000},
			},
		})
	case "GET /v1/rule-sets/own.work":
		reply(map[string]any{"id": "own.work", "name": "Work", "action": "proxy", "domains": []string{"corp.example"},
			"ips": []string{"10.0.0.0/8"}})
	default:
		w.WriteHeader(http.StatusNotFound)
		reply(map[string]string{"error": "not found", "code": "set_not_found"})
	}
}

// allowedCalls are all the endpoints the MCP server needs; anything else
// (connect, disconnect, share, import, the debug log, ...) is never called.
var allowedCalls = []string{"GET /v1/status", "GET /v1/settings", "PUT /v1/settings", "PUT /v1/routes/pin",
	"DELETE /v1/routes/pin", "PUT /v1/routes/group", "GET /v1/traffic", "GET /v1/devices"}

// allowedRuleSet is get_rule_set's one endpoint with a parameter.
var allowedRuleSet = regexp.MustCompile(`^GET /v1/rule-sets/[A-Za-z0-9._:-]+$`)

func allowedCall(key string) bool {
	return slices.Contains(allowedCalls, key) || allowedRuleSet.MatchString(key)
}

func (f *fakeCore) checkNoForbidden() {
	f.t.Helper()
	f.mu.Lock()
	defer f.mu.Unlock()
	for _, c := range f.calls {
		if !allowedCall(c) {
			f.t.Errorf("the MCP server called %s", c)
		}
	}
}

// session runs the server over the given input lines and returns its
// answers, one decoded message per output line.
func session(t *testing.T, s *Server, lines ...string) []map[string]any {
	t.Helper()
	var out bytes.Buffer
	in := strings.Join(lines, "\n") + "\n"
	if err := s.Serve(context.Background(), strings.NewReader(in), &out); err != nil {
		t.Fatalf("serve: %v", err)
	}
	var answers []map[string]any
	for _, line := range strings.Split(strings.TrimRight(out.String(), "\n"), "\n") {
		if line == "" {
			continue
		}
		var m map[string]any
		if err := json.Unmarshal([]byte(line), &m); err != nil {
			t.Fatalf("not JSON on stdout: %q", line)
		}
		answers = append(answers, m)
	}
	return answers
}

func rpc(id int, method string, params any) string {
	m := map[string]any{"jsonrpc": "2.0", "id": id, "method": method}
	if params != nil {
		m["params"] = params
	}
	data, _ := json.Marshal(m)
	return string(data)
}

func errCode(t *testing.T, m map[string]any) int {
	t.Helper()
	e, ok := m["error"].(map[string]any)
	if !ok {
		t.Fatalf("no error in %v", m)
	}
	return int(e["code"].(float64))
}

func TestInitializeAndVersions(t *testing.T) {
	_, client := newFake(t)
	s := New(Options{API: client, Version: "1.2.3"})
	answers := session(t, s,
		rpc(1, "initialize", map[string]any{"protocolVersion": "2025-06-18", "capabilities": map[string]any{},
			"clientInfo": map[string]any{"name": "test", "version": "1"}}),
		`{"jsonrpc":"2.0","method":"notifications/initialized"}`,
		rpc(2, "initialize", map[string]any{"protocolVersion": "1999-01-01"}),
		rpc(3, "ping", nil),
	)
	if len(answers) != 3 {
		t.Fatalf("want 3 answers (no answer to a notification), got %d: %v", len(answers), answers)
	}
	res := answers[0]["result"].(map[string]any)
	if res["protocolVersion"] != "2025-06-18" {
		t.Errorf("a supported version is echoed, got %v", res["protocolVersion"])
	}
	if res["serverInfo"].(map[string]any)["version"] != "1.2.3" {
		t.Errorf("serverInfo: %v", res["serverInfo"])
	}
	if _, ok := res["capabilities"].(map[string]any)["tools"]; !ok {
		t.Errorf("tools capability missing: %v", res["capabilities"])
	}
	if got := answers[1]["result"].(map[string]any)["protocolVersion"]; got != ProtocolVersion {
		t.Errorf("an unknown version gets the latest, got %v", got)
	}
	if answers[2]["id"].(float64) != 3 || answers[2]["result"] == nil {
		t.Errorf("ping: %v", answers[2])
	}
}

func TestProtocolErrors(t *testing.T) {
	_, client := newFake(t)
	s := New(Options{API: client})
	answers := session(t, s,
		`{not json`,
		`[{"jsonrpc":"2.0","id":1,"method":"ping"}]`,
		`{"jsonrpc":"2.0","id":{"a":1},"method":"ping"}`,
		`{"jsonrpc":"1.0","id":4,"method":"ping"}`,
		rpc(5, "resources/list", nil),
		rpc(6, "tools/call", map[string]any{}),
		`{"jsonrpc":"2.0","id":"seven","method":"ping"}`,
	)
	want := []int{codeParse, codeInvalidRequest, codeInvalidRequest, codeInvalidRequest, codeMethodNotFound,
		codeInvalidParams}
	if len(answers) != len(want)+1 {
		t.Fatalf("answers: %v", answers)
	}
	for i, code := range want {
		if got := errCode(t, answers[i]); got != code {
			t.Errorf("answer %d: code %d, want %d", i, got, code)
		}
	}
	if answers[6]["id"] != "seven" || answers[6]["result"] == nil {
		t.Errorf("a string id is kept: %v", answers[6])
	}
}

func TestMessageTooLarge(t *testing.T) {
	_, client := newFake(t)
	s := New(Options{API: client})
	big := `{"jsonrpc":"2.0","id":1,"method":"ping","params":{"x":"` + strings.Repeat("a", maxMessage) + `"}}`
	answers := session(t, s, big, rpc(2, "ping", nil))
	if len(answers) != 2 || errCode(t, answers[0]) != codeInvalidRequest || answers[1]["id"].(float64) != 2 {
		t.Fatalf("a too large message is refused and the next one served: %v", answers)
	}
}

func toolNames(t *testing.T, s *Server) []string {
	t.Helper()
	answers := session(t, s, rpc(1, "tools/list", nil))
	var names []string
	for _, tl := range answers[0]["result"].(map[string]any)["tools"].([]any) {
		m := tl.(map[string]any)
		names = append(names, m["name"].(string))
		if m["description"] == "" || m["inputSchema"].(map[string]any)["type"] != "object" {
			t.Errorf("tool %v lacks a description or an object schema", m["name"])
		}
	}
	return names
}

func TestToolsListReadOnlyByDefault(t *testing.T) {
	_, client := newFake(t)
	read := toolNames(t, New(Options{API: client}))
	all := toolNames(t, New(Options{API: client, AllowChanges: true}))
	wantRead := []string{"get_vpn_status", "list_routes", "list_route_groups", "get_connection_log", "list_devices",
		"list_exception_rules", "list_rule_sets", "get_rule_set"}
	if strings.Join(read, ",") != strings.Join(wantRead, ",") {
		t.Errorf("read-only tools: %v", read)
	}
	wantAll := append(wantRead, "pin_route", "unpin_route", "select_route_group", "add_exception_rule",
		"remove_exception_rule", "set_rule_set_enabled")
	if strings.Join(all, ",") != strings.Join(wantAll, ",") {
		t.Errorf("all tools: %v", all)
	}
	for _, name := range all {
		for _, word := range strings.Split(name, "_") {
			switch word {
			case "connect", "disconnect", "on", "off", "enroll", "import", "share", "leave", "install", "rdp", "network":
				t.Errorf("tool %q must not exist", name)
			}
		}
	}
}

// call runs one tool and returns its decoded structured result, or the
// error text when the tool failed.
func call(t *testing.T, s *Server, name string, args any) (map[string]any, string) {
	t.Helper()
	answers := session(t, s, rpc(1, "tools/call", map[string]any{"name": name, "arguments": args}))
	if len(answers) != 1 {
		t.Fatalf("answers: %v", answers)
	}
	if e, ok := answers[0]["error"].(map[string]any); ok {
		return nil, "rpc: " + e["message"].(string)
	}
	res := answers[0]["result"].(map[string]any)
	text := res["content"].([]any)[0].(map[string]any)["text"].(string)
	if res["isError"] == true {
		return nil, text
	}
	var fromText map[string]any
	if err := json.Unmarshal([]byte(text), &fromText); err != nil {
		t.Fatalf("text content is not JSON: %v", err)
	}
	structured := res["structuredContent"].(map[string]any)
	a, _ := json.Marshal(fromText)
	b, _ := json.Marshal(structured)
	if !bytes.Equal(a, b) {
		t.Errorf("text and structured content differ")
	}
	return structured, ""
}

func TestUnknownAndRefusedTools(t *testing.T) {
	f, client := newFake(t)
	s := New(Options{API: client})
	for _, name := range []string{"connect", "disconnect", "share_route", "enroll"} {
		_, msg := call(t, s, name, nil)
		if !strings.HasPrefix(msg, "rpc: unknown tool") || !strings.Contains(msg, "never turns it on or off") {
			t.Errorf("%s: %q", name, msg)
		}
	}
	_, msg := call(t, s, "pin_route", map[string]any{"route": "hy2-direct"})
	if !strings.Contains(msg, "changes are off") {
		t.Errorf("a changing tool in read-only mode: %q", msg)
	}
	f.mu.Lock()
	defer f.mu.Unlock()
	for _, c := range f.calls {
		if !strings.HasPrefix(c, "GET ") {
			t.Errorf("read-only mode called %s", c)
		}
	}
}

func TestStrictArguments(t *testing.T) {
	_, client := newFake(t)
	s := New(Options{API: client, AllowChanges: true})
	_, msg := call(t, s, "get_vpn_status", map[string]any{"verbose": true})
	if !strings.Contains(msg, "invalid arguments") {
		t.Errorf("an unknown argument: %q", msg)
	}
	_, msg = call(t, s, "add_exception_rule", map[string]any{"kind": "domain", "value": "x.example",
		"action": "direct", "comment": "rm -rf /"})
	if !strings.Contains(msg, "invalid arguments") {
		t.Errorf("an unknown argument of a changing tool: %q", msg)
	}
}

func TestNoSecretsAnywhere(t *testing.T) {
	f, client := newFake(t)
	s := New(Options{API: client, AllowChanges: true})
	var all []string
	for _, name := range []string{"get_vpn_status", "list_routes", "get_connection_log", "list_devices",
		"list_exception_rules", "list_rule_sets"} {
		answers := session(t, s, rpc(1, "tools/call", map[string]any{"name": name}))
		data, _ := json.Marshal(answers)
		all = append(all, string(data))
	}
	joined := strings.Join(all, "\n")
	for _, secret := range []string{"SUBTOKEN123", "PASSWORD123", "UUIDSECRET", "SECRETAUTH", "dev-secret-id",
		"has_password", testToken, "sub.example", "hs.example"} {
		if strings.Contains(joined, secret) {
			t.Errorf("a result carries %q", secret)
		}
	}
	f.checkNoForbidden()
}

func TestNewClientLoopbackOnly(t *testing.T) {
	for _, addr := range []string{"192.168.1.5:47321", "example.com:47321", "47321", "0.0.0.0:47321"} {
		if _, err := NewClient(addr, "token"); err == nil {
			t.Errorf("%s accepted", addr)
		}
	}
	for _, addr := range []string{"127.0.0.1:47321", "localhost:1", "[::1]:47321"} {
		if _, err := NewClient(addr, "token"); err != nil {
			t.Errorf("%s: %v", addr, err)
		}
	}
	if _, err := NewClient("127.0.0.1:1"); err == nil {
		t.Error("no token file accepted")
	}
}

func TestCoreDownAndBadToken(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusUnauthorized)
		_, _ = io.WriteString(w, `{"error":"unauthorized"}`)
	}))
	defer srv.Close()
	dir := t.TempDir()
	tokenFile := filepath.Join(dir, "api.token")
	_ = os.WriteFile(tokenFile, []byte("stale"), 0o600)
	client, _ := NewClient(strings.TrimPrefix(srv.URL, "http://"), tokenFile)
	_, msg := call(t, New(Options{API: client}), "get_vpn_status", nil)
	if !strings.Contains(msg, "did not accept its token") || strings.Contains(msg, "stale") {
		t.Errorf("401: %q", msg)
	}
	missing, _ := NewClient(strings.TrimPrefix(srv.URL, "http://"), filepath.Join(dir, "none"))
	if _, msg := call(t, New(Options{API: missing}), "get_vpn_status", nil); !strings.Contains(msg, "cannot read") {
		t.Errorf("no token file: %q", msg)
	}
	srv.Close()
	if _, msg := call(t, New(Options{API: client}), "list_routes", nil); !strings.Contains(msg, "not running") {
		t.Errorf("core down: %q", msg)
	}
}

func TestRedact(t *testing.T) {
	in := "failed: vless://uuid@host:443?security=reality and ss://abc, see https://x.example/a?token=1"
	out := redact(in)
	for _, s := range []string{"uuid", "abc", "token=1"} {
		if strings.Contains(out, s) {
			t.Errorf("%q kept %q", out, s)
		}
	}
	if !strings.HasPrefix(out, "failed: <link hidden>") {
		t.Errorf("redact: %q", out)
	}
}

// Without --api the client takes the port from the access file, read
// again at every call: a core that restarted on another port is found.
func TestClientFollowsTheAccessFile(t *testing.T) {
	answer := func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("Authorization") != "Bearer "+testToken {
			w.WriteHeader(http.StatusUnauthorized)
			return
		}
		_, _ = io.WriteString(w, `{"connected": true}`)
	}
	first := httptest.NewServer(http.HandlerFunc(answer))
	defer first.Close()
	dir := t.TempDir()
	file := filepath.Join(dir, "api.json")
	write := func(srv *httptest.Server) {
		port := srv.Listener.Addr().(*net.TCPAddr).Port
		if err := os.WriteFile(file, []byte(fmt.Sprintf(`{"port": %d, "token": %q}`, port, testToken)), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	write(first)
	client, err := NewClient("", file)
	if err != nil {
		t.Fatal(err)
	}
	var st map[string]any
	if err := client.do(context.Background(), "GET", "/v1/status", nil, &st); err != nil || st["connected"] != true {
		t.Fatalf("the first core: %v %v", st, err)
	}
	first.Close()
	second := httptest.NewServer(http.HandlerFunc(answer))
	defer second.Close()
	write(second)
	if err := client.do(context.Background(), "GET", "/v1/status", nil, &st); err != nil {
		t.Fatalf("the core on its new port: %v", err)
	}
}

// What only an administrator may do is said so, not as a failure.
func TestClientSaysAdminRequired(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusForbidden)
		_, _ = io.WriteString(w, `{"error": "only an administrator of this computer may do this", "code": "admin_required"}`)
	}))
	defer srv.Close()
	file := filepath.Join(t.TempDir(), "api.json")
	_ = os.WriteFile(file, []byte(`{"port": 1, "token": "`+testToken+`"}`), 0o600)
	client, _ := NewClient(strings.TrimPrefix(srv.URL, "http://"), file)
	err := client.do(context.Background(), "PUT", "/v1/network", map[string]string{}, nil)
	if err == nil || !strings.Contains(err.Error(), "administrator") || !strings.Contains(err.Error(), "admin_required") {
		t.Fatalf("403: %v", err)
	}
}

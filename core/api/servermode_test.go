package api

import (
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"regexp"
	"strings"
	"testing"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/service"
)

// A server install refuses everything that would turn a VPN or the kill
// switch on, even to its administrator, with a code a program can read.
func TestServerRefusesAVPNOverTheAPI(t *testing.T) {
	svc, err := service.New(service.Options{StateDir: t.TempDir(), Platform: configgen.Linux, Server: true})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = svc.Shutdown() })
	srv := httptest.NewServer(Handler(svc, token))
	defer srv.Close()
	c := client{t, srv.URL}

	if code, body := c.as(token, "GET", "/v1/status", ""); code != http.StatusOK || body["server_mode"] != true {
		t.Fatalf("status: %d %v", code, body)
	}
	for _, call := range []struct{ method, path, body string }{
		{"POST", "/v1/connect", ""},
		{"PUT", "/v1/settings", `{"kill_switch": true}`},
		{"PUT", "/v1/settings", `{"auto_connect": true}`},
		{"PUT", "/v1/settings", `{"mesh_always": false}`},
		{"PUT", "/v1/settings", `{"rules": [{"kind": "domain", "value": "example.com", "action": "proxy"}]}`},
		{"PUT", "/v1/settings", `{"trusted_wifi": ["Home"]}`},
		{"POST", "/v1/enroll-codes", ""},
	} {
		code, body := c.as(token, call.method, call.path, call.body)
		if code != http.StatusConflict || body["code"] != "server_mode" {
			t.Errorf("%s %s %s: %d %v; want 409 server_mode", call.method, call.path, call.body, code, body)
		}
	}
	// Settings that are not about a VPN, and the same settings again.
	for _, body := range []string{`{"update_channel": "beta"}`, `{"statistics.enabled": false}`, `{"device_groups": ["Racks"]}`,
		`{"rules": [], "pinned_route": "", "kill_switch": false}`} {
		if code, answer := c.as(token, "PUT", "/v1/settings", body); code != http.StatusOK {
			t.Errorf("settings %s: %d %v", body, code, answer)
		}
	}
	// Leaving with nothing joined is not an error: a script may repeat it.
	if code, body := c.as(token, "POST", "/v1/leave", ""); code != http.StatusOK {
		t.Errorf("leave: %d %v", code, body)
	}
}

func TestServerModeCodes(t *testing.T) {
	for err, want := range map[error]string{
		fmt.Errorf("connect: %w", service.ErrServerMode):    "server_mode",
		fmt.Errorf("refresh: %w", service.ErrMachineCopied): "machine_copied",
		fmt.Errorf("something else"):                        "",
	} {
		if got := serverModeCode(err); got != want {
			t.Errorf("%v: %q, want %q", err, got, want)
		}
	}
}

// Every call that changes something is refused on a server unless it is on
// the list of what a server has: also one added later.
func TestAServerRefusesEveryCallAboutAVPN(t *testing.T) {
	source, err := os.ReadFile("api.go")
	if err != nil {
		t.Fatal(err)
	}
	svc, err := service.New(service.Options{StateDir: t.TempDir(), Platform: configgen.Linux, Server: true})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = svc.Shutdown() })
	srv := httptest.NewServer(Handler(svc, token))
	defer srv.Close()
	c := client{t, srv.URL}
	refused, listed := 0, map[string]bool{}
	for _, m := range regexp.MustCompile(`"((?:POST|PUT|DELETE|PATCH) /v1/[^"]+)"[,:]`).FindAllStringSubmatch(string(source), -1) {
		listed[m[1]] = true
	}
	for call := range listed {
		if serverCalls[call] {
			continue
		}
		method, path, _ := strings.Cut(call, " ")
		code, body := c.as(token, method, strings.ReplaceAll(path, "{id}", "x"), "{}")
		if code != http.StatusConflict || body["code"] != "server_mode" {
			t.Errorf("%s: %d %v; want 409 server_mode", call, code, body)
		}
		refused++
	}
	if refused < 20 {
		t.Errorf("only %d calls found in api.go", refused)
	}
	for call := range serverCalls {
		if !listed[call] {
			t.Errorf("%s is no call of the API", call)
		}
	}
}

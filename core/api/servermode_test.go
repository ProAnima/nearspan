package api

import (
	"fmt"
	"net/http"
	"net/http/httptest"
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
	} {
		code, body := c.as(token, call.method, call.path, call.body)
		if code != http.StatusConflict || body["code"] != "server_mode" {
			t.Errorf("%s %s %s: %d %v; want 409 server_mode", call.method, call.path, call.body, code, body)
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

package api

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/ProAnima/nearspan/core/access"
	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/service"
)

// users is an Authorizer of a few users with tokens of their own, as the
// Windows service's access files give them.
type users map[string]access.Caller

func (u users) Caller(token string) (access.Caller, bool) {
	c, ok := u[token]
	return c, ok
}

func (c client) as(token, method, path, body string) (int, map[string]any) {
	c.t.Helper()
	req, _ := http.NewRequest(method, c.base+path, strings.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+token)
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		c.t.Fatal(err)
	}
	defer resp.Body.Close()
	var out map[string]any
	_ = json.NewDecoder(resp.Body).Decode(&out)
	return resp.StatusCode, out
}

// A user who is not an administrator of the computer uses the app's
// ordinary controls, and is refused, with a code of its own, what changes
// the computer beyond the VPN or gives out a secret; an administrator is
// not (sec-auth-object).
func TestAdministratorsOnly(t *testing.T) {
	rdpFake := &fakeRDP{}
	svc, err := service.New(service.Options{StateDir: t.TempDir(), Platform: configgen.Windows, RDP: rdpFake})
	if err != nil {
		t.Fatal(err)
	}
	who := users{
		"user-token":  {SID: "S-1-5-21-1-2-3-1001", Name: `PC\anna`},
		"admin-token": {SID: "S-1-5-21-1-2-3-500", Name: `PC\boss`, Admin: true},
	}
	srv := httptest.NewServer(HandlerFor(svc, who))
	defer srv.Close()
	c := client{t, srv.URL}

	if code, _ := c.as("someone-else", "GET", "/v1/status", ""); code != http.StatusUnauthorized {
		t.Fatalf("an unknown token: %d", code)
	}
	if code, _ := c.as("", "GET", "/v1/status", ""); code != http.StatusUnauthorized {
		t.Fatalf("no token: %d", code)
	}
	// The ordinary controls.
	for _, call := range []struct{ method, path, body string }{
		{"GET", "/v1/status", ""},
		{"GET", "/v1/settings", ""},
		{"PUT", "/v1/settings", `{"kill_switch": true}`},
		{"POST", "/v1/disconnect", ""},
		{"GET", "/v1/rdp", ""},
		{"GET", "/v1/devices", ""},
	} {
		if code, body := c.as("user-token", call.method, call.path, call.body); code != http.StatusOK {
			t.Errorf("a user: %s %s: %d %v", call.method, call.path, code, body)
		}
	}

	adminOnly := []struct{ method, path, body string }{
		{"POST", "/v1/rdp/allow", ""},
		{"POST", "/v1/rdp/allow?user=" + `PC%5Canna`, ""},
		{"POST", "/v1/rdp/disallow", ""},
		{"POST", "/v1/rdp/close-builtin", ""},
		{"POST", "/v1/routes/share", `{"id": "u-0000000000"}`},
		{"POST", "/v1/routes/share", `{"subscription": "https://sub.example.com/x"}`},
		{"PUT", "/v1/network", `{"kind": "headscale", "control_url": "https://hs.evil.example", "auth_key": "k"}`},
		{"PUT", "/v1/settings", `{"network": {"kind": "headscale", "control_url": "https://hs.evil.example"}}`},
		{"POST", "/v1/import", `{"config": {"schema": "v0"}}`},
		{"POST", "/v1/enroll-codes", ""},
		{"GET", "/v1/data", ""},
		{"POST", "/v1/data/erase", ""},
		{"POST", "/v1/leave", ""},
		{"POST", "/v1/machine/confirm", ""},
		{"GET", "/v1/crash-reports", ""},
		{"GET", "/v1/crash-reports/20261216T100000Z", ""},
		{"DELETE", "/v1/crash-reports/20261216T100000Z", ""},
	}
	for _, call := range adminOnly {
		code, body := c.as("user-token", call.method, call.path, call.body)
		if code != http.StatusForbidden || body["code"] != "admin_required" {
			t.Errorf("a user: %s %s: %d %v; want 403 admin_required", call.method, call.path, code, body)
		}
	}
	if rdpFake.allowed || rdpFake.closed || rdpFake.user != "" {
		t.Fatalf("a refused call reached Remote Desktop: %+v", rdpFake)
	}
	if n := svc.Settings().Network; n != nil {
		t.Fatalf("a refused call changed the network: %+v", n)
	}

	// An administrator gets past the check (what the core then says is the
	// endpoint's own business).
	for _, call := range adminOnly {
		if code, body := c.as("admin-token", call.method, call.path, call.body); code == http.StatusForbidden &&
			body["code"] == "admin_required" {
			t.Errorf("an administrator: %s %s refused", call.method, call.path)
		}
	}
	if rdpFake.user != `PC\anna` || !rdpFake.closed {
		t.Fatalf("an administrator's calls did not reach Remote Desktop: %+v", rdpFake)
	}
}

// One person's core (Android, Apple, a development core): its one token
// may do everything.
func TestSingleTokenMayDoEverything(t *testing.T) {
	rdpFake := &fakeRDP{}
	svc, err := service.New(service.Options{StateDir: t.TempDir(), Platform: configgen.Windows, RDP: rdpFake})
	if err != nil {
		t.Fatal(err)
	}
	srv := httptest.NewServer(Handler(svc, token))
	defer srv.Close()
	c := client{t, srv.URL}
	if code, body := c.as(token, "POST", "/v1/rdp/allow", ""); code != http.StatusOK || !rdpFake.allowed {
		t.Fatalf("allow: %d %v", code, body)
	}
	if code, _ := c.as("Bearer-less", "GET", "/v1/status", ""); code != http.StatusUnauthorized {
		t.Fatalf("a wrong token: %d", code)
	}
}

// The device marks are written whole: a mark or group taken away goes, and
// a body without them keeps them.
func TestDeviceMarksReplaceAndStay(t *testing.T) {
	svc, err := service.New(service.Options{StateDir: t.TempDir(), Platform: configgen.Windows, RDP: &fakeRDP{}})
	if err != nil {
		t.Fatal(err)
	}
	srv := httptest.NewServer(Handler(svc, token))
	defer srv.Close()
	c := client{t, srv.URL}
	two := `{"device_groups": ["Office", "Servers"], "device_marks": {` +
		`"office-pc": {"label": "Accounting", "favorite": true, "groups": ["Office"]},` +
		`"nas": {"note": "In the hall", "groups": ["Servers"]}}}`
	if code, body := c.do("PUT", "/v1/settings", two, true); code != http.StatusOK {
		t.Fatalf("two marks: %d %v", code, body)
	}
	one := `{"device_groups": ["Office"], "device_marks": {"office-pc": {"label": "Accounting", "groups": ["Office"]}}}`
	if code, body := c.do("PUT", "/v1/settings", one, true); code != http.StatusOK {
		t.Fatalf("one mark: %d %v", code, body)
	}
	got := svc.Settings()
	if len(got.DeviceMarks) != 1 || got.DeviceMarks["office-pc"].Favorite || len(got.DeviceGroups) != 1 {
		t.Fatalf("a mark taken away stayed: %+v %v", got.DeviceMarks, got.DeviceGroups)
	}
	if code, _ := c.do("PUT", "/v1/settings", `{"kill_switch": true}`, true); code != http.StatusOK {
		t.Fatal("kill switch")
	}
	if got := svc.Settings(); got.DeviceMarks["office-pc"].Label != "Accounting" || len(got.DeviceGroups) != 1 {
		t.Fatalf("marks not sent, marks kept: %+v", got.DeviceMarks)
	}
	bad := `{"device_marks": {"nas": {"groups": ["Nowhere"]}}}`
	if code, _ := c.do("PUT", "/v1/settings", bad, true); code != http.StatusBadRequest {
		t.Fatalf("a group not in device_groups must be refused, got %d", code)
	}
}

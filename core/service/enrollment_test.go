package service

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"os"
	"slices"
	"strings"
	"sync"
	"testing"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/panel"
)

// fakePanel serves the panel-issued fixture and lets a test bump the
// revision or revoke the device.
type fakePanel struct {
	mu       sync.Mutex
	config   map[string]any
	revoked  bool
	enrolled int
}

func newFakePanel(t *testing.T) *fakePanel {
	data, err := os.ReadFile("../contract/testdata/panel-config.json")
	if err != nil {
		t.Fatal(err)
	}
	p := &fakePanel{}
	if err := json.Unmarshal(data, &p.config); err != nil {
		t.Fatal(err)
	}
	return p
}

func (p *fakePanel) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	p.mu.Lock()
	defer p.mu.Unlock()
	switch r.URL.Path {
	case "/client/v1/enroll":
		var body map[string]string
		_ = json.NewDecoder(r.Body).Decode(&body)
		if body["code"] != "7KQ4-PX2M" || body["platform"] != "windows" {
			w.WriteHeader(http.StatusNotFound)
			_, _ = w.Write([]byte(`{"detail":"Enrollment code is invalid or expired"}`))
			return
		}
		p.enrolled++
		_ = json.NewEncoder(w).Encode(map[string]any{
			"device":       map[string]string{"id": "dev_0123456789abcdef", "name": "home-pc"},
			"device_token": strings.Repeat("t", 43), "mesh_auth_key": "hskey-auth-fixture", "config": p.config,
		})
	case "/client/v1/config":
		if p.revoked || r.Header.Get("Authorization") != "Bearer "+strings.Repeat("t", 43) {
			w.WriteHeader(http.StatusUnauthorized)
			_, _ = w.Write([]byte(`{"detail":"Unknown or revoked device"}`))
			return
		}
		_ = json.NewEncoder(w).Encode(p.config)
	case "/client/v1/enroll-codes":
		_, _ = w.Write([]byte(`{"code":"ABCD-EFGH","expires_at":1}`))
	}
}

func TestEnrollRefreshAndRevoke(t *testing.T) {
	t.Parallel()
	fp := newFakePanel(t)
	srv := httptest.NewServer(fp)
	defer srv.Close()
	dir := t.TempDir()
	svc, err := New(Options{StateDir: dir, Platform: configgen.Windows})
	if err != nil {
		t.Fatal(err)
	}
	ctx := context.Background()

	if err := svc.Enroll(ctx, EnrollRequest{Server: srv.URL, Code: "WRONG-0000"}); !errors.Is(err, panel.ErrInvalidCode) {
		t.Fatalf("wrong code must fail: %v", err)
	}
	if svc.Status().Enrolled {
		t.Fatal("a failed enrollment must not leave a config behind")
	}
	if err := svc.Enroll(ctx, EnrollRequest{Server: srv.URL, Code: "7KQ4-PX2M", Name: "pc"}); err != nil {
		t.Fatal(err)
	}
	st := svc.Status()
	if !st.Enrolled || len(st.Routes) != 4 || st.Device.Name != "home-pc" {
		t.Fatalf("status after enrollment: %+v", st)
	}
	if key, err := os.ReadFile(dir + "/mesh-auth.key"); err != nil || string(key) != "hskey-auth-fixture" {
		t.Fatalf("one-time mesh key must be kept for the first connect: %q %v", key, err)
	}
	info := svc.Enrollment()
	if info.DeviceID != "dev_0123456789abcdef" || info.PanelBase != srv.URL || info.Revoked {
		t.Fatalf("enrollment info: %+v", info)
	}
	if data, _ := json.Marshal(info); strings.Contains(string(data), strings.Repeat("t", 43)) {
		t.Fatal("the device token must never reach the UI")
	}

	// Same revision: nothing to apply.
	if changed, err := svc.RefreshConfig(ctx); err != nil || changed {
		t.Fatalf("unchanged refresh: %v %v", changed, err)
	}
	// New revision: applied.
	fp.mu.Lock()
	fp.config["revision"] = "next"
	fp.mu.Unlock()
	if changed, err := svc.RefreshConfig(ctx); err != nil || !changed {
		t.Fatalf("changed refresh: %v %v", changed, err)
	}

	if code, err := svc.IssueCode(ctx); err != nil || code.Code != "ABCD-EFGH" {
		t.Fatalf("issue code: %+v %v", code, err)
	}

	// Identity survives a restart of the core.
	again, err := New(Options{StateDir: dir, Platform: configgen.Windows})
	if err != nil || again.Enrollment().DeviceID != "dev_0123456789abcdef" {
		t.Fatalf("device identity not persisted: %v", err)
	}

	fp.mu.Lock()
	fp.revoked = true
	fp.mu.Unlock()
	if _, err := svc.RefreshConfig(ctx); !errors.Is(err, panel.ErrRevoked) {
		t.Fatalf("revoked device: %v", err)
	}
	if !svc.Enrollment().Revoked {
		t.Fatal("revocation must be visible to the UI")
	}
}

// Moving to another relay by code: the old relay's private-network node
// state stays behind, the new relay's config, key and address take over.
func TestEnrollingWithAnotherRelay(t *testing.T) {
	t.Parallel()
	first := newFakePanel(t)
	srvA := httptest.NewServer(first)
	defer srvA.Close()
	second := newFakePanel(t)
	mesh := second.config["mesh"].(map[string]any)
	mesh["control_url"] = "https://hs.other-relay.example"
	srvB := httptest.NewServer(second)
	defer srvB.Close()

	dir := t.TempDir()
	svc, err := New(Options{StateDir: dir, Platform: configgen.Windows})
	if err != nil {
		t.Fatal(err)
	}
	ctx := context.Background()
	if err := svc.Enroll(ctx, EnrollRequest{Server: srvA.URL, Code: "7KQ4-PX2M", Name: "pc"}); err != nil {
		t.Fatal(err)
	}
	node := dir + "/" + meshStateDir + "/tailscaled.state"
	if err := os.WriteFile(node, []byte("old relay's node"), 0o600); err != nil {
		t.Fatal(err)
	}

	if err := svc.Enroll(ctx, EnrollRequest{Server: srvB.URL, Code: "7KQ4-PX2M", Name: "pc"}); err != nil {
		t.Fatal(err)
	}
	if _, err := os.Stat(node); !os.IsNotExist(err) {
		t.Fatalf("the old relay's node state must go: %v", err)
	}
	if info := svc.Mesh(); info.ControlURL != "https://hs.other-relay.example" {
		t.Fatalf("the new relay's network: %+v", info)
	}
	if e := svc.Enrollment(); e.PanelBase != srvB.URL || e.Revoked {
		t.Fatalf("enrolled with the new relay: %+v", e)
	}

	// The same relay again (a new code): its node state stays.
	if err := os.WriteFile(node, []byte("this relay's node"), 0o600); err != nil {
		t.Fatal(err)
	}
	if err := svc.Enroll(ctx, EnrollRequest{Server: srvB.URL, Code: "7KQ4-PX2M", Name: "pc"}); err != nil {
		t.Fatal(err)
	}
	if _, err := os.Stat(node); err != nil {
		t.Fatalf("the same relay keeps its node: %v", err)
	}
}

// panelCall is one panel client the service built: the base and the
// endpoints it was given.
type panelCall struct {
	base string
	ep   panel.Endpoints
}

// recordingPanel builds clients that reach srv whatever base they are
// given, and records what the service asked for.
func recordingPanel(srv *httptest.Server, calls *[]panelCall) PanelClient {
	var mu sync.Mutex
	return func(base string, ep panel.Endpoints) (*panel.Client, error) {
		mu.Lock()
		*calls = append(*calls, panelCall{base, ep})
		mu.Unlock()
		return &panel.Client{Bases: []string{srv.URL}, HTTP: srv.Client()}, nil
	}
}

// The panel's mirrors and ingress come with its config: the link's via
// addresses serve the enrollment only, the config's endpoints are kept with
// the device identity, survive a restart, and a new config replaces them.
func TestPanelEndpointsComeFromTheRelay(t *testing.T) {
	t.Parallel()
	fp := newFakePanel(t)
	fp.config["panel"] = map[string]any{
		"mirrors": []any{"https://mirror.example.net/", "http://plain.example.net"},
		"ingress": []any{"203.0.113.7:443", "[2001:db8::7]:8443", "nonsense"},
	}
	srv := httptest.NewServer(fp)
	defer srv.Close()
	dir := t.TempDir()
	var calls []panelCall
	svc, err := New(Options{StateDir: dir, Platform: configgen.Windows, Panel: recordingPanel(srv, &calls)})
	if err != nil {
		t.Fatal(err)
	}
	ctx := context.Background()
	err = svc.Enroll(ctx, EnrollRequest{Server: " Relay.Example.com/ ", Code: " 7KQ4-PX2M ", Via: []string{"198.51.100.9:443"}})
	if err != nil {
		t.Fatal(err)
	}
	if len(calls) != 1 || calls[0].base != "https://relay.example.com" ||
		!slices.Equal(calls[0].ep.Ingress, []string{"198.51.100.9:443"}) || len(calls[0].ep.Mirrors) != 0 {
		t.Fatalf("enrollment: the typed server, normalised, and the link's via: %+v", calls)
	}
	wantMirrors := []string{"https://mirror.example.net"}
	wantIngress := []string{"203.0.113.7:443", "[2001:db8::7]:8443"}
	data, err := os.ReadFile(dir + "/" + deviceFile)
	if err != nil {
		t.Fatal(err)
	}
	var saved deviceState
	if err := json.Unmarshal(data, &saved); err != nil {
		t.Fatal(err)
	}
	if saved.PanelBase != srv.URL || !slices.Equal(saved.Mirrors, wantMirrors) || !slices.Equal(saved.Ingress, wantIngress) {
		t.Fatalf("saved with the identity: %+v", saved)
	}

	// A restart uses the saved endpoints.
	calls = nil
	again, err := New(Options{StateDir: dir, Platform: configgen.Windows, Panel: recordingPanel(srv, &calls)})
	if err != nil {
		t.Fatal(err)
	}
	if _, err := again.RefreshConfig(ctx); err != nil {
		t.Fatal(err)
	}
	if len(calls) != 1 || !slices.Equal(calls[0].ep.Mirrors, wantMirrors) || !slices.Equal(calls[0].ep.Ingress, wantIngress) {
		t.Fatalf("after a restart: %+v", calls)
	}

	// The relay drops its ingress (same revision: the endpoints still follow
	// the config), then all of it.
	fp.mu.Lock()
	fp.config["panel"] = map[string]any{"mirrors": []any{"https://mirror.example.net"}}
	fp.mu.Unlock()
	if _, err := again.RefreshConfig(ctx); err != nil {
		t.Fatal(err)
	}
	fp.mu.Lock()
	delete(fp.config, "panel")
	fp.config["revision"] = "next"
	fp.mu.Unlock()
	if _, err := again.RefreshConfig(ctx); err != nil {
		t.Fatal(err)
	}
	calls = nil
	if _, err := again.IssueCode(ctx); err != nil {
		t.Fatal(err)
	}
	if len(calls) != 1 || len(calls[0].ep.Mirrors) != 0 || len(calls[0].ep.Ingress) != 0 {
		t.Fatalf("a config without endpoints clears them: %+v", calls)
	}
	data, _ = os.ReadFile(dir + "/" + deviceFile)
	if strings.Contains(string(data), "mirror") || strings.Contains(string(data), "ingress") {
		t.Fatalf("cleared on disk too: %s", data)
	}
}

// The request is checked before the panel is called; there is no default
// server.
func TestEnrollRequestIsChecked(t *testing.T) {
	t.Parallel()
	var calls []panelCall
	srv := httptest.NewServer(newFakePanel(t))
	defer srv.Close()
	svc, err := New(Options{StateDir: t.TempDir(), Platform: configgen.Windows, Panel: recordingPanel(srv, &calls)})
	if err != nil {
		t.Fatal(err)
	}
	ctx := context.Background()
	for _, tc := range []struct {
		req  EnrollRequest
		want error
	}{
		{EnrollRequest{Code: "7KQ4-PX2M"}, panel.ErrNoBase},
		{EnrollRequest{Server: "http://relay.example.com", Code: "7KQ4-PX2M"}, panel.ErrInvalidBase},
		{EnrollRequest{Server: "relay.example.com"}, ErrCodeRequired},
		{EnrollRequest{Server: "relay.example.com", Code: "7KQ4-PX2M", Via: []string{"203.0.113.7"}}, ErrInvalidVia},
		{EnrollRequest{Server: "relay.example.com", Code: "7KQ4-PX2M", Via: make([]string, 9)}, ErrInvalidVia},
	} {
		if err := svc.Enroll(ctx, tc.req); !errors.Is(err, tc.want) {
			t.Errorf("%+v: %v, want %v", tc.req, err, tc.want)
		}
	}
	if len(calls) != 0 || svc.Status().Enrolled {
		t.Fatalf("nothing may reach a panel: %+v", calls)
	}
}

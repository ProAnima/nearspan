package api

import (
	"context"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/crashreport"
	"github.com/ProAnima/nearspan/core/service"
)

const dataRoute = "trojan://secret@pl.example.com:443?sni=pl.example.com#own"

// An administrator gets a copy of the person's data with the links of the
// own routes, then deletes it: the device is as freshly installed, the
// install gets a new id (ProAnima Brand set-data, sec-data-delete).
func TestThePersonsDataIsCopiedThenDeleted(t *testing.T) {
	stateDir := t.TempDir()
	crashLog := filepath.Join(stateDir, "crash.log")
	if err := os.WriteFile(crashLog, []byte(crashreport.StartMark(time.Now(), "0.7.1")+"panic: boom\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	if _, err := crashreport.Collect(stateDir, crashLog, filepath.Join(stateDir, "core.log"), time.Now()); err != nil {
		t.Fatal(err)
	}
	for _, name := range []string{"core.log", "core.log.1", "sing-box.log"} {
		if err := os.WriteFile(filepath.Join(stateDir, name), []byte("route pl.example.com\n"), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	if err := os.MkdirAll(filepath.Join(stateDir, "mesh-headscale-0a1b2c3d"), 0o700); err != nil {
		t.Fatal(err)
	}
	id, erased := "11111111-2222-4333-8444-555555555555", 0
	svc, err := service.New(service.Options{StateDir: stateDir, Platform: configgen.Windows, RDP: &fakeRDP{},
		InstallID: func() string { return id },
		OnErase:   func() { erased++; id = "66666666-7777-4888-9999-000000000000" }})
	if err != nil {
		t.Fatal(err)
	}
	ctx := context.Background()
	if _, err := svc.AddRoutes(ctx, dataRoute); err != nil {
		t.Fatal(err)
	}
	next := svc.Settings()
	next.StatisticsEnabled, next.StatisticsAsked, next.TrustedWiFi = true, "2026-12-16", []string{"Home"}
	if err := svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}

	srv := httptest.NewServer(Handler(svc, token))
	defer srv.Close()
	c := client{t, srv.URL}
	code, body := c.do("GET", "/v1/data", "", true)
	if code != http.StatusOK || body["format"] != service.DataFormat || body["install_id"] != id {
		t.Fatalf("copy: %d %v", code, body)
	}
	settings, _ := body["settings"].(map[string]any)
	routes, _ := settings["extra_routes"].([]any)
	if len(routes) != 1 || !strings.Contains(routes[0].(map[string]any)["link"].(string), "secret@pl.example.com") {
		t.Fatalf("the copy holds the own route with its link: %v", settings["extra_routes"])
	}
	if reports, _ := body["crash_reports"].([]any); len(reports) != 1 ||
		!strings.Contains(reports[0].(map[string]any)["text"].(string), "panic: boom") {
		t.Fatalf("the copy holds the crash report with its text: %v", body["crash_reports"])
	}
	if _, ok := body["connections"].([]any); !ok {
		t.Fatalf("connections is a list, empty or not: %v", body["connections"])
	}

	if code, body := c.do("POST", "/v1/data/erase", "", true); code != http.StatusOK {
		t.Fatalf("erase: %d %v", code, body)
	}
	got := svc.Settings()
	if len(got.ExtraRoutes) != 0 || len(got.TrustedWiFi) != 0 || got.StatisticsAsked != "" || got.StatsOn() {
		t.Fatalf("settings after the erase: %+v", got)
	}
	if erased != 1 {
		t.Fatalf("OnErase ran %d times", erased)
	}
	if crashreport.Count(stateDir) != 0 {
		t.Fatal("crash reports are left")
	}
	if _, st := c.do("GET", "/v1/status", "", true); st["crash_reports"] != nil {
		t.Fatalf("status after the erase: crash_reports = %v", st["crash_reports"])
	}
	if data, err := os.ReadFile(crashLog); err != nil || strings.Contains(string(data), "panic: boom") {
		t.Errorf("crash.log after the erase: %q, %v", data, err)
	}
	for _, name := range []string{"core.log", "sing-box.log"} {
		if info, err := os.Stat(filepath.Join(stateDir, name)); err != nil || info.Size() != 0 {
			t.Errorf("%s is not cut: %v %v", name, info, err)
		}
	}
	for _, name := range []string{"core.log.1", "mesh-headscale-0a1b2c3d"} {
		if _, err := os.Stat(filepath.Join(stateDir, name)); !os.IsNotExist(err) {
			t.Errorf("%s is left: %v", name, err)
		}
	}
	// A core started on the state left behind is a fresh one.
	again, err := service.New(service.Options{StateDir: stateDir, Platform: configgen.Windows, RDP: &fakeRDP{}})
	if err != nil {
		t.Fatal(err)
	}
	if s := again.Settings(); len(s.ExtraRoutes) != 0 || s.StatisticsAsked != "" {
		t.Fatalf("the saved settings after the erase: %+v", s)
	}
	if _, body := c.do("GET", "/v1/data", "", true); body["install_id"] != id {
		t.Fatalf("the copy after the erase names the new id: %v", body["install_id"])
	}
}

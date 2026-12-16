package api

import (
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

// A crash of the last run is counted in the status, listed, read with its
// text and removed; an id is never a path.
func TestCrashReportsAreListedReadAndRemoved(t *testing.T) {
	stateDir := t.TempDir()
	crashLog := filepath.Join(stateDir, "crash.log")
	if err := os.WriteFile(crashLog, []byte(crashreport.StartMark(time.Now(), "0.7.1")+"panic: boom\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	id, err := crashreport.Collect(stateDir, crashLog, filepath.Join(stateDir, "core.log"), time.Now())
	if err != nil || id == "" {
		t.Fatalf("Collect = %q, %v", id, err)
	}
	svc, err := service.New(service.Options{StateDir: stateDir, Platform: configgen.Windows, RDP: &fakeRDP{}})
	if err != nil {
		t.Fatal(err)
	}
	srv := httptest.NewServer(Handler(svc, token))
	defer srv.Close()
	c := client{t, srv.URL}

	if code, _ := c.do("GET", "/v1/crash-reports", "", false); code != http.StatusUnauthorized {
		t.Fatalf("without a token: %d", code)
	}
	if _, st := c.do("GET", "/v1/status", "", true); st["crash_reports"] != float64(1) {
		t.Fatalf("status crash_reports = %v", st["crash_reports"])
	}
	code, body := c.do("GET", "/v1/crash-reports", "", true)
	reports, _ := body["reports"].([]any)
	if code != http.StatusOK || len(reports) != 1 || reports[0].(map[string]any)["id"] != id {
		t.Fatalf("list: %d %v", code, body)
	}
	code, body = c.do("GET", "/v1/crash-reports/"+id, "", true)
	if text, _ := body["text"].(string); code != http.StatusOK || !strings.Contains(text, "panic: boom") {
		t.Fatalf("read: %d %v", code, body)
	}
	for _, bad := range []string{"..%2Fapi", "api", "x"} {
		if code, body := c.do("GET", "/v1/crash-reports/"+bad, "", true); code != http.StatusNotFound || body["code"] != "not_found" {
			t.Errorf("read %q: %d %v", bad, code, body)
		}
	}
	if code, _ := c.do("DELETE", "/v1/crash-reports/"+id, "", true); code != http.StatusNoContent {
		t.Fatalf("remove: %d", code)
	}
	if code, _ := c.do("DELETE", "/v1/crash-reports/"+id, "", true); code != http.StatusNotFound {
		t.Fatalf("remove again: %d", code)
	}
	if _, st := c.do("GET", "/v1/status", "", true); st["crash_reports"] != nil {
		t.Fatalf("status after removal: crash_reports = %v", st["crash_reports"])
	}
	code, body = c.do("GET", "/v1/crash-reports", "", true)
	if reports, _ := body["reports"].([]any); code != http.StatusOK || reports == nil || len(reports) != 0 {
		t.Fatalf("empty list must be [], got %d %v", code, body)
	}
}

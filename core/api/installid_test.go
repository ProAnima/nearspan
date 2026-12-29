package api

import (
	"bytes"
	"encoding/json"
	"io/fs"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"slices"
	"testing"

	"github.com/ProAnima/nearspan/core/access"
	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/service"
	"github.com/ProAnima/nearspan/core/update"
)

const (
	statsOn  = `{"statistics.enabled": true, "statistics.asked": "2026-12-29"}`
	statsOff = `{"statistics.enabled": false}`
)

// numbers are the install's number and the previous ones in an answer with
// the settings.
func numbers(settings map[string]any) (id string, previous []string) {
	id, _ = settings["install_id"].(string)
	list, _ := settings["previous_install_ids"].([]any)
	for _, p := range list {
		previous = append(previous, p.(string))
	}
	return id, previous
}

// filesWith are the files under dir that hold text.
func filesWith(t *testing.T, dir, text string) []string {
	t.Helper()
	var found []string
	if err := filepath.WalkDir(dir, func(path string, d fs.DirEntry, err error) error {
		if err != nil || d.IsDir() {
			return err
		}
		data, err := os.ReadFile(path)
		if bytes.Contains(data, []byte(text)) {
			found = append(found, d.Name())
		}
		return err
	}); err != nil {
		t.Fatal(err)
	}
	return found
}

// Everyone who reads the settings sees the install's number. Turning the
// statistics off answers with the one just replaced, and each user of the
// computer keeps seeing it until they close it; it is in no file and not in
// the copy of the data (ProAnima Brand stat-number, stat-number-old).
func TestThePreviousInstallNumberStaysUntilClosed(t *testing.T) {
	stateDir := t.TempDir()
	ids := update.LoadInstallID(stateDir)
	replace := func(renew func() error) func() {
		return func() {
			if err := renew(); err != nil {
				t.Error(err)
			}
		}
	}
	svc, err := service.New(service.Options{StateDir: stateDir, Platform: configgen.Windows, RDP: &fakeRDP{},
		InstallID: ids.Get, PreviousInstallIDs: ids.Previous, ClosePreviousInstallID: ids.ClosePrevious,
		OnStatsOff: replace(ids.Replace), OnErase: replace(ids.Renew)})
	if err != nil {
		t.Fatal(err)
	}
	srv := httptest.NewServer(HandlerFor(svc, users{
		"anna": {SID: "S-1-5-21-1-2-3-1001", Name: `PC\anna`},
		"boss": {SID: "S-1-5-21-1-2-3-500", Name: `PC\boss`, Admin: true},
	}))
	defer srv.Close()
	c := client{t, srv.URL}
	put := func(who, body string) (string, []string) {
		t.Helper()
		code, answer := c.as(who, "PUT", "/v1/settings", body)
		if code != http.StatusOK {
			t.Fatalf("%s: %d %v", body, code, answer)
		}
		return numbers(answer)
	}
	want := func(who, id string, previous ...string) {
		t.Helper()
		_, answer := c.as(who, "GET", "/v1/settings", "")
		if gotID, got := numbers(answer); gotID != id || !slices.Equal(got, previous) {
			t.Fatalf("%s sees %q and %v; want %q and %v", who, gotID, got, id, previous)
		}
	}
	closeIt := func(who, id string) {
		t.Helper()
		if code, body := c.as(who, "POST", "/v1/install-id/close", `{"id": "`+id+`"}`); code != http.StatusNoContent {
			t.Fatalf("close: %d %v", code, body)
		}
	}

	first := ids.Get()
	want("anna", first)
	// A no to the first question and a yes replace nothing, and the number
	// is not a setting to change.
	put("anna", `{"statistics.enabled": false, "statistics.asked": "2026-12-29"}`)
	put("anna", `{"install_id": "mine", "previous_install_ids": ["mine"]}`)
	if id, previous := put("anna", statsOn); id != first || previous != nil {
		t.Fatalf("turned on: %q %v", id, previous)
	}

	second, previous := put("anna", statsOff)
	if second == first || !slices.Equal(previous, []string{first}) {
		t.Fatalf("turned off: the number %q, before it %v; want the old one %q", second, previous, first)
	}
	if _, previous := put("anna", statsOff); !slices.Equal(previous, []string{first}) {
		t.Fatalf("off once more: %v", previous)
	}
	want("boss", second, first)
	if found := filesWith(t, stateDir, first); found != nil {
		t.Fatalf("the previous number is in %v", found)
	}
	_, data := c.as("boss", "GET", "/v1/data", "")
	if text, _ := json.Marshal(data); bytes.Contains(text, []byte(first)) || data["install_id"] != second {
		t.Fatalf("the copy of the data: %s", text)
	}

	// On and off again before the message was closed: the earlier one waits
	// behind the later.
	put("anna", statsOn)
	third, previous := put("anna", statsOff)
	if !slices.Equal(previous, []string{second, first}) {
		t.Fatalf("off again: %v, want %v", previous, []string{second, first})
	}
	closeIt("anna", second)
	want("anna", third, first)
	closeIt("anna", first)
	closeIt("anna", "not-a-number")
	want("anna", third)
	want("boss", third, second, first)

	// Deleting the data with the statistics on replaces the number too: the
	// app closes the one its question has shown, the others still learn it.
	put("anna", statsOn)
	if code, body := c.as("boss", "POST", "/v1/data/erase", ""); code != http.StatusOK {
		t.Fatalf("erase: %d %v", code, body)
	}
	fourth := ids.Get()
	want("anna", fourth, third)
	closeIt("boss", third)
	want("boss", fourth, second, first)
	if found := filesWith(t, stateDir, third); found != nil {
		t.Fatalf("the previous number is in %v", found)
	}
}

// A core that has no number says nothing about it: the app shows no row.
func TestWithoutAnInstallNumberTheSettingsNameNone(t *testing.T) {
	svc, err := service.New(service.Options{StateDir: t.TempDir(), Platform: configgen.Android, RDP: &fakeRDP{}})
	if err != nil {
		t.Fatal(err)
	}
	srv := httptest.NewServer(HandlerFor(svc, access.Single(token)))
	defer srv.Close()
	c := client{t, srv.URL}
	_, answer := c.do("GET", "/v1/settings", "", true)
	for _, key := range []string{"install_id", "previous_install_ids"} {
		if v, ok := answer[key]; ok {
			t.Errorf("%s: %v", key, v)
		}
	}
	if code, _ := c.do("POST", "/v1/install-id/close", `{"id": "x"}`, true); code != http.StatusNoContent {
		t.Errorf("close: %d", code)
	}
}

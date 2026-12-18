package service

import (
	"os"
	"path/filepath"
	"slices"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
)

// A saved file that cannot be read no longer stops the core at every start
// (the service restarted it every 30 s for ever and the app could only say
// it was not running): the file is set aside, the core starts without it,
// and the status says what was reset.
func TestDamagedStateFilesAreSetAside(t *testing.T) {
	t.Parallel()
	dir := t.TempDir()
	for _, name := range []string{deviceFile, serverFile, localFile} {
		// Half a write: what a power cut leaves on a file system that lost
		// the rename's order.
		if err := os.WriteFile(filepath.Join(dir, name), []byte(`{"panel_base": "https://relay.exa`), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	svc, err := New(Options{StateDir: dir, Platform: configgen.Windows, BuildMesh: stubMeshBuild})
	if err != nil {
		t.Fatalf("a damaged file must not stop the core: %v", err)
	}
	st := svc.Status()
	want := []string{StateDevice, StateRelayConfig, StateSettings}
	if !slices.Equal(st.StateReset, want) {
		t.Fatalf("StateReset = %v, want %v", st.StateReset, want)
	}
	if st.Enrolled {
		t.Fatal("without a readable config the device is not enrolled")
	}
	if got, def := svc.Settings(), contract.DefaultLocalSettings(); got.KillSwitch != def.KillSwitch || got.AutoConnect != def.AutoConnect {
		t.Fatalf("the settings start from the defaults: %+v", got)
	}
	for _, name := range []string{deviceFile, serverFile, localFile} {
		if _, err := os.Stat(filepath.Join(dir, name+".damaged")); err != nil {
			t.Fatalf("%s is kept for support: %v", name, err)
		}
		if _, err := os.Stat(filepath.Join(dir, name)); !os.IsNotExist(err) {
			t.Fatalf("%s is moved out of the way: %v", name, err)
		}
	}

	// The next save writes a good file; the next start reads it and says
	// nothing was reset.
	next := svc.Settings()
	next.AutoConnect = false
	if err := svc.UpdateSettings(t.Context(), next); err != nil {
		t.Fatal(err)
	}
	again, err := New(Options{StateDir: dir, Platform: configgen.Windows, BuildMesh: stubMeshBuild})
	if err != nil {
		t.Fatal(err)
	}
	if st := again.Status(); len(st.StateReset) != 0 || again.Settings().AutoConnect {
		t.Fatalf("after a good save: StateReset %v, AutoConnect %v", st.StateReset, again.Settings().AutoConnect)
	}
}

// A device identity that reads as JSON but has no token is damaged too.
func TestDeviceWithoutTokenIsSetAside(t *testing.T) {
	t.Parallel()
	dir := t.TempDir()
	if err := os.WriteFile(filepath.Join(dir, deviceFile), []byte(`{"panel_base":"https://relay.example","id":"d1"}`), 0o600); err != nil {
		t.Fatal(err)
	}
	svc, err := New(Options{StateDir: dir, Platform: configgen.Windows, BuildMesh: stubMeshBuild})
	if err != nil {
		t.Fatal(err)
	}
	if st := svc.Status(); !slices.Equal(st.StateReset, []string{StateDevice}) {
		t.Fatalf("StateReset = %v", st.StateReset)
	}
}

// A refresh that failed is tried again within a minute, then less often,
// never less often than the hourly refresh; one that worked waits the hour.
func TestRefreshRetriesAfterAFailure(t *testing.T) {
	t.Parallel()
	if got := refreshDelay(0); got != refreshInterval {
		t.Fatalf("after a refresh that worked: %v", got)
	}
	prev := time.Duration(0)
	for fails := 1; fails <= 10; fails++ {
		got := refreshDelay(fails)
		if got < prev || got > refreshInterval || got <= 0 {
			t.Fatalf("after %d failures: %v (before %v)", fails, got, prev)
		}
		prev = got
	}
	if refreshDelay(1) > time.Minute {
		t.Fatalf("the first retry waits %v", refreshDelay(1))
	}
}

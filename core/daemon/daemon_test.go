package daemon

import (
	"context"
	"encoding/json"
	"errors"
	"net"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"runtime/debug"
	"slices"
	"strconv"
	"strings"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/access"
	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/crashreport"
)

// iOS (FixedPort): a second core on a taken port gives up before it writes
// a token: the packet tunnel tries again and again while the app's core
// still holds the port, and the app must keep reading the token that
// works.
func TestRunOnTakenFixedPortLeavesTheToken(t *testing.T) {
	taken, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer taken.Close()
	dir := t.TempDir()
	accessPath := filepath.Join(dir, access.FileName)
	if err := os.WriteFile(accessPath, []byte(`{"port": 1, "token": "working"}`), 0o600); err != nil {
		t.Fatal(err)
	}

	err = Run(context.Background(), Options{StateDir: dir, Listen: taken.Addr().String(), FixedPort: true,
		Platform: configgen.IOS, Small: true})
	if err == nil {
		t.Fatal("Run on a taken port returned no error")
	}
	got, err := os.ReadFile(accessPath)
	if err != nil || string(got) != `{"port": 1, "token": "working"}` {
		t.Fatalf("access file = %q, %v; want it untouched", got, err)
	}
}

// releaseCrashLog lets the test's folder go: Run sends crash output to
// crash.log in it for the life of the process.
func releaseCrashLog(t *testing.T) {
	t.Cleanup(func() { _ = debug.SetCrashOutput(nil, debug.CrashOptions{}) })
}

// startCore runs a core on dir until the test ends and returns the API's
// address.
func startCore(t *testing.T, dir, listen string) string {
	t.Helper()
	releaseCrashLog(t)
	ctx, cancel := context.WithCancel(context.Background())
	ready := make(chan string, 1)
	done := make(chan error, 1)
	go func() {
		done <- Run(ctx, Options{StateDir: dir, Listen: listen, Platform: configgen.Android, Small: true,
			Ready: func(addr string) { ready <- addr }})
	}()
	t.Cleanup(func() {
		cancel()
		<-done
	})
	select {
	case addr := <-ready:
		return addr
	case err := <-done:
		t.Fatalf("Run: %v", err)
	case <-time.After(30 * time.Second):
		t.Fatal("the core did not start")
	}
	return ""
}

// The healer's last step: Run ends as after a stop, but with an error, for
// whoever runs the core to start it again.
func TestRunEndsWithAnErrorToBeStartedAgain(t *testing.T) {
	dir := t.TempDir()
	releaseCrashLog(t)
	readyFile := filepath.Join(dir, "api.ready")
	restart := make(chan struct{}, 1)
	ready := make(chan string, 1)
	done := make(chan error, 1)
	go func() {
		done <- Run(context.Background(), Options{StateDir: dir, Listen: "127.0.0.1:0", Platform: configgen.Android, Small: true,
			ReadyFile: readyFile, StartedAgain: true, restart: restart, Ready: func(addr string) { ready <- addr }})
	}()
	select {
	case <-ready:
	case err := <-done:
		t.Fatalf("Run: %v", err)
	case <-time.After(30 * time.Second):
		t.Fatal("the core did not start")
	}
	restart <- struct{}{}
	select {
	case err := <-done:
		if !errors.Is(err, errRestart) {
			t.Fatalf("Run: %v", err)
		}
	case <-time.After(30 * time.Second):
		t.Fatal("the core did not stop")
	}
	if _, err := os.Stat(readyFile); !errors.Is(err, os.ErrNotExist) {
		t.Fatalf("the ready file stayed: %v", err)
	}
}

// Another program on the core's port (one that took it while the core was
// down, say) does not keep the core from starting: it listens on a free
// port and names it in its access file, written only once the port is
// bound, with a new token. The token file of an older core goes.
func TestRunTakesAFreePortWhenItsOwnIsTaken(t *testing.T) {
	squatter, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer squatter.Close()
	dir := t.TempDir()
	legacy := filepath.Join(dir, access.LegacyTokenFile)
	if err := os.WriteFile(legacy, []byte("old-shared-token"), 0o600); err != nil {
		t.Fatal(err)
	}

	addr := startCore(t, dir, squatter.Addr().String())
	if addr == squatter.Addr().String() {
		t.Fatalf("the core claims the squatter's port %s", addr)
	}
	f, err := access.Read(filepath.Join(dir, access.FileName))
	if err != nil {
		t.Fatal(err)
	}
	if want := addr[strings.LastIndex(addr, ":")+1:]; strconv.Itoa(f.Port) != want {
		t.Fatalf("the access file names port %d, the core listens on %s", f.Port, addr)
	}
	if _, err := os.Stat(legacy); !os.IsNotExist(err) {
		t.Fatalf("the old token file stayed: %v", err)
	}
	status := func(token string) int {
		req, _ := http.NewRequest("GET", "http://"+addr+"/v1/status", nil)
		req.Header.Set("Authorization", "Bearer "+token)
		resp, err := http.DefaultClient.Do(req)
		if err != nil {
			t.Fatal(err)
		}
		resp.Body.Close()
		return resp.StatusCode
	}
	if code := status(f.Token); code != http.StatusOK {
		t.Fatalf("the access file's token: %d", code)
	}
	if code := status("old-shared-token"); code != http.StatusUnauthorized {
		t.Fatalf("the old token: %d", code)
	}

	// A second core on the same state gives up, whatever port it has.
	err = Run(context.Background(), Options{StateDir: dir, Listen: "127.0.0.1:0", Platform: configgen.Android, Small: true})
	if !errors.Is(err, errStateBusy) {
		t.Fatalf("a second core on the same state: %v", err)
	}
	if again, _ := access.Read(filepath.Join(dir, access.FileName)); again != f {
		t.Fatalf("the second core touched the access file: %+v", again)
	}
}

// The Windows service: Access is called with the bound port, its
// authorizer decides, and its stop runs when the core stops.
func TestRunAccessGetsThePort(t *testing.T) {
	dir := t.TempDir()
	releaseCrashLog(t)
	var gotPort int
	stopped := make(chan struct{})
	ctx, cancel := context.WithCancel(context.Background())
	ready := make(chan string, 1)
	done := make(chan error, 1)
	go func() {
		done <- Run(ctx, Options{StateDir: dir, Listen: "127.0.0.1:0", Platform: configgen.Android, Small: true,
			Ready: func(addr string) { ready <- addr }, ReadyFile: filepath.Join(dir, "api.ready"),
			Access: func(port int) (access.Authorizer, func(), error) {
				gotPort = port
				return access.Single("per-user"), func() { close(stopped) }, nil
			}})
	}()
	addr := <-ready
	if !strings.HasSuffix(addr, ":"+strconv.Itoa(gotPort)) {
		t.Fatalf("Access got port %d, the core listens on %s", gotPort, addr)
	}
	if _, err := os.Stat(filepath.Join(dir, access.FileName)); !os.IsNotExist(err) {
		t.Fatalf("the service's core wrote a shared access file: %v", err)
	}
	// The installer waits for the ready file.
	if got, err := os.ReadFile(filepath.Join(dir, "api.ready")); err != nil || strings.TrimSpace(string(got)) != strconv.Itoa(gotPort) {
		t.Fatalf("ready file: %q %v", got, err)
	}
	cancel()
	if err := <-done; err != nil {
		t.Fatal(err)
	}
	if _, err := os.Stat(filepath.Join(dir, "api.ready")); !os.IsNotExist(err) {
		t.Fatalf("the ready file stayed after the stop: %v", err)
	}
	select {
	case <-stopped:
	default:
		t.Fatal("the access files were not taken back at the stop")
	}
}

// A server install stays one: the core refuses a VPN on the first run and
// on a later run started without the option.
func TestAServerStaysAServer(t *testing.T) {
	dir := t.TempDir()
	releaseCrashLog(t)
	for _, server := range []bool{true, false} {
		ctx, cancel := context.WithCancel(context.Background())
		ready := make(chan string, 1)
		done := make(chan error, 1)
		go func() {
			done <- Run(ctx, Options{StateDir: dir, Listen: "127.0.0.1:0", Platform: configgen.Linux, Small: true,
				Server: server, Ready: func(addr string) { ready <- addr },
				Access: func(int) (access.Authorizer, func(), error) { return access.Single("t"), func() {}, nil }})
		}()
		var addr string
		select {
		case addr = <-ready:
		case err := <-done:
			t.Fatalf("server %v: the core did not start: %v", server, err)
		}
		req, _ := http.NewRequest(http.MethodPost, "http://"+addr+"/v1/connect", nil)
		req.Header.Set("Authorization", "Bearer t")
		resp, err := http.DefaultClient.Do(req)
		if err != nil {
			t.Fatal(err)
		}
		resp.Body.Close()
		if resp.StatusCode != http.StatusConflict {
			t.Errorf("server %v: connect answered %d, want 409", server, resp.StatusCode)
		}
		cancel()
		if err := <-done; err != nil {
			t.Fatal(err)
		}
	}
}

// A start finds the crash of the run before it once: the report is made and
// the new start mark closes that run, so the next start finds nothing.
func TestAStartKeepsTheLastRunsCrashOnce(t *testing.T) {
	dir := t.TempDir()
	releaseCrashLog(t) // after TempDir: cleanups run last first
	crashLog := filepath.Join(dir, CrashLog)
	before := crashreport.StartMark(time.Now().Add(-time.Hour), "0.7.0") + "panic: something broke\n"
	if err := os.WriteFile(crashLog, []byte(before), 0o600); err != nil {
		t.Fatal(err)
	}
	keepCrashes(dir)
	reports := crashreport.List(dir)
	if len(reports) != 1 {
		t.Fatalf("%d reports after a crash, want 1", len(reports))
	}
	got, _ := os.ReadFile(crashLog)
	if !strings.HasPrefix(string(got), before) || !strings.Contains(string(got)[len(before):], "== core started ") {
		t.Fatalf("crash.log has no new start mark:\n%s", got)
	}
	keepCrashes(dir)
	if n := crashreport.Count(dir); n != 1 {
		t.Fatalf("%d reports after a clean run, want 1", n)
	}
}

// A real crash, end to end: a child process sends its crash output where a
// core does and dies of a panic in a goroutine; the next start finds it and
// keeps it as a report with the panic and the end of the core log.
func TestARealCrashBecomesAReport(t *testing.T) {
	if dir := os.Getenv("NEARSPAN_TEST_CRASH_DIR"); dir != "" {
		keepCrashes(dir)
		done := make(chan struct{})
		go func() {
			var routes []string
			_ = routes[3] // index out of range: an unrecovered panic
			close(done)
		}()
		<-done
		return
	}
	dir := t.TempDir()
	if err := os.WriteFile(filepath.Join(dir, "core.log"), []byte("core: the line before the crash\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	cmd := exec.Command(os.Args[0], "-test.run=^TestARealCrashBecomesAReport$", "-test.count=1")
	cmd.Env = append(os.Environ(), "NEARSPAN_TEST_CRASH_DIR="+dir)
	out, err := cmd.CombinedOutput()
	if err == nil {
		t.Fatalf("the child did not crash:\n%s", out)
	}
	releaseCrashLog(t)
	keepCrashes(dir)
	reports := crashreport.List(dir)
	if len(reports) != 1 {
		t.Fatalf("%d reports after a real crash, want 1; child said:\n%s", len(reports), out)
	}
	r, err := crashreport.Read(dir, reports[0].ID)
	if err != nil {
		t.Fatal(err)
	}
	for _, want := range []string{"panic: runtime error: index out of range [3] with length 0", "goroutine ", "TestARealCrashBecomesAReport", "core: the line before the crash"} {
		if !strings.Contains(r.Text, want) {
			t.Errorf("the report has no %q:\n%s", want, r.Text)
		}
	}
}

// The tick taken off in the Windows installer turned the statistics off
// before any window was there: the first answer with the settings names the
// number they went under, and nothing in the state folder does.
func TestTheInstallersNoLeavesThePreviousNumberForTheApp(t *testing.T) {
	dir, setup := t.TempDir(), t.TempDir()
	releaseCrashLog(t)
	const old = "6f1c2f0e-3a67-4d53-9a3c-0d8a4f5e7b21"
	for path, text := range map[string]string{
		filepath.Join(dir, "install-id"):          old + "\n",
		filepath.Join(dir, "local-settings.json"): `{"statistics.enabled": true, "statistics.asked": "2026-12-16"}`,
		filepath.Join(setup, "setup-choice.json"): `{"statistics": false, "written_at": 1798500000}`,
	} {
		if err := os.WriteFile(path, []byte(text), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	type settings struct {
		On       bool     `json:"statistics.enabled"`
		ID       string   `json:"install_id"`
		Previous []string `json:"previous_install_ids"`
	}
	// The service starts twice: the second start has nothing to say.
	for run, want := range [][]string{{old}, nil} {
		ctx, cancel := context.WithCancel(context.Background())
		ready := make(chan string, 1)
		done := make(chan error, 1)
		go func() {
			done <- Run(ctx, Options{StateDir: dir, SetupDir: setup, Listen: "127.0.0.1:0", Platform: configgen.Android,
				Small: true, Ready: func(addr string) { ready <- addr },
				Access: func(int) (access.Authorizer, func(), error) { return access.Single("t"), func() {}, nil }})
		}()
		var addr string
		select {
		case addr = <-ready:
		case err := <-done:
			t.Fatalf("run %d: the core did not start: %v", run, err)
		}
		req, _ := http.NewRequest(http.MethodGet, "http://"+addr+"/v1/settings", nil)
		req.Header.Set("Authorization", "Bearer t")
		resp, err := http.DefaultClient.Do(req)
		if err != nil {
			t.Fatal(err)
		}
		var got settings
		err = json.NewDecoder(resp.Body).Decode(&got)
		resp.Body.Close()
		if err != nil || got.On || got.ID == "" || got.ID == old || !slices.Equal(got.Previous, want) {
			t.Errorf("run %d: %+v %v; want the statistics off, a new number and %v before it", run, got, err, want)
		}
		cancel()
		if err := <-done; err != nil {
			t.Fatal(err)
		}
	}
	files, err := os.ReadDir(dir)
	if err != nil {
		t.Fatal(err)
	}
	for _, f := range files {
		if data, err := os.ReadFile(filepath.Join(dir, f.Name())); err == nil && strings.Contains(string(data), old) {
			t.Errorf("the previous number is in %s", f.Name())
		}
	}
}

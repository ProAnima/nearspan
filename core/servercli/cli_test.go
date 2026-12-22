package servercli

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/access"
	"github.com/ProAnima/nearspan/core/api"
	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/preflight"
	"github.com/ProAnima/nearspan/core/service"
	"github.com/ProAnima/nearspan/core/update"
)

const (
	token  = "0123456789abcdef0123456789abcdef"
	secret = "7KQ4-PX2M"
	relay  = "https://relay.example.com"
)

// fakeService answers the local API from what a test puts in it, and keeps
// what the commands changed.
type fakeService struct {
	mu     sync.Mutex
	status service.Status
	enroll service.EnrollmentInfo
	mesh   service.MeshInfo
	update update.Status
	// listed: the relay was not told that this machine left.
	listed bool
	// refuse is the answer to every change.
	refuse *refusal
	calls  []string
	bodies map[string]map[string]any
	// after runs at a change, with the lock held.
	after func(call string)
}

func newFake() *fakeService {
	return &fakeService{
		status: service.Status{ServerMode: true},
		mesh:   service.MeshInfo{State: "stopped", Network: "none"},
		update: update.Status{Current: "1.0.3", State: update.StateIdle, Enabled: true},
		bodies: map[string]map[string]any{},
	}
}

// joined puts the machine in the relay's network.
func (f *fakeService) joined() {
	f.status.Enrolled, f.status.MeshOnly, f.status.MachineCopied = true, true, false
	f.status.Device.Name = "pve-1"
	f.enroll = service.EnrollmentInfo{PanelBase: relay, DeviceID: "dev_1"}
	f.mesh = service.MeshInfo{State: "Running", Online: true, Network: "relay", ControlURL: "https://hs.example.com", Devices: []service.Device{
		{Name: "pve-1", IPs: []string{"100.64.0.7", "fd7a:115c:a1e0::7"}, Self: true, Online: true},
		{Name: "nas\x1b[2J", IPs: []string{"100.64.0.8"}, OS: "linux", Online: true},
	}}
}

func (f *fakeService) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	f.mu.Lock()
	defer f.mu.Unlock()
	answer := func(status int, v any) {
		w.WriteHeader(status)
		_ = json.NewEncoder(w).Encode(v)
	}
	if r.Header.Get("Authorization") != "Bearer "+token {
		answer(http.StatusUnauthorized, map[string]string{"error": "unauthorized"})
		return
	}
	call := r.Method + " " + r.URL.Path
	switch call {
	case "GET /v1/status":
		answer(http.StatusOK, f.status)
	case "GET /v1/enrollment":
		answer(http.StatusOK, f.enroll)
	case "GET /v1/devices":
		answer(http.StatusOK, f.mesh)
	case "GET /v1/update":
		answer(http.StatusOK, f.update)
	default:
		f.calls = append(f.calls, call)
		body := map[string]any{}
		_ = json.NewDecoder(r.Body).Decode(&body)
		f.bodies[call] = body
		if f.refuse != nil {
			answer(f.refuse.status, map[string]string{"error": f.refuse.message, "code": f.refuse.code})
			return
		}
		if f.after != nil {
			f.after(call)
		}
		answer(http.StatusOK, map[string]bool{"still_listed": f.listed})
	}
}

type result struct {
	code     int
	out, err string
}

// envFor finds the service h answers for.
func envFor(t *testing.T, h http.Handler) Env {
	t.Helper()
	srv := httptest.NewServer(h)
	t.Cleanup(srv.Close)
	u, _ := url.Parse(srv.URL)
	port, _ := strconv.Atoi(u.Port())
	file := filepath.Join(t.TempDir(), "0.json")
	if err := access.WriteOwnerOnly(file, access.File{Port: port, Token: token}); err != nil {
		t.Fatal(err)
	}
	return Env{
		AccessFiles: []string{filepath.Join(t.TempDir(), "missing.json"), file},
		In:          strings.NewReader(""), Poll: time.Millisecond, ServiceWait: 20 * time.Millisecond,
		Session: func() string { return "" },
	}
}

func run(t *testing.T, env Env, line ...string) result {
	t.Helper()
	var out, errs bytes.Buffer
	env.Out, env.Err = &out, &errs
	code := Run(context.Background(), line[0], line[1:], env)
	r := result{code, out.String(), errs.String()}
	if strings.Contains(r.out+r.err, secret) {
		t.Errorf("%v printed the key: %+v", line, r)
	}
	return r
}

func (r result) want(t *testing.T, what string, code int, texts ...string) {
	t.Helper()
	if r.code != code {
		t.Errorf("%s: exit code %d, want %d\nout: %s\nerr: %s", what, r.code, code, r.out, r.err)
	}
	for _, text := range texts {
		if !strings.Contains(r.out+r.err, text) {
			t.Errorf("%s: no %q in\nout: %s\nerr: %s", what, text, r.out, r.err)
		}
	}
}

// The key comes from standard input, a file or the terminal, alone or in a
// link, and goes to the service as it is.
func TestJoin(t *testing.T) {
	file := filepath.Join(t.TempDir(), "key")
	if err := os.WriteFile(file, []byte("nearspan://enroll?server=relay.example.com&code="+secret+"&via=203.0.113.7:443\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	for name, c := range map[string]struct {
		line []string
		in   string
		tty  bool
		via  int
	}{
		"standard input": {line: []string{"join", "--server", "relay.example.com"}, in: secret + "\n"},
		"dash":           {line: []string{"join", "--key-file", "-"}, in: secret + "@relay.example.com\n"},
		"a file":         {line: []string{"join", "--key-file", file, "--via", "ingress.example.com:443"}, via: 2},
		"the terminal":   {line: []string{"join", "--server", relay + "/"}, tty: true},
	} {
		t.Run(name, func(t *testing.T) {
			f := newFake()
			f.after = func(string) { f.joined() }
			env := envFor(t, f)
			env.In, env.Terminal = strings.NewReader(c.in), c.tty
			env.Secret = func(context.Context) (string, error) { return secret, nil }
			r := run(t, env, append(c.line, "--name", "pve-1")...)
			r.want(t, "join", ExitOK, "running", "100.64.0.7", "pve-1", relay)
			body := f.bodies["POST /v1/enroll"]
			via, _ := body["via"].([]any)
			if body["code"] != secret || body["server"] != relay || body["name"] != "pve-1" || len(via) != c.via {
				t.Errorf("the service got %v", body)
			}
		})
	}
}

func TestJoinRefusals(t *testing.T) {
	env := func(f *fakeService) Env {
		e := envFor(t, f)
		e.In = strings.NewReader(secret)
		return e
	}
	// The command line is not a place for a key.
	f := newFake()
	run(t, env(f), "join", "--server", "relay.example.com", secret).want(t, "a key as an argument", ExitUsage, "--key-file")
	run(t, env(f), "join").want(t, "no server", ExitUsage, "--server")
	run(t, env(f), "join", "--server", "ftp://x").want(t, "a wrong server", ExitUsage)
	run(t, env(f), "join", "--nonsense").want(t, "an unknown option", ExitUsage)
	run(t, env(f), "join", "--headscale", "http://hs.example.com").want(t, "headscale over http", ExitUsage, "https")
	run(t, env(f), "join", "--headscale", "https://hs.example.com", "--server", "x").want(t, "two networks", ExitUsage)
	run(t, env(f), "join", "--same-machine", "--key-file", "x").want(t, "a key for the same machine", ExitUsage)
	run(t, env(f), "join", "--key-file", filepath.Join(t.TempDir(), "none"), "--server", relay).want(t, "no file", ExitError)
	e := env(f)
	e.In = strings.NewReader(secret + "@other.example.com")
	run(t, e, "join", "--server", "relay.example.com").want(t, "a link of another relay", ExitUsage, "other.example.com")
	if len(f.calls) != 0 {
		t.Errorf("a refused command reached the service: %v", f.calls)
	}
	// An ordinary install could turn its VPN on after the next restart.
	f = newFake()
	f.status.ServerMode = false
	for _, cmd := range []string{"join", "leave", "update"} {
		run(t, env(f), cmd).want(t, cmd+" on an ordinary install", ExitError, "nearspan-server")
	}
	if len(f.calls) != 0 {
		t.Errorf("a refused command reached the service: %v", f.calls)
	}
	// The relay's refusals say what to do.
	for code, text := range map[string]string{
		"invalid_code": "10 minutes", "device_limit": "remove one", "rate_limited": "wait", "panel_unavailable": "cannot be reached",
		"inactive": "expired", "other": "as the service said it",
	} {
		f = newFake()
		f.refuse = &refusal{status: http.StatusBadRequest, code: code, message: "as the service said it"}
		run(t, env(f), "join", "--server", "relay.example.com").want(t, code, ExitError, text)
	}
	// Joined, but the network does not come up.
	f = newFake()
	f.after = func(string) { f.joined(); f.mesh.State, f.mesh.Devices = "Starting", nil }
	run(t, env(f), "join", "--server", "relay.example.com", "--wait", "5ms").want(t, "not up", ExitNotUp, "keeps trying")
	// Removed in the panel, which the service hears of only while join waits.
	f = newFake()
	f.joined()
	f.mesh.State, f.mesh.Devices = "Starting", nil
	e = env(f)
	time.AfterFunc(50*time.Millisecond, func() { f.mu.Lock(); f.enroll.Revoked = true; f.mu.Unlock() })
	run(t, e, "join", "--server", relay, "--wait", "1m").want(t, "removed meanwhile", ExitNotUp, "removed this machine", "run join again")
}

// A script may run join again: a machine that is in the network stays in
// it, and the key is not spent.
func TestJoinAgain(t *testing.T) {
	env := func(f *fakeService) Env {
		e := envFor(t, f)
		e.In = strings.NewReader(secret)
		return e
	}
	f := newFake()
	f.joined()
	for _, line := range [][]string{{"join"}, {"join", "--server", "relay.example.com"}} {
		run(t, env(f), line...).want(t, "again", ExitOK, "already", "running")
	}
	run(t, env(f), "join", "--server", "other.example.com").want(t, "another relay", ExitError, "leave")
	run(t, env(f), "join", "--headscale", "https://hs.example.com").want(t, "a Headscale over a relay", ExitError, "leave")
	if len(f.calls) != 0 {
		t.Errorf("a machine in the network was enrolled again: %v", f.calls)
	}
	// A network that wants a new key, a relay that removed the machine, and
	// a copy take one.
	for name, change := range map[string]func(){
		"an expired node": func() { f.mesh.State, f.mesh.NeedsKey = "NeedsLogin", true },
		"removed":         func() { f.enroll.Revoked = true },
		"a copy":          func() { f.status.MachineCopied = true },
	} {
		f = newFake()
		f.joined()
		change()
		f.after = func(string) { f.joined() }
		run(t, env(f), "join", "--server", "relay.example.com").want(t, name, ExitOK, "running")
		if f.bodies["POST /v1/enroll"]["code"] != secret {
			t.Errorf("%s: the key was not used: %v", name, f.calls)
		}
	}
	// One whose server was not reached yet does not: its key is good.
	f = newFake()
	f.joined()
	f.mesh.State, f.mesh.SignInError = "NeedsLogin", "fetch control key: no such host"
	run(t, env(f), "join", "--server", "relay.example.com", "--wait", "1ms").
		want(t, "not reached", ExitNotUp, "already", "starting", "no such host", "keeps trying")
	if len(f.calls) != 0 {
		t.Errorf("a good key was replaced: %v", f.calls)
	}
	// The network's server refused what the relay gave for the key.
	f = newFake()
	f.after = func(string) {
		f.joined()
		f.mesh.State, f.mesh.NeedsKey, f.mesh.SignInError = "NeedsLogin", true, "invalid pre auth key"
	}
	run(t, env(f), "join", "--server", "relay.example.com", "--wait", "1ms").
		want(t, "refused", ExitNotUp, "waiting for a new key", "refused this machine: invalid pre auth key", "with a new key")
}

func TestJoinHeadscale(t *testing.T) {
	f := newFake()
	f.after = func(string) {
		f.joined()
		f.enroll = service.EnrollmentInfo{}
		f.mesh.Network, f.mesh.ControlURL = "headscale", "https://hs.example.com"
	}
	env := envFor(t, f)
	env.In = strings.NewReader("hskey-auth-example\n")
	run(t, env, "join", "--headscale", "https://hs.example.com").want(t, "headscale", ExitOK, "headscale https://hs.example.com")
	body := f.bodies["PUT /v1/network"]
	if body["kind"] != "headscale" || body["control_url"] != "https://hs.example.com" || body["auth_key"] != "hskey-auth-example" {
		t.Errorf("the service got %v", body)
	}
	env.In = strings.NewReader("hskey-auth-example\n")
	run(t, env, "join", "--headscale", "https://hs.example.com/").want(t, "again", ExitOK, "already")
	if len(f.calls) != 1 {
		t.Errorf("joined twice: %v", f.calls)
	}
}

func TestACopySaysSoAndCanBeConfirmed(t *testing.T) {
	f := newFake()
	f.joined()
	f.status.MachineCopied, f.status.MeshOnly = true, false
	f.mesh.State, f.mesh.Devices = "stopped", nil
	f.after = func(string) { f.joined() }
	env := envFor(t, f)
	run(t, env, "status").want(t, "status of a copy", ExitNotUp, "copy", "--same-machine")
	run(t, env, "join", "--same-machine").want(t, "the same machine", ExitOK, "running")
	run(t, env, "join", "--same-machine").want(t, "nothing to confirm", ExitOK, "nothing to confirm")
	if len(f.calls) != 1 || f.calls[0] != "POST /v1/machine/confirm" {
		t.Errorf("calls: %v", f.calls)
	}
}

func TestStatus(t *testing.T) {
	f := newFake()
	env := envFor(t, f)
	run(t, env, "status").want(t, "not joined", ExitNotUp, "not joined", "1.0.3", "no VPN")

	f.joined()
	f.update.State, f.update.Latest = update.StateReady, "1.0.4"
	r := run(t, env, "status")
	r.want(t, "joined", ExitOK, "running", "100.64.0.7, fd7a:115c:a1e0::7", "nas", "1.0.4 is ready")
	if strings.Contains(r.out, "\x1b") {
		t.Errorf("another machine's name reaches the terminal as it is: %q", r.out)
	}
	r = run(t, env, "status", "--json")
	r.want(t, "json", ExitOK)
	var got Report
	if err := json.Unmarshal([]byte(r.out), &got); err != nil {
		t.Fatal(err)
	}
	if !got.ServerMode || !got.Joined || !got.Running || got.Name != "pve-1" || got.Network.Server != relay ||
		len(got.Addresses) != 2 || len(got.Devices) != 1 || got.Update != "1.0.4" || got.Version != "1.0.3" {
		t.Errorf("the report: %+v", got)
	}

	f.mesh.State, f.mesh.Devices, f.status.MeshError = "Starting", nil, "no way to the control server"
	run(t, env, "status").want(t, "not up", ExitNotUp, "starting", "no way to the control server")
	f.enroll.Revoked = true
	run(t, env, "status").want(t, "removed", ExitNotUp, "removed from the relay")
	// In a Headscale of its own since: the relay's word is an old story.
	before := f.mesh
	f.mesh = service.MeshInfo{State: "Running", Online: true, Network: "headscale", ControlURL: "https://hs.example.com",
		Devices: []service.Device{{Name: "pve-1", IPs: []string{"100.64.0.7"}, Self: true, Online: true}}}
	run(t, env, "status").want(t, "its own network", ExitOK, "headscale https://hs.example.com", "running")
	f.mesh = before

	// No service.
	env.AccessFiles = env.AccessFiles[:1]
	run(t, env, "status").want(t, "no service", ExitNotRunning, "not running")
	run(t, env, "join", "--server", "relay.example.com").want(t, "no service", ExitNotRunning, "Waiting")
	run(t, env, "status", "extra").want(t, "an argument", ExitUsage)
	run(t, env, "nonsense").want(t, "an unknown command", ExitUsage)
}

func TestLeave(t *testing.T) {
	f := newFake()
	env := envFor(t, f)
	run(t, env, "leave").want(t, "in no network", ExitOK, "no private network")
	f.joined()
	run(t, env, "leave").want(t, "nobody to ask", ExitUsage, "--yes")
	env.Terminal, env.In = true, strings.NewReader("\n")
	run(t, env, "leave").want(t, "not confirmed", ExitError, "cancelled")
	if len(f.calls) != 0 {
		t.Fatalf("left without a yes: %v", f.calls)
	}
	env.In = strings.NewReader("y\n")
	env.Session = func() string { return "100.64.0.9 51000 100.64.0.7 22" }
	f.listed = true
	run(t, env, "leave").want(t, "over the network itself", ExitOK, "cut off", "Left", `remove "pve-1"`)
	f.listed = false
	env.Terminal = false
	env.Session = func() string { return "192.0.2.9 51000 192.0.2.7 22" }
	r := run(t, env, "leave", "--yes")
	r.want(t, "by a script", ExitOK, "Left")
	if strings.Contains(r.err, "still lists") {
		t.Errorf("the relay was told: %s", r.err)
	}
	if strings.Contains(r.err, "cut off") {
		t.Errorf("a session over the LAN is not cut off: %s", r.err)
	}
	if len(f.calls) != 2 || f.calls[1] != "POST /v1/leave" {
		t.Errorf("calls: %v", f.calls)
	}
}

// A key file that waits is not the business of leave: it may be for the next
// network. Whoever leaves is told that the service will use it.
func TestLeaveNamesTheKeyFileThatWaits(t *testing.T) {
	f := newFake()
	env := envFor(t, f)
	env.JoinFile = filepath.Join(t.TempDir(), "join")
	r := run(t, env, "leave")
	if strings.Contains(r.err, env.JoinFile) {
		t.Errorf("no file is there: %s", r.err)
	}
	if err := os.WriteFile(env.JoinFile, []byte(secret), 0o600); err != nil {
		t.Fatal(err)
	}
	run(t, env, "leave").want(t, "in no network", ExitOK, "no private network", env.JoinFile)
	f.joined()
	r = run(t, env, "leave", "--yes")
	r.want(t, "in a network", ExitOK, "Left", env.JoinFile)
	if strings.Contains(r.out+r.err, secret) {
		t.Errorf("the key is shown: %s", r.err)
	}
	if _, err := os.Stat(env.JoinFile); err != nil {
		t.Errorf("the file is gone: %v", err)
	}
}

// Ctrl+C at a question is a no, also when a yes is typed after it.
func TestCtrlCIsANo(t *testing.T) {
	for _, name := range []string{"leave", "prepare-template"} {
		f := newFake()
		f.joined()
		env := envFor(t, f)
		env.Terminal, env.StateDir = true, t.TempDir()
		env.Systemctl = func(string) error { t.Errorf("%s: the service was stopped", name); return nil }
		in, typed, err := os.Pipe()
		if err != nil {
			t.Fatal(err)
		}
		env.In = in
		var out bytes.Buffer
		env.Out, env.Err = &out, &out
		ctx, interrupt := context.WithCancel(context.Background())
		done := make(chan int, 1)
		go func() { done <- Run(ctx, name, nil, env) }()
		time.Sleep(100 * time.Millisecond)
		interrupt()
		select {
		case code := <-done:
			if code != ExitError || !strings.Contains(out.String(), "cancelled") || len(f.calls) != 0 {
				t.Errorf("%s: %d %s %v", name, code, out.String(), f.calls)
			}
		case <-time.After(5 * time.Second):
			t.Errorf("%s: still waiting for an answer", name)
		}
		_, _ = typed.WriteString("y\n")
		_ = typed.Close()
		if _, err := os.Stat(env.StateDir); err != nil {
			t.Errorf("%s: %v", name, err)
		}
		// With --yes as well: stopped before anything was done.
		env.In = strings.NewReader("")
		if code := Run(ctx, name, []string{"--yes"}, env); code != ExitError || len(f.calls) != 0 {
			t.Errorf("%s --yes: %d %v", name, code, f.calls)
		}
	}
}

// Over ssh without a terminal nobody ends the input: Enter ends the key.
func TestTheKeyEndsWithItsLine(t *testing.T) {
	f := newFake()
	f.after = func(string) { f.joined() }
	env := envFor(t, f)
	in, typed, err := os.Pipe()
	if err != nil {
		t.Fatal(err)
	}
	defer typed.Close()
	env.In = in
	if _, err := typed.WriteString("\n" + secret + "@relay.example.com\n"); err != nil {
		t.Fatal(err)
	}
	done := make(chan result, 1)
	go func() { done <- run(t, env, "join") }()
	select {
	case r := <-done:
		r.want(t, "a key typed over ssh", ExitOK, "standard input")
		if body := f.bodies["POST /v1/enroll"]; body["code"] != secret || body["server"] != relay {
			t.Errorf("the service got %v", body)
		}
	case <-time.After(10 * time.Second):
		t.Fatal("still waiting for the end of the input")
	}
}

// A second update while the first one installs follows it.
func TestUpdateFollowsAnInstall(t *testing.T) {
	f := newFake()
	f.update = update.Status{Current: "1.0.3", Latest: "1.0.4", State: update.StateInstalling, Enabled: true}
	env := envFor(t, f)
	run(t, env, "update", "--check").want(t, "a look", ExitOK, "1.0.4 is being installed")
	time.AfterFunc(100*time.Millisecond, func() {
		f.mu.Lock()
		defer f.mu.Unlock()
		f.update.State, f.update.Current = update.StateIdle, "1.0.4"
	})
	run(t, env, "update").want(t, "the install", ExitOK, "being installed already", "1.0.4 is installed")
	if len(f.calls) != 0 {
		t.Errorf("asked for another: %v", f.calls)
	}
}

// Nothing installs a new version but the administrator's `update`.
func TestUpdate(t *testing.T) {
	f := newFake()
	env := envFor(t, f)
	checked := func(state update.State, latest, problem string) func(string) {
		return func(call string) {
			switch call {
			case "POST /v1/update/check":
				f.update.State, f.update.Latest, f.update.Error, f.update.CheckedAt = state, latest, problem, time.Now()
			case "POST /v1/update/install":
				f.update.State, f.update.Current = update.StateIdle, latest
			}
		}
	}
	f.after = checked(update.StateIdle, "", "")
	run(t, env, "update").want(t, "nothing new", ExitOK, "1.0.3 is the latest")
	f.after = checked(update.StateError, "", "the hub is away")
	run(t, env, "update").want(t, "a failed check", ExitError, "the hub is away")
	f.after = checked(update.StateReady, "1.0.4", "")
	run(t, env, "update", "--check").want(t, "only a check", ExitOK, "1.0.4 is ready")
	for _, call := range f.calls {
		if call == "POST /v1/update/install" {
			t.Fatal("a check installed the new version")
		}
	}
	run(t, env, "update").want(t, "the install", ExitOK, "1.0.4 is installed")

	f.update = update.Status{Current: "1.0.4", State: update.StateReady, Latest: "1.0.5", Enabled: true}
	f.after = func(string) { f.update.Error = "the package tool failed" }
	run(t, env, "update").want(t, "a failed install", ExitError, "the package tool failed")
	f.update = update.Status{Current: "dev"}
	run(t, env, "update").want(t, "a developer's build", ExitError, "no updates")
}

func TestPrepareTemplate(t *testing.T) {
	f := newFake()
	f.joined()
	env := envFor(t, f)
	run(t, env, "prepare-template", "--yes").want(t, "no server package", ExitError, "nearspan-server")

	env.StateDir = filepath.Join(t.TempDir(), "state")
	secretFile := filepath.Join(env.StateDir, "mesh", "node.key")
	if err := os.MkdirAll(filepath.Dir(secretFile), 0o700); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(secretFile, []byte("key"), 0o600); err != nil {
		t.Fatal(err)
	}
	var actions []string
	env.Systemctl = func(action string) error {
		actions = append(actions, action)
		if _, err := os.Stat(secretFile); err != nil {
			t.Error("the state went before the service stopped")
		}
		return nil
	}
	run(t, env, "prepare-template").want(t, "nobody to ask", ExitUsage, "--yes")
	stop := env.Systemctl
	env.Systemctl = func(string) error { return errors.New("systemctl failed") }
	run(t, env, "prepare-template", "--yes").want(t, "a service that does not stop", ExitError, "systemctl failed")
	if _, err := os.Stat(secretFile); err != nil {
		t.Fatal("the state of a running service was deleted")
	}
	env.Systemctl, env.Terminal, env.In = stop, true, strings.NewReader("y\n")
	env.Session = func() string { return "100.64.0.9 51000 100.64.0.7 22" }
	run(t, env, "prepare-template").want(t, "a template", ExitOK, "ready to be cloned", relay, "cut off")
	if _, err := os.Stat(env.StateDir); !errors.Is(err, os.ErrNotExist) {
		t.Errorf("the state is still there: %v", err)
	}
	if strings.Join(actions, " ") != "stop" {
		t.Errorf("systemctl: %v", actions)
	}
	env.Terminal, env.Systemctl = false, func(string) error { return nil }
	run(t, env, "prepare-template", "--yes").want(t, "again", ExitOK)

	// A key waiting to be used would be used by the first copy to start.
	env.JoinFile = filepath.Join(t.TempDir(), "join")
	for _, name := range []string{env.JoinFile, env.JoinFile + service.JoinRefusedSuffix} {
		if err := os.WriteFile(name, []byte("x"), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	run(t, env, "prepare-template", "--yes").want(t, "with a key file", ExitOK)
	if left, _ := filepath.Glob(env.JoinFile + "*"); len(left) != 0 {
		t.Errorf("left in the template: %v", left)
	}
}

// What stands in the network's way is said before the key is asked for.
func TestJoinLooksAtTheMachineFirst(t *testing.T) {
	small := preflight.Problem{Code: preflight.SmallMTU, Text: "packets of 1300 bytes"}
	tailscale := preflight.Problem{Code: preflight.Tailscale, Text: "Tailscale runs on this machine", Blocks: true}
	for _, c := range []struct {
		name  string
		found []preflight.Problem
		line  []string
		code  int
		says  string
		calls int
	}{
		{"nothing", nil, []string{"--server", relay}, ExitOK, "running", 1},
		{"a warning", []preflight.Problem{small}, []string{"--server", relay}, ExitOK, "Warning: packets of 1300 bytes", 1},
		{"Tailscale", []preflight.Problem{small, tailscale}, []string{"--server", relay}, ExitError, "the key was not used: Tailscale runs", 0},
		{"Tailscale, Headscale", []preflight.Problem{tailscale}, []string{"--headscale", "https://hs.example.com"}, ExitError, "--force", 0},
		{"Tailscale, forced", []preflight.Problem{tailscale}, []string{"--server", relay, "--force"}, ExitOK, "Warning: Tailscale runs", 1},
	} {
		f := newFake()
		f.after = func(string) { f.joined() }
		env := envFor(t, f)
		asked := false
		env.Terminal = true
		env.Secret = func(context.Context) (string, error) { asked = true; return secret, nil }
		env.Preflight = func() []preflight.Problem { return c.found }
		run(t, env, append([]string{"join"}, c.line...)...).want(t, c.name, c.code, c.says)
		if len(f.calls) != c.calls || asked != (c.calls > 0) {
			t.Errorf("%s: asked for the key %v, calls %v", c.name, asked, f.calls)
		}
		var got Report
		if err := json.Unmarshal([]byte(run(t, env, "status", "--json").out), &got); err != nil || len(got.Warnings) != len(c.found) {
			t.Errorf("%s: warnings in the status: %+v %v", c.name, got.Warnings, err)
		}
	}
}

// The status tells a monitoring script when the relay last answered and what
// became of the key file; a server that sees no other device is well.
func TestStatusOfAServerOnItsOwn(t *testing.T) {
	f := newFake()
	f.joined()
	f.mesh.Devices = f.mesh.Devices[:1]
	f.enroll.LastAnswer = time.Date(2026, 12, 22, 10, 0, 0, 0, time.UTC)
	f.enroll.RefreshError = "the panel is unavailable"
	env := envFor(t, f)
	run(t, env, "status").want(t, "alone", ExitOK, "running", "answered 2026-12-22", "now: the panel is unavailable", "sees no other devices")
	var got Report
	r := run(t, env, "status", "--json")
	if err := json.Unmarshal([]byte(r.out), &got); err != nil {
		t.Fatal(err)
	}
	if !got.Network.RelayAnswered.Equal(f.enroll.LastAnswer) || got.Network.RelayError == "" || got.Network.Error != "" {
		t.Errorf("the relay in the report: %+v", got.Network)
	}
	// Cut off from the network's server: up here, and it says so.
	if !got.Online {
		t.Errorf("not online: %+v", got)
	}
	f.mesh.Online = false
	run(t, env, "status").want(t, "cut off", ExitOK, "running, but the network's server does not answer")
	got = Report{}
	if err := json.Unmarshal([]byte(run(t, env, "status", "--json").out), &got); err != nil || got.Online || !got.Running {
		t.Errorf("cut off: %+v %v", got, err)
	}
	f.enroll.LastAnswer = time.Time{}
	if r = run(t, env, "status", "--json"); strings.Contains(r.out, "relay_answered") {
		t.Errorf("a time for a relay that never answered: %s", r.out)
	}

	f = newFake()
	env = envFor(t, f)
	for state, text := range joinConditions {
		f.enroll.Join = &service.JoinStatus{File: "/var/lib/nearspan-server/join", State: state, Error: "why so"}
		run(t, env, "status").want(t, state, ExitNotUp, text, "why so")
	}
}

// The commands and the real service speak the same language.
func TestCommandsWithTheRealService(t *testing.T) {
	config, err := os.ReadFile("../contract/testdata/panel-config.json")
	if err != nil {
		t.Fatal(err)
	}
	panel := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var body map[string]string
		_ = json.NewDecoder(r.Body).Decode(&body)
		if r.URL.Path != "/client/v1/enroll" || body["code"] != secret || body["platform"] != "linux" {
			w.WriteHeader(http.StatusNotFound)
			_, _ = w.Write([]byte(`{"detail": "Enrollment code is invalid or expired"}`))
			return
		}
		_ = json.NewEncoder(w).Encode(map[string]any{
			"device":       map[string]string{"id": "dev_0123456789abcdef", "name": "pve-1"},
			"device_token": strings.Repeat("t", 43), "mesh_auth_key": "hskey-auth-fixture", "config": json.RawMessage(config),
		})
	}))
	defer panel.Close()
	svc, err := service.New(service.Options{StateDir: t.TempDir(), Platform: configgen.Linux, Server: true,
		MachineIDs: func() map[string]string { return map[string]string{"machine-id": "m-1"} }})
	if err != nil {
		t.Fatal(err)
	}
	env := envFor(t, api.Handler(svc, token))
	run(t, env, "status").want(t, "before", ExitNotUp, "not joined", "no VPN")
	env.In = strings.NewReader("WRONG-KEY")
	run(t, env, "join", "--server", panel.URL).want(t, "a wrong key", ExitError, "did not accept")
	env.In = strings.NewReader(secret)
	// The supervisor does not run here, so the network does not come up.
	run(t, env, "join", "--server", panel.URL, "--wait", "1ms").want(t, "join", ExitNotUp, "relay "+panel.URL, "keeps trying")
	if !svc.Status().Enrolled {
		t.Fatal("not enrolled")
	}
	run(t, env, "join", "--server", panel.URL, "--wait", "1ms").want(t, "again", ExitNotUp, "already")
	run(t, env, "join", "--same-machine", "--wait", "1ms").want(t, "not a copy", ExitNotUp, "nothing to confirm")
	run(t, env, "leave", "--yes").want(t, "leave", ExitOK, "Left")
	if svc.Status().Enrolled {
		t.Fatal("still enrolled")
	}
	run(t, env, "update").want(t, "a developer's build", ExitError, "no updates")
}

package service

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/sagernet/sing-box/adapter"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/engine"
	"github.com/ProAnima/nearspan/core/panel"
	"github.com/ProAnima/nearspan/core/preflight"
)

// serverRelay is a relay that lets servers in, and answers what a test
// tells it to.
type serverRelay struct {
	*httptest.Server
	mu      sync.Mutex
	enrolls []string // the keys it was asked with
	// requests and names are what came with them; tokens is how many devices
	// were let in, leaves how many left. The first device is token-1, the next
	// one token-2 when several is set.
	requests, names []string
	tokens, leaves  int
	several         bool
	// hold, when set, runs before an answer, outside the lock.
	hold func(path string)
	// answer, when set, is the answer to the next enrollments; config the
	// one to a config request (200 with the config when 0).
	answer func(w http.ResponseWriter) bool
	config int
	body   map[string]any
}

func newServerRelay(t *testing.T) *serverRelay {
	t.Helper()
	r := &serverRelay{}
	if err := json.Unmarshal(panelFixture(t), &r.body); err != nil {
		t.Fatal(err)
	}
	r.body["device"].(map[string]any)["kind"] = contract.DeviceServer
	r.Server = httptest.NewServer(r)
	t.Cleanup(r.Close)
	return r
}

func (r *serverRelay) ServeHTTP(w http.ResponseWriter, req *http.Request) {
	r.mu.Lock()
	hold := r.hold
	r.mu.Unlock()
	if hold != nil {
		hold(req.URL.Path + " " + strings.TrimPrefix(req.Header.Get("Authorization"), "Bearer "))
	}
	r.mu.Lock()
	defer r.mu.Unlock()
	switch req.URL.Path {
	case "/client/v1/enroll":
		var body map[string]string
		_ = json.NewDecoder(req.Body).Decode(&body)
		r.enrolls = append(r.enrolls, body["code"])
		r.requests, r.names = append(r.requests, body["request"]), append(r.names, body["name"])
		if r.answer != nil && r.answer(w) {
			return
		}
		if r.tokens == 0 || r.several {
			r.tokens++
		}
		_ = json.NewEncoder(w).Encode(map[string]any{"device": r.body["device"], "device_token": fmt.Sprintf("token-%d", r.tokens),
			"mesh_auth_key": "hskey-auth-fixture", "config": r.body})
	case "/client/v1/leave":
		r.leaves++
		_, _ = w.Write([]byte(`{"left": true}`))
	case "/client/v1/config":
		if r.several && req.Header.Get("Authorization") != fmt.Sprintf("Bearer token-%d", r.tokens) {
			w.WriteHeader(http.StatusUnauthorized)
			_, _ = w.Write([]byte(`{"detail": "Unknown or revoked device"}`))
			return
		}
		if r.config != 0 {
			w.WriteHeader(r.config)
			_, _ = w.Write([]byte(`{"detail": "no"}`))
			return
		}
		_ = json.NewEncoder(w).Encode(r.body)
	default:
		w.WriteHeader(http.StatusNotFound)
	}
}

func (r *serverRelay) set(f func()) {
	r.mu.Lock()
	defer r.mu.Unlock()
	f()
}

func (r *serverRelay) asked() int {
	r.mu.Lock()
	defer r.mu.Unlock()
	return len(r.enrolls)
}

func refusal(status int, header, body string) func(http.ResponseWriter) bool {
	return func(w http.ResponseWriter) bool {
		if header != "" {
			w.Header().Set("Retry-After", header)
		}
		w.WriteHeader(status)
		_, _ = w.Write([]byte(body))
		return true
	}
}

// link is what the panel shows for a key.
func (r *serverRelay) link(key string) string {
	return "nearspan://enroll?server=" + url.QueryEscape(r.URL) + "&code=" + key
}

func forward(c *clock, d time.Duration) { c.ahead.Add(int64(d)) }

// writeKey leaves the file as it is a while after it was written.
func writeKey(t *testing.T, path, text string) {
	t.Helper()
	if err := os.WriteFile(path, []byte(text+"\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	if before := time.Now().Add(-time.Minute); os.Chtimes(path, before, before) != nil {
		t.Fatal("the file's time could not be set")
	}
}

// meshOnline is a private network this machine is in, by its server's word.
func meshOnline(online bool) *adapter.TailscaleEndpointStatus {
	return &adapter.TailscaleEndpointStatus{BackendState: "Running", Self: &adapter.TailscalePeer{Online: online}}
}

func gone(t *testing.T, path, when string) {
	t.Helper()
	if _, err := os.Lstat(path); !errors.Is(err, os.ErrNotExist) {
		t.Errorf("%s: %s is still there (%v)", when, filepath.Base(path), err)
	}
}

func joinOptions(t *testing.T) (Options, *clock) {
	t.Helper()
	o := serverOptionsFor(t.TempDir(), &systemSpy{})
	o.JoinFile = filepath.Join(t.TempDir(), "join")
	c := &clock{}
	o.Now = c.now
	return o, c
}

// The file set up for a server's first start is all it takes: the service
// joins as soon as the relay answers and deletes the key.
func TestServerJoinsWithTheKeyFile(t *testing.T) {
	t.Parallel()
	relay := newServerRelay(t)
	o, now := joinOptions(t)
	svc := newServer(t, o)
	ctx := context.Background()

	svc.joinWithFile(ctx)
	if svc.Enrollment().Join != nil || relay.asked() != 0 {
		t.Fatalf("joining without a file: %+v", svc.Enrollment().Join)
	}

	// No network yet, then a relay in trouble that says when to come back.
	writeKey(t, o.JoinFile, relay.link(serverKey))
	relay.set(func() { relay.answer = refusal(http.StatusServiceUnavailable, "600", `{"detail": "no mesh"}`) })
	svc.joinWithFile(ctx)
	st := svc.Enrollment().Join
	if st == nil || st.State != JoinWaiting || !strings.Contains(st.Error, "no mesh") || st.File != o.JoinFile {
		t.Fatalf("the relay is in trouble: %+v", st)
	}
	if wait := st.Next.Sub(now.now()); wait < 9*time.Minute || wait > 10*time.Minute {
		t.Errorf("the next try is in %s, the relay asked for 10 minutes", wait)
	}
	forward(now, 5*time.Minute)
	svc.joinWithFile(ctx)
	if n := relay.asked(); n != 1 {
		t.Fatalf("asked %d times before the relay's time was over", n)
	}
	relay.set(func() { relay.answer = nil })
	forward(now, 6*time.Minute)
	svc.joinWithFile(ctx)
	info := svc.Enrollment()
	if info.PanelBase != relay.URL || info.Join != nil || info.LastAnswer.IsZero() {
		t.Fatalf("not joined: %+v", info)
	}
	gone(t, o.JoinFile, "joined")

	// The same link again (cloud-init ran once more): not used, and not kept
	// once this machine is in the network.
	writeKey(t, o.JoinFile, relay.link(serverKey))
	svc.joinWithFile(ctx)
	if _, err := os.Stat(o.JoinFile); err != nil {
		t.Errorf("thrown away before the network took this machine in: %v", err)
	}
	// The engine runs on without the network's server, which alone knows
	// whether this machine is still in.
	svc.mesh.Store(meshOnline(false))
	defer svc.mesh.Store(nil)
	svc.joinWithFile(ctx)
	if _, err := os.Stat(o.JoinFile); err != nil {
		t.Errorf("thrown away while the network's server is away: %v", err)
	}
	svc.mesh.Store(meshOnline(true))
	svc.joinWithFile(ctx)
	gone(t, o.JoinFile, "joined already")
	// Another relay's: the administrator decides.
	writeKey(t, o.JoinFile, serverKey+"@other.example.com")
	svc.joinWithFile(ctx)
	if st := svc.Enrollment().Join; st == nil || st.State != JoinHeld || !strings.Contains(st.Error, "nearspan-core leave") {
		t.Errorf("a key of another relay: %+v", st)
	}
	if n := relay.asked(); n != 2 {
		t.Errorf("the relay was asked %d times, want 2", n)
	}
}

// All machines behind one NAT share the relay's count of wrong keys: a key
// it refused is never tried again, by a restarted service neither.
func TestARefusedKeyFileIsNotTriedAgain(t *testing.T) {
	t.Parallel()
	for name, c := range map[string]struct {
		answer func(http.ResponseWriter) bool
		text   string
		asked  int
	}{
		"an unknown key": {answer: refusal(404, "", `{"detail": "The server key is unknown"}`), asked: 1},
		"a spent key":    {answer: refusal(410, "", `{"detail": "The server key has expired", "code": "server_key_spent"}`), asked: 1},
		"a wrong format": {answer: refusal(400, "", `{"detail": "Invalid server key"}`), asked: 1},
		"not a key":      {text: "hello there"},
		"no relay":       {text: serverKey},
	} {
		relay := newServerRelay(t)
		relay.answer = c.answer
		o, now := joinOptions(t)
		text := c.text
		if text == "" {
			text = relay.link(serverKey)
		}
		writeKey(t, o.JoinFile, text)
		svc := newServer(t, o)
		ctx := context.Background()
		svc.joinWithFile(ctx)
		gone(t, o.JoinFile, name)
		why, _ := os.ReadFile(o.JoinFile + JoinRefusedSuffix)
		if len(why) == 0 || strings.Contains(string(why), serverKey) || strings.Contains(string(why), "hello") {
			t.Errorf("%s: the reason is kept without the key: %q", name, why)
		}
		forward(now, 48*time.Hour)
		svc.joinWithFile(ctx)
		if st := svc.Enrollment().Join; st == nil || st.State != JoinRefused || st.Error == "" {
			t.Errorf("%s: %+v", name, st)
		}
		if err := svc.Shutdown(); err != nil {
			t.Fatal(err)
		}

		// The next start says so too, and takes a new key.
		svc = newServer(t, o)
		run, stop := context.WithCancel(ctx)
		done := make(chan struct{})
		go func() { defer close(done); svc.RunJoinFile(run) }()
		deadline := time.Now().Add(20 * time.Second)
		for svc.Enrollment().Join == nil && time.Now().Before(deadline) {
			time.Sleep(5 * time.Millisecond)
		}
		stop()
		<-done
		if st := svc.Enrollment().Join; st == nil || st.State != JoinRefused || st.Error == "" {
			t.Errorf("%s: after a restart: %+v", name, st)
		}
		if n := relay.asked(); n != c.asked {
			t.Errorf("%s: asked %d times, want %d", name, n, c.asked)
		}
		relay.set(func() { relay.answer = nil })
		writeKey(t, o.JoinFile, relay.link(serverKey+"2"))
		svc.joinWithFile(ctx)
		if info := svc.Enrollment(); info.PanelBase != relay.URL || info.Join != nil {
			t.Errorf("%s: a new key: %+v", name, info)
		}
		gone(t, o.JoinFile+JoinRefusedSuffix, name+", joined with a new key")
	}
}

func TestJoinAgain(t *testing.T) {
	status := func(code int, err error, after time.Duration) error {
		return fmt.Errorf("enroll: %w", &panel.StatusError{Status: code, Err: err, After: after})
	}
	for _, c := range []struct {
		name  string
		err   error
		fails int
		wait  time.Duration
		again bool
	}{
		{"unknown", status(404, panel.ErrInvalidCode, 0), 0, 0, false},
		{"spent", status(410, panel.ErrServerKeySpent, 0), 0, 0, false},
		{"no server mode", status(400, panel.ErrServerModeRequired, 0), 0, 0, false},
		{"another 400", status(400, errors.New("panel: Unsupported platform"), 0), 0, 0, false},
		// A proxy in front of the relay answers for it: not a word about the key.
		{"a bare 404", status(404, errors.New("panel: HTTP 404"), 0), 0, joinHour, true},
		{"the relay's limit", status(409, panel.ErrDeviceLimit, 0), 0, joinHour, true},
		{"rules by hand", status(409, panel.ErrMeshRulesExternal, 0), 3, joinHour, true},
		{"no licence", status(402, errors.New("panel: HTTP 402"), 0), 0, joinHour, true},
		{"the user is off", status(403, panel.ErrInactive, 0), 0, joinHour, true},
		{"too many, 15 minutes", status(429, panel.ErrRateLimited, 15*time.Minute), 0, 15 * time.Minute, true},
		{"too many, no word when", status(429, panel.ErrRateLimited, 0), 1, 30 * time.Second, true},
		{"no network", panel.ErrUnavailable, 0, 15 * time.Second, true},
		{"no network for long", panel.ErrUnavailable, 99, 10 * time.Minute, true},
		{"too slow", context.DeadlineExceeded, 0, 15 * time.Second, true},
		{"a full disk", &os.PathError{Op: "write", Path: "x", Err: errors.New("no space")}, 0, joinHour, true},
	} {
		if wait, again := joinAgain(c.err, c.fails); wait != c.wait || again != c.again {
			t.Errorf("%s: %s %v, want %s %v", c.name, wait, again, c.wait, c.again)
		}
	}
}

// What stands in the way on this machine keeps the key unused; a copy with a
// file of its own joins as itself.
func TestTheKeyFileOnAMachineInTheWay(t *testing.T) {
	t.Parallel()
	relay := newServerRelay(t)
	o, now := joinOptions(t)
	machine := newMachine(map[string]string{"machine-id": "m-1"})
	o.MachineIDs = machine.get
	var blocked atomic.Bool
	blocked.Store(true)
	o.Preflight = func() []preflight.Problem {
		return []preflight.Problem{{Code: preflight.SmallMTU, Text: "small"},
			{Code: preflight.Tailscale, Text: "Tailscale runs", Blocks: blocked.Load()}}
	}
	svc := newServer(t, o)
	ctx := context.Background()
	writeKey(t, o.JoinFile, relay.link(serverKey))
	svc.joinWithFile(ctx)
	if st := svc.Enrollment().Join; st == nil || st.State != JoinHeld || st.Error != "Tailscale runs" || relay.asked() != 0 {
		t.Fatalf("joined next to Tailscale: %+v", st)
	}
	blocked.Store(false)
	forward(now, 2*time.Minute)
	svc.joinWithFile(ctx)
	if svc.Enrollment().PanelBase == "" {
		t.Fatalf("not joined once it was gone: %+v", svc.Enrollment().Join)
	}
	if err := svc.Shutdown(); err != nil {
		t.Fatal(err)
	}

	next := map[string]string{"machine-id": "m-2"}
	machine.ids.Store(&next)
	o.StateDir = copyState(t, o.StateDir)
	copied := newServer(t, o)
	if !copied.Status().MachineCopied {
		t.Fatal("the copy was not noticed")
	}
	writeKey(t, o.JoinFile, relay.link(serverKey))
	copied.joinWithFile(ctx)
	if copied.Status().MachineCopied || copied.Enrollment().PanelBase == "" || relay.asked() != 2 {
		t.Errorf("the copy did not join as itself: %+v", copied.Enrollment())
	}
	gone(t, o.JoinFile, "the copy joined")
}

// Half a key is no key: a file that is being written is neither used nor
// deleted under the hands of whoever writes it.
func TestAKeyFileIsWaitedForUntilItIsWritten(t *testing.T) {
	t.Parallel()
	relay := newServerRelay(t)
	o, _ := joinOptions(t)
	svc := newServer(t, o)
	ctx := context.Background()
	whole := relay.link(serverKey)
	for _, part := range []string{"", serverKey, whole[:len(whole)-10]} {
		if err := os.WriteFile(o.JoinFile, []byte(part), 0o600); err != nil {
			t.Fatal(err)
		}
		svc.joinWithFile(ctx)
		if _, err := os.Stat(o.JoinFile); err != nil || relay.asked() != 0 {
			t.Fatalf("%q: used or deleted (%v, asked %d times)", part, err, relay.asked())
		}
	}
	// Empty for long: said, not deleted.
	writeKey(t, o.JoinFile, "")
	for range 3 {
		svc.joinWithFile(ctx)
	}
	if st := svc.Enrollment().Join; st == nil || st.State != JoinWaiting || !strings.Contains(st.Error, "empty") {
		t.Errorf("an empty file: %+v", st)
	}
	// Just written, and the same at the next look: that is all of it, also
	// with a clock that is not set yet.
	if err := os.WriteFile(o.JoinFile, []byte(whole), 0o600); err != nil {
		t.Fatal(err)
	}
	later := time.Now().Add(48 * time.Hour)
	if err := os.Chtimes(o.JoinFile, later, later); err != nil {
		t.Fatal(err)
	}
	svc.joinWithFile(ctx)
	svc.joinWithFile(ctx)
	if svc.Enrollment().PanelBase != relay.URL {
		t.Errorf("not joined: %+v", svc.Enrollment().Join)
	}
}

// A machine that got its own ids after the service first ran joins with
// them: its next start is no copy.
func TestIdsSetBeforeTheJoinMakeNoCopy(t *testing.T) {
	t.Parallel()
	relay := newServerRelay(t)
	for name, join := range map[string]func(*Service) error{
		"the relay": func(s *Service) error {
			return s.Enroll(context.Background(), EnrollRequest{Server: relay.URL, Code: serverKey})
		},
		"a Headscale": func(s *Service) error {
			return s.SetNetwork(context.Background(), contract.Network{Kind: contract.NetworkHeadscale, ControlURL: "https://hs.example.com"}, "key")
		},
	} {
		o, _ := joinOptions(t)
		machine := newMachine(map[string]string{"machine-id": "from the template"})
		o.MachineIDs = machine.get
		svc := newServer(t, o)
		own := map[string]string{"machine-id": "its own"}
		machine.ids.Store(&own)
		if err := join(svc); err != nil {
			t.Fatalf("%s: %v", name, err)
		}
		if err := svc.Shutdown(); err != nil {
			t.Fatal(err)
		}
		if newServer(t, o).Status().MachineCopied {
			t.Errorf("%s: the server is taken for a copy at its next start", name)
		}
	}
}

// The relay's answer to who this machine was says nothing about who it is.
func TestALateAnswerIsNotAboutTheNewIdentity(t *testing.T) {
	t.Parallel()
	ctx := context.Background()
	for _, c := range []struct {
		name string
		// meanwhile happens while the relay is asked for the config.
		meanwhile func(*Service, *serverRelay) error
		enrolled  bool
	}{
		{"joined anew", func(s *Service, r *serverRelay) error {
			return s.Enroll(ctx, EnrollRequest{Server: r.URL, Code: serverKey + "2"})
		}, true},
		{"left", func(s *Service, r *serverRelay) error { _, err := s.LeaveNetworks(ctx); return err }, false},
	} {
		relay := newServerRelay(t)
		relay.several = true
		o, _ := joinOptions(t)
		svc := newServer(t, o)
		if err := svc.Enroll(ctx, EnrollRequest{Server: relay.URL, Code: serverKey}); err != nil {
			t.Fatal(err)
		}
		reached, answer := make(chan struct{}), make(chan struct{})
		var once sync.Once
		relay.set(func() {
			relay.body["revision"] = "later"
			relay.hold = func(call string) {
				if call == "/client/v1/config token-1" {
					once.Do(func() { close(reached); <-answer })
				}
			}
		})
		done := make(chan error, 1)
		go func() { _, err := svc.RefreshConfig(ctx); done <- err }()
		<-reached
		if err := c.meanwhile(svc, relay); err != nil {
			t.Fatalf("%s: %v", c.name, err)
		}
		close(answer)
		if err := <-done; err != nil {
			t.Errorf("%s: the late answer: %v", c.name, err)
		}
		info := svc.Enrollment()
		if (info.PanelBase != "") != c.enrolled || info.Revoked {
			t.Errorf("%s: %+v", c.name, info)
		}
		svc.mu.Lock()
		if has := svc.server != nil; has != c.enrolled {
			t.Errorf("%s: the relay's config is there: %v", c.name, has)
		}
		svc.mu.Unlock()
	}
}

// Leaving, or choosing another network, during a join ends that join; the
// relay is told, so it lists no machine that is not there.
func TestLeavingDuringAJoin(t *testing.T) {
	t.Parallel()
	ctx := context.Background()
	relay := newServerRelay(t)
	o, _ := joinOptions(t)
	svc := newServer(t, o)
	reached, answer := make(chan struct{}), make(chan struct{})
	relay.set(func() {
		relay.hold = func(call string) {
			if strings.HasPrefix(call, "/client/v1/enroll") {
				close(reached)
				<-answer
			}
		}
	})
	done := make(chan error, 1)
	go func() { done <- svc.Enroll(ctx, EnrollRequest{Server: relay.URL, Code: serverKey}) }()
	<-reached
	if _, err := svc.LeaveNetworks(ctx); err != nil {
		t.Fatal(err)
	}
	close(answer)
	if err := <-done; !errors.Is(err, ErrLeft) {
		t.Errorf("the join: %v", err)
	}
	if svc.Status().Enrolled || relay.leaves != 1 {
		t.Errorf("in the network after leaving it (the relay was told %d times)", relay.leaves)
	}
}

// Two joins at once are one: the second key stays unused.
func TestTwoJoinsAtOnceUseOneKey(t *testing.T) {
	t.Parallel()
	relay := newServerRelay(t)
	o, _ := joinOptions(t)
	svc := newServer(t, o)
	reached, answer := make(chan struct{}), make(chan struct{})
	var once sync.Once
	relay.set(func() { relay.hold = func(string) { once.Do(func() { close(reached); <-answer }) } })
	writeKey(t, o.JoinFile, relay.link(serverKey))
	var both sync.WaitGroup
	both.Go(func() { svc.joinWithFile(context.Background()) })
	<-reached
	both.Go(func() {
		if err := svc.Enroll(context.Background(), EnrollRequest{Server: relay.URL, Code: serverKey + "2"}); err != nil {
			t.Error(err)
		}
	})
	time.Sleep(100 * time.Millisecond)
	close(answer)
	both.Wait()
	if n := relay.asked(); n != 1 || svc.Enrollment().PanelBase != relay.URL {
		t.Errorf("the relay was asked %d times", n)
	}
}

// A join that is repeated says so, whatever was lost: the relay's answer, or
// the use this machine could make of it.
func TestARepeatedJoinIsTheSameRequest(t *testing.T) {
	t.Parallel()
	relay := newServerRelay(t)
	o, now := joinOptions(t)
	svc := newServer(t, o)
	ctx := context.Background()
	writeKey(t, o.JoinFile, relay.link(serverKey))
	relay.set(func() { relay.answer = refusal(http.StatusBadGateway, "", "") })
	svc.joinWithFile(ctx)
	relay.set(func() {
		relay.answer = refusal(http.StatusOK, "", `{"device": {"id": "d", "name": "n"}, "device_token": "t", "config": {"schema": 99}}`)
	})
	forward(now, time.Hour)
	svc.joinWithFile(ctx)
	if st := svc.Enrollment().Join; st == nil || st.State != JoinWaiting || st.Error == "" {
		t.Errorf("a config of no use: %+v", st)
	}
	relay.set(func() { relay.answer = nil })
	forward(now, 2*time.Hour)
	svc.joinWithFile(ctx)
	if svc.Enrollment().PanelBase == "" {
		t.Fatalf("not joined: %+v", svc.Enrollment().Join)
	}
	if err := svc.Enroll(ctx, EnrollRequest{Server: relay.URL, Code: serverKey}); err != nil {
		t.Fatal(err)
	}
	r := relay.requests
	if len(r) != 4 || len(r[0]) < 22 || r[0] != r[1] || r[1] != r[2] || r[2] == r[3] {
		t.Errorf("requests: %q", r)
	}
	err := filepath.WalkDir(o.StateDir, func(path string, d os.DirEntry, err error) error {
		if err == nil && !d.IsDir() {
			if data, _ := os.ReadFile(path); strings.Contains(string(data), r[3]) {
				t.Errorf("%s keeps the request: copies of this machine would share it", d.Name())
			}
		}
		return err
	})
	if err != nil {
		t.Fatal(err)
	}
}

// A power cut after device.json was written costs nothing: the key of the
// network is there before it, the config is fetched again.
func TestTheNetworksKeyIsKeptFirst(t *testing.T) {
	t.Parallel()
	relay := newServerRelay(t)
	o, _ := joinOptions(t)
	svc := newServer(t, o)
	// device.json cannot be written: nothing of the join may stay.
	if err := os.MkdirAll(svc.path(deviceFile+".tmp/x"), 0o700); err != nil {
		t.Fatal(err)
	}
	ctx := context.Background()
	if err := svc.Enroll(ctx, EnrollRequest{Server: relay.URL, Code: serverKey}); err == nil {
		t.Fatal("joined with no room for the identity")
	}
	gone(t, svc.path(meshKeyFile), "no identity")
	gone(t, svc.path(serverFile), "no identity")
	if err := os.RemoveAll(svc.path(deviceFile + ".tmp")); err != nil {
		t.Fatal(err)
	}
	// The config cannot: the machine is in, and has what it needs to go on.
	if err := os.MkdirAll(svc.path(serverFile+".tmp/x"), 0o700); err != nil {
		t.Fatal(err)
	}
	if err := svc.Enroll(ctx, EnrollRequest{Server: relay.URL, Code: serverKey}); err == nil {
		t.Fatal("no error without the config")
	}
	if key := readKey(svc.path(meshKeyFile)); key != "hskey-auth-fixture" {
		t.Errorf("the network's key: %q", key)
	}
	if err := os.RemoveAll(svc.path(serverFile + ".tmp")); err != nil {
		t.Fatal(err)
	}
	again := newServer(t, o)
	if changed, err := again.RefreshConfig(ctx); err != nil || !changed {
		t.Errorf("the config after a restart: %v %v", changed, err)
	}
	if relay.asked() != 2 {
		t.Errorf("asked %d times", relay.asked())
	}
}

// A refused file on a disk that cannot be written to is not asked with again
// at every start.
func TestARefusedFileThatCannotBeDeleted(t *testing.T) {
	t.Parallel()
	relay := newServerRelay(t)
	relay.answer = refusal(404, "", `{"detail": "The server key is unknown"}`)
	o, _ := joinOptions(t)
	ctx := context.Background()
	for start := range 3 {
		svc := newServer(t, o)
		writeKey(t, o.JoinFile, relay.link(serverKey))
		if start == 0 {
			svc.join.text = relay.link(serverKey)
			svc.keepRefused(svc.join.text, errors.New("the key is unknown"))
			svc.join.text = ""
		}
		for range 3 {
			svc.joinWithFile(ctx)
		}
		if st := svc.Enrollment().Join; st == nil || st.State != JoinRefused || st.Error != "the key is unknown" {
			t.Errorf("start %d: %+v", start, st)
		}
		data, err := os.ReadFile(svc.path(refusedFile))
		if err != nil || strings.Contains(string(data), serverKey) {
			t.Errorf("start %d: what is kept: %s %v", start, data, err)
		}
		if err := svc.Shutdown(); err != nil {
			t.Fatal(err)
		}
	}
	if n := relay.asked(); n != 0 {
		t.Errorf("asked %d times with a refused key", n)
	}
	relay.set(func() { relay.answer = nil })
	svc := newServer(t, o)
	writeKey(t, o.JoinFile, relay.link(serverKey+"2"))
	svc.joinWithFile(ctx)
	if svc.Enrollment().PanelBase == "" {
		t.Errorf("a new key: %+v", svc.Enrollment().Join)
	}
	gone(t, svc.path(refusedFile), "joined")
}

// A relay that takes its word back finds the server listening.
func TestAServerComesBackWhenTheRelayKnowsItAgain(t *testing.T) {
	t.Parallel()
	relay := newServerRelay(t)
	o, _ := joinOptions(t)
	svc := newServer(t, o)
	ctx := context.Background()
	if err := svc.Enroll(ctx, EnrollRequest{Server: relay.URL, Code: serverKey}); err != nil {
		t.Fatal(err)
	}
	relay.set(func() { relay.config = 401 })
	if _, err := svc.RefreshConfig(ctx); !errors.Is(err, panel.ErrRevoked) {
		t.Fatal(err)
	}
	relay.set(func() { relay.config = 0 })
	if _, err := svc.RefreshConfig(ctx); err != nil || svc.Enrollment().Revoked {
		t.Fatalf("still out: %v", err)
	}
	supervise(t, svc)
	if !svc.Status().MeshOnly {
		t.Error("the private network did not start again")
	}
}

// A new config that changes nothing for the private network leaves it alone:
// while Headscale is away, a restart would end the direct connections.
func TestARefreshDoesNotRestartTheNetworkForNothing(t *testing.T) {
	t.Parallel()
	relay := newServerRelay(t)
	o, _ := joinOptions(t)
	// What the network runs on is its address here.
	o.BuildMesh = func(in configgen.Input) ([]byte, error) {
		config, err := stubMeshBuild(in)
		return append(config, strings.Repeat(" ", len(in.Server.Mesh.ControlURL))...), err
	}
	svc := newServer(t, o)
	ctx := context.Background()
	if err := svc.Enroll(ctx, EnrollRequest{Server: relay.URL, Code: serverKey}); err != nil {
		t.Fatal(err)
	}
	supervise(t, svc)
	engineNow := func() *engine.Engine { svc.mu.Lock(); defer svc.mu.Unlock(); return svc.meshEng }
	first := engineNow()
	if first == nil {
		t.Fatal("the private network does not run")
	}
	relay.set(func() { relay.body["revision"] = "2" })
	if changed, err := svc.RefreshConfig(ctx); err != nil || !changed || engineNow() != first {
		t.Errorf("a new revision alone: changed %v, %v, restarted %v", changed, err, engineNow() != first)
	}
	relay.set(func() {
		relay.body["revision"] = "3"
		relay.body["mesh"].(map[string]any)["control_url"] = "https://other-hs.example.com"
	})
	if _, err := svc.RefreshConfig(ctx); err != nil || engineNow() == first {
		t.Errorf("another network: %v, still on the old one: %v", err, engineNow() == first)
	}
}

// The relay keeps Latin letters and digits of a name and refuses one with
// none; a desktop install whose private network was off has it on as a server.
func TestAServerJoinsWhateverItWasBefore(t *testing.T) {
	t.Parallel()
	relay := newServerRelay(t)
	o, _ := joinOptions(t)
	o.DeviceName = "сервер"
	o.Server = false
	svc := newServer(t, o)
	ctx := context.Background()
	if err := svc.UpdateSettings(ctx, func() contract.LocalSettings {
		l := svc.Settings()
		l.Network = &contract.Network{Kind: contract.NetworkNone}
		return l
	}()); err != nil {
		t.Fatal(err)
	}
	if err := svc.Enroll(ctx, EnrollRequest{Server: relay.URL, Code: serverKey}); err != nil {
		t.Fatal(err)
	}
	if n := svc.Settings().Network; n != nil {
		t.Errorf("the private network stays off: %+v", n)
	}
	supervise(t, svc)
	if !svc.Status().MeshOnly {
		t.Error("the private network did not start")
	}
	if err := svc.Enroll(ctx, EnrollRequest{Server: relay.URL, Code: serverKey}); err != nil {
		t.Fatal(err)
	}
	if name := relay.names[1]; !strings.HasPrefix(name, "server-") || len(name) != len("server-")+6 {
		t.Errorf("named %q", name)
	}
}

// A file that is not one, and an ordinary install.
func TestTheKeyFileIsReadStrictly(t *testing.T) {
	t.Parallel()
	o, _ := joinOptions(t)
	svc := newServer(t, o)
	if err := os.Mkdir(o.JoinFile, 0o700); err != nil {
		t.Fatal(err)
	}
	svc.joinWithFile(context.Background())
	if st := svc.Enrollment().Join; st == nil || st.State != JoinHeld {
		t.Errorf("a folder: %+v", st)
	}

	relay := newServerRelay(t)
	o, _ = joinOptions(t)
	o.Server = false
	writeKey(t, o.JoinFile, relay.link(serverKey))
	desktop := newServer(t, o)
	desktop.RunJoinFile(context.Background()) // returns at once
	if desktop.Enrollment().PanelBase != "" || relay.asked() != 0 {
		t.Error("an ordinary install joined with the file")
	}
}

// The relay's word that this device is a server turns an ordinary install
// into one for good; no word of the relay turns a server into anything else.
func TestTheRelaysKindMakesAServer(t *testing.T) {
	t.Parallel()
	relay := newServerRelay(t)
	spy := &systemSpy{}
	o := serverOptionsFor(t.TempDir(), spy)
	o.Server = false
	o.KillSwitch = func(on bool, _ []string) error {
		if on {
			spy.killSwitch.Add(1)
		}
		return nil
	}
	o.WiFi, o.RouteOwner = nil, nil
	svc := newServer(t, o)
	if err := svc.UpdateSettings(context.Background(), func() contract.LocalSettings {
		l := svc.Settings()
		l.AutoConnect, l.KillSwitch = true, true
		return l
	}()); err != nil {
		t.Fatal(err)
	}
	ctx := context.Background()
	if err := svc.Enroll(ctx, EnrollRequest{Server: relay.URL, Code: serverKey}); err != nil {
		t.Fatal(err)
	}
	supervise(t, svc)
	spy.check(t, svc, "the relay said server")
	if err := svc.Start(ctx); !errors.Is(err, ErrServerMode) {
		t.Errorf("connect: %v", err)
	}
	if err := svc.Shutdown(); err != nil {
		t.Fatal(err)
	}

	// The mark lost: the relay's config kept here still says it.
	if err := os.Remove(filepath.Join(o.StateDir, serverModeFile)); err != nil {
		t.Fatal(err)
	}
	svc = newServer(t, o)
	spy.check(t, svc, "the mark was lost")

	// An older relay sends no kind, another one something new: a server all
	// the same.
	for i, kind := range []any{nil, "device", "gateway", ""} {
		relay.set(func() {
			relay.body["revision"] = fmt.Sprintf("later-%d", i)
			device := relay.body["device"].(map[string]any)
			if delete(device, "kind"); kind != nil {
				device["kind"] = kind
			}
		})
		if changed, err := svc.RefreshConfig(ctx); err != nil || !changed {
			t.Fatalf("kind %v: the config did not come: %v %v", kind, changed, err)
		}
		supervise(t, svc)
		spy.check(t, svc, fmt.Sprintf("kind %v", kind))
	}
	if err := svc.Shutdown(); err != nil {
		t.Fatal(err)
	}
	svc = newServer(t, o)
	spy.check(t, svc, "restarted on the last config")

	// A phone has its private network in a VPN tunnel: no server there.
	phone := serverOptionsFor(t.TempDir(), &systemSpy{})
	phone.Server, phone.Platform = false, configgen.Android
	relay.set(func() { relay.body["device"].(map[string]any)["kind"] = contract.DeviceServer })
	if err := newServer(t, phone).Enroll(ctx, EnrollRequest{Server: relay.URL, Code: serverKey}); err == nil {
		t.Error("a phone became a server")
	}
}

// Only the relay's 401 takes a server out of the network, and then it is
// left alone; a disabled user, a relay in trouble or one that is gone do not.
func TestOnlyRevocationTakesAServerOut(t *testing.T) {
	t.Parallel()
	relay := newServerRelay(t)
	o, now := joinOptions(t)
	svc := newServer(t, o)
	ctx := context.Background()
	if err := svc.Enroll(ctx, EnrollRequest{Server: relay.URL, Code: serverKey}); err != nil {
		t.Fatal(err)
	}
	supervise(t, svc)
	joined := svc.Enrollment().LastAnswer
	for _, status := range []int{403, 402, 404, 429, 500, 503} {
		relay.set(func() { relay.config = status })
		forward(now, time.Minute)
		if _, err := svc.RefreshConfig(ctx); err == nil {
			t.Fatalf("%d: no error", status)
		}
		supervise(t, svc)
		if st, info := svc.Status(), svc.Enrollment(); !st.MeshOnly || info.Revoked || info.RefreshError == "" {
			t.Errorf("%d took the server out: %+v %+v", status, st, info)
		}
	}
	if last := svc.Enrollment().LastAnswer; !last.After(joined) || !last.Before(now.now().Add(-4*time.Minute)) {
		t.Errorf("the last answer is the 403's: %s", last)
	}
	relay.set(func() { relay.config = 401 })
	if _, err := svc.RefreshConfig(ctx); !errors.Is(err, panel.ErrRevoked) {
		t.Fatal(err)
	}
	supervise(t, svc)
	if st, info := svc.Status(), svc.Enrollment(); st.MeshOnly || !info.Revoked {
		t.Errorf("revoked and still in: %+v %+v", st, info)
	}
	// A new key file brings it back.
	relay.set(func() { relay.config = 0 })
	writeKey(t, o.JoinFile, relay.link(serverKey))
	svc.joinWithFile(ctx)
	supervise(t, svc)
	if st := svc.Status(); !st.MeshOnly {
		t.Errorf("not back with a new key: %+v", svc.Enrollment())
	}
}

// A server the network no longer knows takes the new key it is given, though
// the relay has not said yet that it was removed. One that is only starting,
// or has not reached the network's server, does not use the key up and keeps
// it until it is in the network.
func TestTheKeyFileOnAServerThatFellOut(t *testing.T) {
	t.Parallel()
	relay := newServerRelay(t)
	o, now := joinOptions(t)
	svc := newServer(t, o)
	ctx := context.Background()
	if err := svc.Enroll(ctx, EnrollRequest{Server: relay.URL, Code: serverKey}); err != nil {
		t.Fatal(err)
	}
	asked := relay.asked()
	svc.mu.Lock()
	svc.meshClient = &lostServer{}
	svc.mu.Unlock()
	var last engine.SignIn
	svc.meshSignIn = func(adapter.TailscaleEndpoint) engine.SignIn { return last }
	look := func(state string, later time.Duration, stays bool, joins int) {
		t.Helper()
		forward(now, later)
		svc.mesh.Store(&adapter.TailscaleEndpointStatus{BackendState: state, Self: &adapter.TailscalePeer{Online: state == "Running"}})
		svc.joinWithFile(ctx)
		if _, err := os.Stat(o.JoinFile); (err == nil) != stays || relay.asked()-asked != joins {
			t.Errorf("%s: the file stays: %v, the relay was asked %d times", state, err == nil, relay.asked()-asked)
		}
	}
	writeKey(t, o.JoinFile, relay.link(serverKey))
	look("NoState", 0, true, 0)
	last = engine.SignIn{Error: "fetch control key: no such host"}
	for range 3 {
		look(meshNeedsLogin, time.Hour, true, 0)
		if info := svc.Mesh(); info.NeedsKey || info.SignInError != last.Error {
			t.Errorf("not reached: %+v", info)
		}
	}
	if st := svc.Enrollment().Join; st == nil || st.State != JoinWaiting || st.Error != "" {
		t.Errorf("the kept key: %+v", st)
	}
	last = engine.SignIn{Error: "invalid pre auth key", Refused: true}
	look(meshNeedsLogin, 0, true, 0)
	if info := svc.Mesh(); !info.NeedsKey || info.SignInError != last.Error {
		t.Errorf("refused: %+v", info)
	}
	look(meshNeedsLogin, joinOut/2, true, 0)
	last = engine.SignIn{}
	look("Running", joinOut, false, 0)
	if info := svc.Mesh(); info.NeedsKey || info.SignInError != "" {
		t.Errorf("in the network: %+v", info)
	}
	// It was in the network and is no longer.
	svc.meshRan.Store(true)
	writeKey(t, o.JoinFile, relay.link(serverKey))
	look(meshNeedsLogin, 0, true, 0)
	look(meshNeedsLogin, joinOut, false, 1)
	// An error from before the server asked for a login is no refusal.
	last = engine.SignIn{Error: "fetch control key: no such host"}
	svc.meshRan.Store(false)
	svc.mesh.Store(&adapter.TailscaleEndpointStatus{BackendState: meshNeedsLogin, AuthURL: "https://hs.example.com/register/1"})
	if info := svc.Mesh(); !info.NeedsKey || info.SignInError != "" {
		t.Errorf("asked for a login: %+v", info)
	}
	svc.mesh.Store(nil)
	svc.mu.Lock()
	svc.meshClient = nil
	svc.mu.Unlock()
}

// A key is not spent on a machine that cannot keep what it gets for it.
func TestAFullDiskKeepsTheKey(t *testing.T) {
	t.Parallel()
	relay := newServerRelay(t)
	o, _ := joinOptions(t)
	svc := newServer(t, o)
	// The room is taken: the file it is tried with cannot be written.
	if err := os.MkdirAll(svc.path("room.tmp/x"), 0o700); err != nil {
		t.Fatal(err)
	}
	writeKey(t, o.JoinFile, relay.link(serverKey))
	svc.joinWithFile(context.Background())
	if st := svc.Enrollment().Join; st == nil || st.State != JoinWaiting || relay.asked() != 0 {
		t.Errorf("the relay was asked %d times: %+v", relay.asked(), st)
	}
	if _, err := os.Stat(o.JoinFile); err != nil {
		t.Errorf("the key is gone: %v", err)
	}
}

// One route of the relay that cannot be built must not cost the
// administrator the server: the private network has other ways.
func TestServerLeavesABrokenRelayRouteOut(t *testing.T) {
	t.Parallel()
	cfg, err := contract.Parse(panelFixture(t))
	if err != nil {
		t.Fatal(err)
	}
	if got := withoutBrokenRelayRoutes(cfg); got != cfg {
		t.Errorf("sound routes were left out: %+v", got.Routes)
	}
	bad := *cfg
	bad.Routes = append([]contract.Route{{ID: "bad", Label: "Bad", Outbound: json.RawMessage(
		`{"type": "vless", "server": "example.com", "server_port": 443, "uuid": "not-a-uuid", "nonsense": 1}`)}}, cfg.Routes...)
	got := withoutBrokenRelayRoutes(&bad)
	if len(got.Routes) != len(cfg.Routes) || slices.Contains(got.RouteIDs(), "bad") || len(bad.Routes) != len(cfg.Routes)+1 {
		t.Errorf("routes: %+v", got.Routes)
	}
	none := bad
	none.Routes = bad.Routes[:1]
	got = withoutBrokenRelayRoutes(&none)
	if err := got.Validate(); err != nil || len(got.Routes) != 0 {
		t.Errorf("with no route left the config is still good for the direct way: %v", err)
	}
	if _, err := configgen.BuildMesh(configgen.Input{Server: got, Local: serverSettings(contract.DefaultLocalSettings()),
		Platform: configgen.Linux, StateDir: t.TempDir()}); err != nil {
		t.Errorf("the direct way alone: %v", err)
	}
}

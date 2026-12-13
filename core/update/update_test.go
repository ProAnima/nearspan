package update

import (
	"context"
	"crypto/rand"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"runtime"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"aead.dev/minisign"
)

func TestNewer(t *testing.T) {
	cases := []struct {
		a, b string
		want bool
	}{
		{"0.1.2", "0.1.1", true},
		{"0.2.0", "0.1.9", true},
		{"1.0.0", "0.9.9", true},
		{"0.1.1", "0.1.1", false},
		{"0.1.0", "0.1.1", false},
		{"0.2.0", "0.2.0-beta.1", true},
		{"0.2.0-beta.2", "0.2.0-beta.1", true},
		{"0.2.0-beta.1", "0.2.0", false},
		{"v0.1.2", "0.1.1", true},
		{"0.1.2", "dev", false},
		{"junk", "0.1.0", false},
		{"0.1.2+build.7", "0.1.1", true},
		// Build metadata plays no part in the order.
		{"1.0.0-rc.1+b2", "1.0.0-rc.1", false},
		{"1.0.0+build-7", "1.0.0", false},
		{"1.0.0", "1.0.0-rc.1+b-2", true},
		// The version names a file in the update folder: no paths.
		{`9.9.9-a\..\..\..\x`, "0.1.0", false},
		{"9.9.9-a/../../x", "0.1.0", false},
		{"9.9.9-", "0.1.0", false},
	}
	for _, c := range cases {
		if got := Newer(c.a, c.b); got != c.want {
			t.Errorf("Newer(%q, %q) = %v, want %v", c.a, c.b, got, c.want)
		}
	}
}

// fakeHub serves a release the way ProAnima Hub does: the update endpoint
// with latest.json (or 204), and the file behind the download link.
type fakeHub struct {
	srv      *httptest.Server
	file     []byte
	sig      []byte
	version  string
	none     atomic.Bool
	gotID    atomic.Value
	gotQuery atomic.Value
}

func newFakeHub(t *testing.T, key minisign.PrivateKey, file []byte, version string) *fakeHub {
	h := &fakeHub{file: file, version: version}
	r := minisign.NewReader(strings.NewReader(string(file)))
	_, _ = r.Read(make([]byte, len(file)+1))
	h.sig = r.SignWithComments(key, "file:test", "test")
	mux := http.NewServeMux()
	mux.HandleFunc("GET /v1/nearspan/update/{target}/{arch}/{current}", func(w http.ResponseWriter, r *http.Request) {
		h.gotID.Store(r.Header.Get("X-Install-Id"))
		h.gotQuery.Store(r.URL.RawQuery)
		if h.none.Load() {
			w.WriteHeader(http.StatusNoContent)
			return
		}
		m := Manifest{Version: h.version, Notes: "notes", Platforms: map[string]Platform{
			PlatformKey(r.PathValue("target"), r.PathValue("arch")): {
				URL:       h.srv.URL + "/v1/nearspan/download/" + h.version + "/Nearspan-Setup.exe",
				Signature: EncodeSignature(h.sig),
			},
		}}
		_ = json.NewEncoder(w).Encode(m)
	})
	mux.HandleFunc("GET /v1/nearspan/download/{version}/{file}", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Length", fmt.Sprint(len(h.file)))
		_, _ = w.Write(h.file)
	})
	h.srv = httptest.NewServer(mux)
	t.Cleanup(h.srv.Close)
	return h
}

func testKeys(t *testing.T) (string, minisign.PrivateKey) {
	pub, priv, err := minisign.GenerateKey(rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	return pub.String(), priv
}

func newTestUpdater(t *testing.T, hub, pub, current string) *Updater {
	u, err := New(Options{
		Hub: hub, Project: Project, Current: current, Target: "windows", Arch: "x86_64",
		Dir: t.TempDir(), PublicKey: pub, InstallID: func() string { return "id-1" },
		Channel: func() string { return "beta" },
	})
	if err != nil {
		t.Fatal(err)
	}
	return u
}

func TestCheckDownloadsAndVerifiesANewerRelease(t *testing.T) {
	pub, priv := testKeys(t)
	hub := newFakeHub(t, priv, []byte("installer bytes"), "0.1.2")
	u := newTestUpdater(t, hub.srv.URL, pub, "0.1.1")
	if err := u.Check(context.Background()); err != nil {
		t.Fatal(err)
	}
	st := u.Status()
	if st.State != StateReady || st.Latest != "0.1.2" || st.Notes != "notes" {
		t.Fatalf("want a ready 0.1.2: %+v", st)
	}
	data, err := os.ReadFile(st.File)
	if err != nil || string(data) != "installer bytes" {
		t.Fatalf("the downloaded file: %q %v", data, err)
	}
	if hub.gotID.Load() != "id-1" || !strings.Contains(hub.gotQuery.Load().(string), "channel=beta") {
		t.Fatalf("the hub must get the install id and the channel: %v %v", hub.gotID.Load(), hub.gotQuery.Load())
	}
	// A second check does not download again and stays ready.
	if err := u.Check(context.Background()); err != nil || u.Status().State != StateReady {
		t.Fatalf("still ready: %+v %v", u.Status(), err)
	}
}

func TestATamperedFileIsNeverKept(t *testing.T) {
	pub, priv := testKeys(t)
	hub := newFakeHub(t, priv, []byte("installer bytes"), "0.1.2")
	hub.file = []byte("evil bytes!!!!!") // the hub (or the network) swapped it
	u := newTestUpdater(t, hub.srv.URL, pub, "0.1.1")
	if err := u.Check(context.Background()); err == nil {
		t.Fatal("a file that does not match its signature must be refused")
	}
	st := u.Status()
	if st.State != StateError || st.File != "" {
		t.Fatalf("nothing may be ready: %+v", st)
	}
	if entries, _ := os.ReadDir(u.opts.Dir); len(entries) != 0 {
		t.Fatalf("the bad download must be deleted: %v", entries)
	}
	if _, _, ok := u.Ready(); ok {
		t.Fatal("nothing to install")
	}
}

func TestAnotherKeyIsRefused(t *testing.T) {
	pub, _ := testKeys(t)
	_, otherPriv := testKeys(t)
	hub := newFakeHub(t, otherPriv, []byte("installer bytes"), "0.1.2")
	u := newTestUpdater(t, hub.srv.URL, pub, "0.1.1")
	if err := u.Check(context.Background()); err == nil {
		t.Fatal("a release signed with another key must be refused")
	}
}

func TestNothingNewer(t *testing.T) {
	pub, priv := testKeys(t)
	hub := newFakeHub(t, priv, []byte("x"), "0.1.1")
	u := newTestUpdater(t, hub.srv.URL, pub, "0.1.1")
	if err := u.Check(context.Background()); err != nil || u.Status().State != StateIdle {
		t.Fatalf("the same version is not an update: %+v %v", u.Status(), err)
	}
	hub.none.Store(true)
	if err := u.Check(context.Background()); err != nil || u.Status().State != StateIdle {
		t.Fatalf("204 means up to date: %+v %v", u.Status(), err)
	}
}

// An Android build under net.proanima.nearspan takes only its own entry: a
// latest.json that lists "android-aarch64" alone (what a 0.1.14 phone asks
// for) is not an update for it, and the other way round.
func TestPlatformPicksItsOwnEntry(t *testing.T) {
	pub, priv := testKeys(t)
	hub := newFakeHub(t, priv, []byte("apk bytes"), "0.2.0")
	u, err := New(Options{
		Hub: hub.srv.URL, Project: Project, Current: "0.1.14", Target: "android", Arch: "aarch64",
		Platform: "android-nearspan-aarch64", Dir: t.TempDir(), PublicKey: pub,
		InstallID: func() string { return "id-1" }, Channel: func() string { return "stable" },
	})
	if err != nil {
		t.Fatal(err)
	}
	if err := u.Check(context.Background()); err != nil || u.Status().State != StateIdle {
		t.Fatalf("an entry under another key is not an update: %+v %v", u.Status(), err)
	}
	if got := PlatformName(); runtime.GOOS != "android" && got != PlatformKey(Target(), Arch()) {
		t.Fatalf("PlatformName() = %q off Android", got)
	}
}

func TestDevBuildNeverChecks(t *testing.T) {
	pub, _ := testKeys(t)
	u, err := New(Options{Hub: "http://127.0.0.1:1", Project: Project, Current: "dev", PublicKey: pub})
	if err != nil {
		t.Fatal(err)
	}
	if u.Status().Enabled {
		t.Fatal("a dev build must not update itself")
	}
	if err := u.Check(context.Background()); err != nil || u.Status().State != StateIdle {
		t.Fatalf("no check at all: %+v", u.Status())
	}
}

func TestBuiltInKeyParses(t *testing.T) {
	if _, err := New(Options{Hub: HubURL, Project: Project, Current: "0.1.2", PublicKey: PublicKey}); err != nil {
		t.Fatalf("the built-in public key: %v", err)
	}
}

// Turning the statistics off gives the install a new id (ProAnima Brand
// rule stat-switch): it replaces the old one at once, is kept for the next
// start, and is not the old one.
func TestInstallIDRenews(t *testing.T) {
	dir := t.TempDir()
	ids := LoadInstallID(dir)
	old := ids.Get()
	if old != InstallID(dir) {
		t.Fatalf("loaded %q, kept %q", old, InstallID(dir))
	}
	if err := ids.Renew(); err != nil {
		t.Fatal(err)
	}
	renewed := ids.Get()
	if renewed == old || len(renewed) != 36 || renewed[14] != '4' {
		t.Fatalf("a new v4 UUID: old %q, new %q", old, renewed)
	}
	if kept := LoadInstallID(dir).Get(); kept != renewed {
		t.Fatalf("after a restart %q, want the renewed %q", kept, renewed)
	}
}

func TestInstallIDIsStable(t *testing.T) {
	dir := t.TempDir()
	a, b := InstallID(dir), InstallID(dir)
	if a != b || len(a) != 36 || a[14] != '4' {
		t.Fatalf("a stable v4 UUID: %q %q", a, b)
	}
}

func TestStatsSendsLaunchThenHeartbeats(t *testing.T) {
	var got []string
	done := make(chan struct{}, 8)
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			InstallID string `json:"install_id"`
			Events    []struct {
				Kind string `json:"kind"`
			} `json:"events"`
		}
		_ = json.NewDecoder(r.Body).Decode(&body)
		for _, e := range body.Events {
			got = append(got, e.Kind)
		}
		w.WriteHeader(http.StatusAccepted)
		done <- struct{}{}
	}))
	defer srv.Close()
	ctx, cancel := context.WithCancel(context.Background())
	s := &Stats{Hub: srv.URL, Project: Project, Version: "0.1.2", Target: "windows", Arch: "x86_64",
		InstallID: func() string { return "id" }, JustUpdatedEvent: true, Every: 20e6}
	go s.Run(ctx)
	<-done
	<-done
	cancel()
	if len(got) < 3 || got[0] != "launch" || got[1] != "updated" || got[2] != "heartbeat" {
		t.Fatalf("launch, updated, then heartbeats: %v", got)
	}
}

// A failed check (the hub or the file host not answering) is retried soon,
// not after the usual six hours.
func TestAFailedCheckIsRetriedSoon(t *testing.T) {
	var calls atomic.Int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		if calls.Add(1) == 1 {
			w.WriteHeader(http.StatusBadGateway)
			return
		}
		w.WriteHeader(http.StatusNoContent)
	}))
	defer srv.Close()
	u, err := New(Options{Hub: srv.URL, Project: Project, Current: "0.1.2", Target: "windows", Arch: "x86_64",
		Dir: t.TempDir(), PublicKey: PublicKey, FirstAfter: time.Millisecond, Every: time.Hour,
		RetryAfterError: 20 * time.Millisecond})
	if err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go u.Run(ctx)
	deadline := time.Now().Add(5 * time.Second)
	for calls.Load() < 2 && time.Now().Before(deadline) {
		time.Sleep(10 * time.Millisecond)
	}
	if calls.Load() < 2 {
		t.Fatal("the failed check was not retried")
	}
	time.Sleep(100 * time.Millisecond)
	if n := calls.Load(); n != 2 {
		t.Fatalf("after a good check the usual interval applies again, got %d checks", n)
	}
}

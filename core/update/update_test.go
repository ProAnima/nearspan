package update

import (
	"context"
	"crypto/rand"
	"encoding/json"
	"fmt"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"runtime"
	"slices"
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

// fakeHub serves a release the way ProAnima Hub does, over https: the
// update endpoint with latest.json (or 204), and the file behind the
// download link. The file is signed the way nearspan-release sign does it.
type fakeHub struct {
	srv      *httptest.Server
	file     []byte
	sig      []byte
	version  string
	name     string // the file name the link ends in
	link     string // replaces the download link when set
	none     atomic.Bool
	gotID    atomic.Value
	gotQuery atomic.Value
	fetched  atomic.Int32
}

func newFakeHub(t *testing.T, key minisign.PrivateKey, file []byte, version string) *fakeHub {
	h := &fakeHub{file: file, version: version, name: "Nearspan-Setup-" + version + ".exe"}
	h.sign(key, "timestamp:1765800000\tfile:"+h.name+"\tversion:"+version)
	mux := http.NewServeMux()
	mux.HandleFunc("GET /v1/nearspan/update/{target}/{arch}/{current}", func(w http.ResponseWriter, r *http.Request) {
		h.gotID.Store(r.Header.Get("X-Install-Id"))
		h.gotQuery.Store(r.URL.RawQuery)
		if h.none.Load() {
			w.WriteHeader(http.StatusNoContent)
			return
		}
		link := h.link
		if link == "" {
			link = h.srv.URL + "/v1/nearspan/download/" + h.version + "/" + h.name
		}
		m := Manifest{Version: h.version, Notes: "notes", Platforms: map[string]Platform{
			PlatformKey(r.PathValue("target"), r.PathValue("arch")): {URL: link, Signature: EncodeSignature(h.sig)},
		}}
		_ = json.NewEncoder(w).Encode(m)
	})
	mux.HandleFunc("GET /v1/nearspan/download/{version}/{file}", func(w http.ResponseWriter, r *http.Request) {
		h.fetched.Add(1)
		w.Header().Set("Content-Length", fmt.Sprint(len(h.file)))
		_, _ = w.Write(h.file)
	})
	mux.HandleFunc("GET /redirect", func(w http.ResponseWriter, r *http.Request) {
		http.Redirect(w, r, "http://127.0.0.1:1/v1/nearspan/download/"+h.version+"/"+h.name, http.StatusFound)
	})
	h.srv = httptest.NewTLSServer(mux)
	t.Cleanup(h.srv.Close)
	return h
}

// sign signs the file with the given trusted comment.
func (h *fakeHub) sign(key minisign.PrivateKey, trusted string) {
	r := minisign.NewReader(strings.NewReader(string(h.file)))
	_, _ = r.Read(make([]byte, len(h.file)+1))
	h.sig = r.SignWithComments(key, trusted, "test")
}

func testKeys(t *testing.T) (string, minisign.PrivateKey) {
	pub, priv, err := minisign.GenerateKey(rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	return pub.String(), priv
}

func newTestUpdater(t *testing.T, hub *fakeHub, pub, current string) *Updater {
	u, err := New(Options{
		Hub: hub.srv.URL, Project: Project, Current: current, Target: "windows", Arch: "x86_64",
		Dir: t.TempDir(), PublicKey: pub, Client: hub.srv.Client(), InstallID: func() string { return "id-1" },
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
	u := newTestUpdater(t, hub, pub, "0.1.1")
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
	u := newTestUpdater(t, hub, pub, "0.1.1")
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

// Files released before the version field have it only in the signed file
// name: they still install.
func TestALegacySignatureGivesTheVersionInTheFileName(t *testing.T) {
	pub, priv := testKeys(t)
	hub := newFakeHub(t, priv, []byte("installer bytes"), "0.1.2")
	hub.sign(priv, "timestamp:1765800000\tfile:Nearspan-Setup-0.1.2.exe")
	u := newTestUpdater(t, hub, pub, "0.1.1")
	if err := u.Check(context.Background()); err != nil {
		t.Fatal(err)
	}
	if st := u.Status(); st.State != StateReady || st.Latest != "0.1.2" {
		t.Fatalf("want a ready 0.1.2: %+v", st)
	}
	for name, want := range map[string]string{
		"Nearspan-Setup-0.5.1.exe": "0.5.1", "Nearspan-0.5.1.apk": "0.5.1", "Nearspan-Setup.exe": "",
	} {
		r := minisign.NewReader(strings.NewReader("x"))
		_, _ = r.Read(make([]byte, 2))
		if _, got, err := signedRelease(r.SignWithComments(priv, "timestamp:1\tfile:"+name, "")); err != nil || got != want {
			t.Errorf("%s: version %q %v, want %q", name, got, err, want)
		}
	}
}

// refused checks that a check fails with a reason that has want in it, and
// that nothing was kept.
func refused(t *testing.T, u *Updater, want string) {
	t.Helper()
	err := u.Check(context.Background())
	if err == nil || !strings.Contains(err.Error(), want) {
		t.Fatalf("want a refusal with %q, got %v", want, err)
	}
	st := u.Status()
	if st.State != StateError || st.File != "" || !strings.Contains(st.Error, want) {
		t.Fatalf("the app must see the refusal: %+v", st)
	}
	if entries, _ := os.ReadDir(u.opts.Dir); len(entries) != 0 {
		t.Fatalf("nothing may be kept: %v", entries)
	}
}

// latest.json is not signed: a hub that labels a correctly signed old
// release as a newer version gets nothing installed (sec-upd-downgrade).
func TestAnOldReleaseLabelledNewerIsRefused(t *testing.T) {
	cases := []struct{ name, trusted, want string }{
		{"Nearspan-Setup-0.1.0.exe", "timestamp:1\tfile:Nearspan-Setup-0.1.0.exe\tversion:0.1.0", "signed as 0.1.0"},
		{"Nearspan-Setup-0.1.0.exe", "timestamp:1\tfile:Nearspan-Setup-0.1.0.exe", "signed as 0.1.0"},
		// Another release than the one offered, even a newer one.
		{"Nearspan-Setup-9.9.9.exe", "timestamp:1\tfile:Nearspan-Setup-9.9.9.exe\tversion:0.1.3", "signed as 0.1.3"},
	}
	for _, c := range cases {
		pub, priv := testKeys(t)
		hub := newFakeHub(t, priv, []byte("old installer"), "9.9.9")
		hub.name = c.name
		hub.sign(priv, c.trusted)
		refused(t, newTestUpdater(t, hub, pub, "0.1.1"), c.want)
		if hub.fetched.Load() != 0 {
			t.Fatalf("%s: a refused release must not be downloaded", c.trusted)
		}
	}
}

// A release signed as the offered version but not newer than the running
// one (a hub that sends 0.1.1 to 0.1.2 is filtered before; this is the
// signed version on its own).
func TestTheSignedVersionMustBeNewer(t *testing.T) {
	_, priv := testKeys(t)
	r := minisign.NewReader(strings.NewReader("x"))
	_, _ = r.Read(make([]byte, 2))
	sig := r.SignWithComments(priv, "timestamp:1\tfile:a-0.1.1.exe\tversion:0.1.1", "")
	if err := checkSigned(sig, "0.1.1", "a-0.1.1.exe", "0.1.2"); err == nil || !strings.Contains(err.Error(), "not newer") {
		t.Fatalf("an older signed version must be refused: %v", err)
	}
	if err := checkSigned(sig, "0.1.1", "a-0.1.1.exe", "0.1.0"); err != nil {
		t.Fatalf("a newer one is fine: %v", err)
	}
}

// The signature names the file it was made for: the APK's signature does
// not let the hub link the installer, or the other way round.
func TestAFileNameMismatchIsRefused(t *testing.T) {
	pub, priv := testKeys(t)
	hub := newFakeHub(t, priv, []byte("installer bytes"), "0.1.2")
	hub.sign(priv, "timestamp:1\tfile:Nearspan-0.1.2.apk\tversion:0.1.2")
	refused(t, newTestUpdater(t, hub, pub, "0.1.1"), `the signature is for "Nearspan-0.1.2.apk"`)
}

func TestASignatureWithoutAVersionIsRefused(t *testing.T) {
	for _, trusted := range []string{"timestamp:1\tfile:Nearspan-Setup.exe", "timestamp:1", "timestamp:1\tfile:Nearspan-Setup.exe\tversion:junk"} {
		pub, priv := testKeys(t)
		hub := newFakeHub(t, priv, []byte("installer bytes"), "0.1.2")
		hub.name = "Nearspan-Setup.exe"
		hub.sign(priv, trusted)
		refused(t, newTestUpdater(t, hub, pub, "0.1.1"), "names no release version")
	}
}

// A link that is not https is never fetched: the request carries the
// install id (sec-upd-source). Neither is a redirect to one.
func TestPlainHTTPIsRefused(t *testing.T) {
	pub, priv := testKeys(t)
	hub := newFakeHub(t, priv, []byte("installer bytes"), "0.1.2")
	hub.link = strings.Replace(hub.srv.URL, "https://", "http://", 1) + "/v1/nearspan/download/0.1.2/" + hub.name
	refused(t, newTestUpdater(t, hub, pub, "0.1.1"), "not an https link")
	hub.link = "ftp://example.com/" + hub.name
	refused(t, newTestUpdater(t, hub, pub, "0.1.1"), "not an https link")
	hub.link = hub.srv.URL + "/redirect"
	hub.name = "redirect"
	hub.sign(priv, "timestamp:1\tfile:redirect\tversion:0.1.2")
	refused(t, newTestUpdater(t, hub, pub, "0.1.1"), "not an https link")
	if hub.fetched.Load() != 0 {
		t.Fatal("nothing may be downloaded")
	}
}

func TestAnotherKeyIsRefused(t *testing.T) {
	pub, _ := testKeys(t)
	_, otherPriv := testKeys(t)
	hub := newFakeHub(t, otherPriv, []byte("installer bytes"), "0.1.2")
	u := newTestUpdater(t, hub, pub, "0.1.1")
	if err := u.Check(context.Background()); err == nil {
		t.Fatal("a release signed with another key must be refused")
	}
}

func TestNothingNewer(t *testing.T) {
	pub, priv := testKeys(t)
	hub := newFakeHub(t, priv, []byte("x"), "0.1.1")
	u := newTestUpdater(t, hub, pub, "0.1.1")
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
		Platform: "android-nearspan-aarch64", Dir: t.TempDir(), PublicKey: pub, Client: hub.srv.Client(),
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

// The ids replaced because the statistics were turned off wait for the
// person in memory, the latest first, for each user until they close it; a
// restart forgets them, and there are never many.
func TestReplacedInstallIDsWaitInMemory(t *testing.T) {
	dir := t.TempDir()
	ids := LoadInstallID(dir)
	first := ids.Get()
	if err := ids.Renew(); err != nil || ids.Previous("") != nil {
		t.Fatalf("a new id for another reason leaves no message: %v %v", ids.Previous(""), err)
	}
	second := ids.Get()
	for range 2 {
		if err := ids.Replace(); err != nil {
			t.Fatal(err)
		}
	}
	got := ids.Previous("anna")
	if len(got) != 2 || got[1] != second || slices.Contains(got, first) || slices.Contains(got, ids.Get()) {
		t.Fatalf("previous %v, want the last two with %q second", got, second)
	}
	ids.ClosePrevious("anna", got[0])
	if left := ids.Previous("anna"); !slices.Equal(left, []string{second}) {
		t.Fatalf("after closing the later one: %v", left)
	}
	if other := ids.Previous("boris"); !slices.Equal(other, got) {
		t.Fatalf("another user's: %v, want %v", other, got)
	}
	if again := LoadInstallID(dir); again.Get() != ids.Get() || again.Previous("boris") != nil {
		t.Fatalf("after a restart: %q %v", again.Get(), again.Previous("boris"))
	}
	for range 2 * maxPrevious {
		if err := ids.Replace(); err != nil {
			t.Fatal(err)
		}
	}
	if n := len(ids.Previous("boris")); n != maxPrevious {
		t.Fatalf("%d ids kept, want %d", n, maxPrevious)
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

// flakyClient is the hub's client whose first fails dials are refused, the
// way a DNS server or a network that fails for a moment looks.
func flakyClient(hub *fakeHub, fails int32) (*http.Client, *atomic.Int32) {
	dials := new(atomic.Int32)
	transport := hub.srv.Client().Transport.(*http.Transport).Clone()
	var d net.Dialer
	transport.DialContext = func(ctx context.Context, network, addr string) (net.Conn, error) {
		if dials.Add(1) <= fails {
			return nil, &net.OpError{Op: "dial", Net: network, Err: &net.DNSError{Err: "server misbehaving", Name: "hub.example.com"}}
		}
		return d.DialContext(ctx, network, addr)
	}
	return &http.Client{Transport: transport}, dials
}

func shortRetries(t *testing.T) {
	prev := fetchRetries
	fetchRetries = []time.Duration{time.Millisecond, time.Millisecond}
	t.Cleanup(func() { fetchRetries = prev })
}

func TestAHubThatFailsForAMomentIsTriedAgain(t *testing.T) {
	shortRetries(t)
	pub, priv := testKeys(t)
	hub := newFakeHub(t, priv, []byte("installer"), "0.2.0")
	u := newTestUpdater(t, hub, pub, "0.1.0")
	client, dials := flakyClient(hub, 1)
	u.opts.Client = client
	if err := u.Check(context.Background()); err != nil {
		t.Fatalf("check: %v", err)
	}
	if st := u.Status(); st.State != StateReady || st.Offline || st.Error != "" {
		t.Fatalf("status = %+v, want the release ready", st)
	}
	if n := dials.Load(); n < 2 {
		t.Fatalf("dials = %d, want the hub tried again", n)
	}
}

func TestAnUnreachableHubIsReportedOffline(t *testing.T) {
	shortRetries(t)
	pub, priv := testKeys(t)
	hub := newFakeHub(t, priv, []byte("installer"), "0.2.0")
	u := newTestUpdater(t, hub, pub, "0.1.0")
	client, dials := flakyClient(hub, 100)
	u.opts.Client = client
	if err := u.Check(context.Background()); err == nil {
		t.Fatal("check succeeded")
	}
	st := u.Status()
	if st.State != StateError || !st.Offline || !strings.Contains(st.Error, "server misbehaving") {
		t.Fatalf("status = %+v, want an offline error", st)
	}
	if n, want := dials.Load(), int32(len(fetchRetries)+1); n != want {
		t.Fatalf("dials = %d, want %d", n, want)
	}
	// A check that then works clears it.
	u.opts.Client = hub.srv.Client()
	if err := u.Check(context.Background()); err != nil {
		t.Fatalf("check: %v", err)
	}
	if st := u.Status(); st.Offline || st.Error != "" {
		t.Fatalf("status = %+v after a good check", st)
	}
}

func TestAWrongAnswerIsNotOffline(t *testing.T) {
	shortRetries(t)
	var calls atomic.Int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		calls.Add(1)
		w.WriteHeader(http.StatusBadGateway)
	}))
	defer srv.Close()
	u, err := New(Options{Hub: srv.URL, Project: Project, Current: "0.1.2", Target: "windows", Arch: "x86_64",
		Dir: t.TempDir(), PublicKey: PublicKey})
	if err != nil {
		t.Fatal(err)
	}
	_ = u.Check(context.Background())
	if st := u.Status(); st.State != StateError || st.Offline {
		t.Fatalf("status = %+v, want an error that is not offline", st)
	}
	if n := calls.Load(); n != 1 {
		t.Fatalf("the hub was asked %d times; an answer is not retried", n)
	}
}

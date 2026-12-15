package update

import (
	"context"
	"errors"
	"fmt"
	"io"
	"log"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"sync"
	"time"

	"aead.dev/minisign"

	"github.com/ProAnima/nearspan/core/internal/fallbackdns"
)

// State is where the updater is.
type State string

const (
	StateIdle        State = "idle"        // nothing newer (or not checked yet)
	StateChecking    State = "checking"    // asking the hub
	StateDownloading State = "downloading" // fetching the new release
	StateReady       State = "ready"       // downloaded and verified: can be installed
	StateInstalling  State = "installing"  // handed to the installer
	StateError       State = "error"       // the last check or download failed
)

// maxDownload caps a release file (a release is well under 200 MB): a hub
// or file host that sends more must not fill the disk.
const maxDownload = 512 << 20

// Status is what the UI shows.
type Status struct {
	Current  string `json:"current"`
	State    State  `json:"state"`
	Latest   string `json:"latest,omitempty"`
	Notes    string `json:"notes,omitempty"`
	Received int64  `json:"received,omitempty"`
	Total    int64  `json:"total,omitempty"`
	Error    string `json:"error,omitempty"`
	// Offline is set with Error when the hub or the file host could not
	// be reached at all (DNS, a refused or timed-out connection): the app
	// says so in words and the check is tried again soon.
	Offline   bool      `json:"offline,omitempty"`
	CheckedAt time.Time `json:"checked_at,omitempty"`
	// File is the verified installer or APK (Android installs it from the UI).
	File string `json:"file,omitempty"`
	// Enabled is false for a dev build or a platform without updates.
	Enabled bool   `json:"enabled"`
	Channel string `json:"channel"`
}

// Options configure an Updater.
type Options struct {
	// Hub is the ProAnima Hub's base URL, e.g. https://hub.proanima.net.
	Hub     string
	Project string
	// Current is this build's version; "dev" disables updates.
	Current string
	// Target and Arch name this platform ("windows", "x86_64").
	Target, Arch string
	// Platform is the latest.json entry this build installs; empty means
	// PlatformKey(Target, Arch).
	Platform string
	// Dir holds downloads (a folder only the service can write).
	Dir string
	// PublicKey is the minisign public key releases are signed with.
	PublicKey string
	Client    *http.Client
	// InstallID and Channel are read on every check (settings may change).
	InstallID func() string
	Channel   func() string
	// Every spaces automatic checks; zero means six hours.
	Every time.Duration
	// FirstAfter delays the first automatic check; zero means two minutes.
	FirstAfter time.Duration
	// RetryAfterError spaces the check after a failed one (when shorter
	// than Every); zero means fifteen minutes.
	RetryAfterError time.Duration
}

// Updater checks the hub and keeps the newest verified release ready.
type Updater struct {
	opts Options
	key  minisign.PublicKey
	kick chan struct{}

	mu     sync.Mutex
	status Status
	busy   bool
}

// New checks the options. A dev build or a missing key gives an Updater
// that never checks (Status says so).
func New(opts Options) (*Updater, error) {
	u := &Updater{opts: opts, kick: make(chan struct{}, 1)}
	u.status = Status{Current: opts.Current, State: StateIdle, Channel: u.channel()}
	if opts.PublicKey == "" || opts.Hub == "" || opts.Current == "" || opts.Current == "dev" {
		return u, nil
	}
	if err := u.key.UnmarshalText([]byte(opts.PublicKey)); err != nil {
		return nil, fmt.Errorf("update: public key: %w", err)
	}
	if u.opts.Client == nil {
		u.opts.Client = fallbackdns.Client(30 * time.Minute)
	}
	u.status.Enabled = true
	return u, nil
}

func (u *Updater) channel() string {
	if u.opts.Channel != nil {
		if c := u.opts.Channel(); c == "beta" {
			return c
		}
	}
	return "stable"
}

// Status returns the current state.
func (u *Updater) Status() Status {
	u.mu.Lock()
	defer u.mu.Unlock()
	st := u.status
	st.Channel = u.channel()
	return st
}

// CheckSoon asks Run to check now (the "Check for updates" button).
func (u *Updater) CheckSoon() {
	select {
	case u.kick <- struct{}{}:
	default:
	}
}

// Run checks shortly after start and then periodically until ctx ends.
func (u *Updater) Run(ctx context.Context) {
	if !u.Status().Enabled {
		return
	}
	first, every := u.opts.FirstAfter, u.opts.Every
	if first == 0 {
		first = 2 * time.Minute
	}
	if every == 0 {
		every = 6 * time.Hour
	}
	retry := u.opts.RetryAfterError
	if retry == 0 {
		retry = 15 * time.Minute
	}
	timer := time.NewTimer(first)
	defer timer.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-timer.C:
		case <-u.kick:
		}
		next := every
		if err := u.Check(ctx); err != nil && every > retry {
			// The hub or the download did not answer (a network that cuts
			// GitHub's file host, a VPN going up): try again soon, not in
			// six hours.
			next = retry
		}
		if !timer.Stop() {
			select {
			case <-timer.C:
			default:
			}
		}
		timer.Reset(next)
	}
}

// Check asks the hub for a newer release and, when there is one, downloads
// and verifies it. A release already downloaded is not fetched again.
func (u *Updater) Check(ctx context.Context) error {
	u.mu.Lock()
	if !u.status.Enabled || u.busy || u.status.State == StateInstalling {
		u.mu.Unlock()
		return nil
	}
	u.busy = true
	u.status.State, u.status.Error, u.status.Offline = StateChecking, "", false
	u.mu.Unlock()
	defer func() {
		u.mu.Lock()
		u.busy = false
		u.mu.Unlock()
	}()

	m, platform, err := u.fetchManifestRetrying(ctx)
	if err == nil && m == nil {
		u.finish(func(s *Status) { *s = Status{Current: s.Current, State: StateIdle, Enabled: true} })
		u.cleanup("")
		return nil
	}
	if err == nil {
		err = u.download(ctx, m, platform)
	}
	if err != nil {
		offline := fallbackdns.Unreachable(err)
		u.finish(func(s *Status) { s.State, s.Error, s.Offline = StateError, err.Error(), offline })
		return err
	}
	return nil
}

func (u *Updater) finish(change func(*Status)) {
	u.mu.Lock()
	defer u.mu.Unlock()
	change(&u.status)
	u.status.CheckedAt = time.Now()
}

// fetchRetries spaces the tries of a hub that could not be reached: a
// DNS server or a connection that fails once is often fine a moment
// later. Tests shorten it.
var fetchRetries = []time.Duration{2 * time.Second, 5 * time.Second}

// fetchManifestRetrying is fetchManifest, tried again after
// fetchRetries while the hub cannot be reached.
func (u *Updater) fetchManifestRetrying(ctx context.Context) (*Manifest, *Platform, error) {
	m, platform, err := u.fetchManifest(ctx)
	for _, wait := range fetchRetries {
		if err == nil || !fallbackdns.Unreachable(err) {
			break
		}
		select {
		case <-ctx.Done():
			return nil, nil, err
		case <-time.After(wait):
		}
		m, platform, err = u.fetchManifest(ctx)
	}
	return m, platform, err
}

// fetchManifest returns nil, nil when there is nothing newer.
func (u *Updater) fetchManifest(ctx context.Context) (*Manifest, *Platform, error) {
	endpoint := fmt.Sprintf("%s/v1/%s/update/%s/%s/%s?channel=%s",
		trimSlash(u.opts.Hub), url.PathEscape(u.opts.Project), url.PathEscape(u.opts.Target),
		url.PathEscape(u.opts.Arch), url.PathEscape(u.opts.Current), url.QueryEscape(u.channel()))
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, endpoint, nil)
	if err != nil {
		return nil, nil, err
	}
	if u.opts.InstallID != nil {
		req.Header.Set("X-Install-Id", u.opts.InstallID())
	}
	resp, err := u.opts.Client.Do(req)
	if err != nil {
		return nil, nil, fmt.Errorf("update: hub: %w", err)
	}
	defer resp.Body.Close()
	switch resp.StatusCode {
	case http.StatusNoContent:
		return nil, nil, nil
	case http.StatusOK:
	default:
		return nil, nil, fmt.Errorf("update: hub answered %s", resp.Status)
	}
	data, err := io.ReadAll(io.LimitReader(resp.Body, 1<<20))
	if err != nil {
		return nil, nil, fmt.Errorf("update: hub: %w", err)
	}
	m, err := ParseManifest(data)
	if err != nil {
		return nil, nil, err
	}
	if !Newer(m.Version, u.opts.Current) {
		return nil, nil, nil
	}
	key := u.opts.Platform
	if key == "" {
		key = PlatformKey(u.opts.Target, u.opts.Arch)
	}
	p, ok := m.Platforms[key]
	if !ok {
		return nil, nil, nil
	}
	return m, &p, nil
}

// download fetches the release into Dir and keeps it only if its signature
// checks out.
func (u *Updater) download(ctx context.Context, m *Manifest, p *Platform) error {
	if err := httpsOnly(p.URL); err != nil {
		return refuse(err)
	}
	sig, err := p.SignatureText()
	if err != nil {
		return err
	}
	name := filepath.Base(fileName(p.URL))
	final := filepath.Join(u.opts.Dir, m.Version+"-"+name)
	// The hub names the file: it must stay a plain file in the update folder
	// (the core writes and later runs it with the service's rights).
	if _, err := parseVersion(m.Version); err != nil || name == "." || name == ".." ||
		filepath.Dir(final) != filepath.Clean(u.opts.Dir) {
		return fmt.Errorf("update: the hub named the file %q: not a plain file name", m.Version+"-"+name)
	}
	// latest.json is not signed: its version and link count only when the
	// signature's trusted comment says the same. The comment is read before
	// the download; the Verify calls below then prove it came from the
	// release key, so a file is kept only when both hold.
	if err := checkSigned(sig, m.Version, name, u.opts.Current); err != nil {
		return refuse(err)
	}
	if ok, _ := u.verifyFile(final, sig); ok {
		u.ready(m, final)
		return nil
	}
	if err := os.MkdirAll(u.opts.Dir, 0o700); err != nil {
		return err
	}
	u.finish(func(s *Status) {
		s.State, s.Latest, s.Notes, s.Received, s.Total = StateDownloading, m.Version, m.Notes, 0, 0
	})
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, p.URL, nil)
	if err != nil {
		return err
	}
	if u.opts.InstallID != nil {
		req.Header.Set("X-Install-Id", u.opts.InstallID())
	}
	client := *u.opts.Client
	client.CheckRedirect = httpsRedirects(client.CheckRedirect)
	resp, err := client.Do(req)
	if err != nil {
		return fmt.Errorf("update: download: %w", err)
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("update: download answered %s", resp.Status)
	}
	if resp.ContentLength > maxDownload {
		return fmt.Errorf("update: the file is %d bytes, more than a release can be", resp.ContentLength)
	}
	tmp := final + ".part"
	f, err := os.Create(tmp)
	if err != nil {
		return err
	}
	// One byte over the cap is read to tell "too big" from "exactly the cap".
	body := io.LimitReader(resp.Body, maxDownload+1)
	reader := minisign.NewReader(&progress{r: body, u: u, total: resp.ContentLength})
	n, copyErr := io.Copy(f, reader)
	closeErr := f.Close()
	if copyErr == nil && n > maxDownload {
		copyErr = fmt.Errorf("the file is more than %d bytes", maxDownload)
	}
	if copyErr != nil || closeErr != nil {
		_ = os.Remove(tmp)
		return fmt.Errorf("update: download: %w", errors.Join(copyErr, closeErr))
	}
	if !reader.Verify(u.key, sig) {
		_ = os.Remove(tmp)
		return errors.New("update: the downloaded file's signature does not match: not installing it")
	}
	if err := os.Rename(tmp, final); err != nil {
		return err
	}
	u.ready(m, final)
	return nil
}

func (u *Updater) ready(m *Manifest, file string) {
	u.finish(func(s *Status) {
		*s = Status{Current: s.Current, State: StateReady, Latest: m.Version, Notes: m.Notes, File: file, Enabled: true}
	})
	u.cleanup(file)
}

// verifyFile checks a file already on disk.
func (u *Updater) verifyFile(path string, sig []byte) (bool, error) {
	f, err := os.Open(path)
	if err != nil {
		return false, err
	}
	defer f.Close()
	reader := minisign.NewReader(f)
	if _, err := io.Copy(io.Discard, reader); err != nil {
		return false, err
	}
	return reader.Verify(u.key, sig), nil
}

// Ready returns the verified file and its version, if one is waiting.
func (u *Updater) Ready() (file, version string, ok bool) {
	u.mu.Lock()
	defer u.mu.Unlock()
	if u.status.State != StateReady || u.status.File == "" {
		return "", "", false
	}
	return u.status.File, u.status.Latest, true
}

// MarkInstalling records that the installer took over (or reverts it).
func (u *Updater) MarkInstalling(on bool, err error) {
	u.mu.Lock()
	defer u.mu.Unlock()
	switch {
	case on:
		u.status.State = StateInstalling
	case err != nil:
		u.status.State, u.status.Error = StateError, err.Error()
	default:
		u.status.State = StateReady
	}
}

// cleanup removes older downloads, keeping keep.
func (u *Updater) cleanup(keep string) {
	entries, err := os.ReadDir(u.opts.Dir)
	if err != nil {
		return
	}
	for _, e := range entries {
		p := filepath.Join(u.opts.Dir, e.Name())
		if p != keep && !e.IsDir() {
			_ = os.Remove(p)
		}
	}
}

type progress struct {
	r     io.Reader
	u     *Updater
	total int64
	got   int64
	last  time.Time
}

func (p *progress) Read(b []byte) (int, error) {
	n, err := p.r.Read(b)
	p.got += int64(n)
	if time.Since(p.last) > 250*time.Millisecond || err != nil {
		p.last = time.Now()
		got, total := p.got, p.total
		p.u.mu.Lock()
		p.u.status.Received, p.u.status.Total = got, max(total, 0)
		p.u.mu.Unlock()
	}
	return n, err
}

// refuse logs why a release is not installed. Check puts the same text in
// Status.Error, which the app shows.
func refuse(err error) error {
	log.Printf("%v", err)
	return err
}

// httpsOnly refuses a download link that is not https (studio rule
// sec-upd-source): the request carries the install id, and a file fetched
// in the clear can be watched or swapped on the way.
func httpsOnly(raw string) error {
	if l, err := url.Parse(raw); err != nil || l.Scheme != "https" || l.Host == "" {
		return fmt.Errorf("update: %q is not an https link: not downloading it", raw)
	}
	return nil
}

// httpsRedirects keeps a download on https when the file host redirects
// (GitHub sends the file from another host).
func httpsRedirects(next func(*http.Request, []*http.Request) error) func(*http.Request, []*http.Request) error {
	return func(req *http.Request, via []*http.Request) error {
		if err := httpsOnly(req.URL.String()); err != nil {
			return refuse(err)
		}
		if next != nil {
			return next(req, via)
		}
		if len(via) >= 10 {
			return errors.New("stopped after 10 redirects")
		}
		return nil
	}
}

func trimSlash(s string) string {
	for len(s) > 0 && s[len(s)-1] == '/' {
		s = s[:len(s)-1]
	}
	return s
}

func fileName(raw string) string {
	if u, err := url.Parse(raw); err == nil && u.Path != "" {
		if name := filepath.Base(u.Path); name != "." && name != "/" {
			return name
		}
	}
	return "update.bin"
}

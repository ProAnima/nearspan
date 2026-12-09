package service

import (
	"context"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"slices"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/failover"
	"github.com/ProAnima/nearspan/core/panel"
	"github.com/ProAnima/nearspan/core/routereport"
)

// reportPanel takes route reports and keeps what it was sent.
type reportPanel struct {
	mu      sync.Mutex
	auth    []string
	reports []routereport.Report
}

func (p *reportPanel) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	if r.URL.Path != "/client/v1/route-reports" {
		w.WriteHeader(http.StatusNotFound)
		return
	}
	body, _ := io.ReadAll(r.Body)
	var rep routereport.Report
	if json.Unmarshal(body, &rep) != nil {
		w.WriteHeader(http.StatusBadRequest)
		return
	}
	p.mu.Lock()
	p.auth = append(p.auth, r.Header.Get("Authorization"))
	p.reports = append(p.reports, rep)
	p.mu.Unlock()
	_, _ = w.Write([]byte(`{"accepted":1,"duplicates":0,"ignored_routes":0}`))
}

func (p *reportPanel) received() ([]routereport.Report, []string) {
	p.mu.Lock()
	defer p.mu.Unlock()
	return slices.Clone(p.reports), slices.Clone(p.auth)
}

// reportsConfig is the panel fixture with another revision and, unless
// interval is 0, an offer of route reports.
func reportsConfig(t *testing.T, revision string, interval int) []byte {
	t.Helper()
	data, err := os.ReadFile("../contract/testdata/panel-config.json")
	if err != nil {
		t.Fatal(err)
	}
	var cfg map[string]any
	if err := json.Unmarshal(data, &cfg); err != nil {
		t.Fatal(err)
	}
	cfg["revision"] = revision
	if interval > 0 {
		cfg["route_reports"] = map[string]any{"interval_s": interval}
	}
	out, err := json.Marshal(cfg)
	if err != nil {
		t.Fatal(err)
	}
	return out
}

// enrollFor gives the service a device of the panel at base.
func enrollFor(svc *Service, base string) {
	svc.enroll.mu.Lock()
	svc.enroll.device = &deviceState{PanelBase: base, ID: "dev_0123456789abcdef", Name: "pc", Token: "device-token"}
	svc.enroll.mu.Unlock()
}

func queuedWindow(now time.Time) routereport.Window {
	from := now.UTC().Truncate(15 * time.Minute).Add(-15 * time.Minute)
	return routereport.Window{
		From: from.Format("2006-01-02T15:04:05Z"), To: from.Add(15 * time.Minute).Format("2006-01-02T15:04:05Z"),
		ConfigRevision: "r", ConnectedS: 60, Routes: []routereport.RouteWindow{},
	}
}

func fileExists(path string) bool {
	_, err := os.Stat(path)
	return err == nil
}

// The reports run only for a relay's config that offers them, with the
// setting on; turning the setting off stops them and erases the queue at
// once, a config without the offer stops them and keeps the queue, and
// leaving the relay erases it.
func TestRouteReportsFollowTheConfigAndTheSetting(t *testing.T) {
	rp := &reportPanel{}
	srv := httptest.NewServer(rp)
	defer srv.Close()
	dir := t.TempDir()
	svc, err := New(Options{
		StateDir: dir, Platform: configgen.Windows, BuildMesh: stubMeshBuild,
		Panel: func(string, panel.Endpoints) (*panel.Client, error) { return panel.New(srv.URL, panel.Endpoints{}) },
	})
	if err != nil {
		t.Fatal(err)
	}
	ctx := context.Background()
	queueFile := svc.path(routereport.FileName)
	collecting := func() bool { return svc.reports.agg.Load() != nil }

	// No relay, nothing enrolled: nothing.
	svc.tickReports()
	if collecting() {
		t.Fatal("collecting without a relay")
	}
	enrollFor(svc, srv.URL)
	if err := svc.ImportServerConfig(reportsConfig(t, "rev-offer-1", 900), ""); err != nil {
		t.Fatal(err)
	}
	svc.tickReports()
	if !collecting() {
		t.Fatal("a relay's config offers reports and the setting is on by default: collecting")
	}
	if err := svc.reportQueue("dev_0123456789abcdef").Add(queuedWindow(time.Now())); err != nil {
		t.Fatal(err)
	}
	if !fileExists(queueFile) {
		t.Fatal("the queue was not saved")
	}

	off := svc.Settings()
	no := false
	off.ServerReports = &no
	if err := svc.UpdateSettings(ctx, off); err != nil {
		t.Fatal(err)
	}
	if collecting() || fileExists(queueFile) {
		t.Fatalf("off must stop at once and erase the queue: collecting %v, file %v", collecting(), fileExists(queueFile))
	}
	svc.tickReports()
	if collecting() {
		t.Fatal("collecting with the setting off")
	}
	if data, _ := os.ReadFile(svc.path(localFile)); settingValue(t, data, "server_reports") != "false" {
		t.Fatalf("the setting was not saved: %s", data)
	}

	on := svc.Settings()
	on.ServerReports = nil
	if err := svc.UpdateSettings(ctx, on); err != nil {
		t.Fatal(err)
	}
	svc.tickReports()
	if !collecting() {
		t.Fatal("back on: collecting again")
	}

	// A config without the offer: nothing collected, the queue kept.
	if err := svc.reportQueue("dev_0123456789abcdef").Add(queuedWindow(time.Now())); err != nil {
		t.Fatal(err)
	}
	if err := svc.ImportServerConfig(reportsConfig(t, "rev-no-offer", 0), ""); err != nil {
		t.Fatal(err)
	}
	svc.tickReports()
	if collecting() || !fileExists(queueFile) {
		t.Fatalf("no offer: collecting %v, queue kept %v", collecting(), fileExists(queueFile))
	}

	// Leaving the relay erases the reports of it.
	if err := svc.LeaveRelay(ctx); err != nil {
		t.Fatal(err)
	}
	svc.tickReports()
	if collecting() || fileExists(queueFile) {
		t.Fatalf("after leaving the relay: collecting %v, file %v", collecting(), fileExists(queueFile))
	}
	if reps, _ := rp.received(); len(reps) != 0 {
		t.Fatalf("nothing closed, nothing may be sent: %+v", reps)
	}
}

func settingValue(t *testing.T, data []byte, key string) string {
	t.Helper()
	var m map[string]json.RawMessage
	if err := json.Unmarshal(data, &m); err != nil {
		t.Fatal(err)
	}
	return string(m[key])
}

// A 404 stops the reports until a config with another revision offers them
// again; a 401 until the device is enrolled again (another token).
func TestRouteReportsStopOnThePanelsAnswer(t *testing.T) {
	svc, err := New(Options{StateDir: t.TempDir(), Platform: configgen.Windows, BuildMesh: stubMeshBuild})
	if err != nil {
		t.Fatal(err)
	}
	enrollFor(svc, "https://relay.example.test")
	if err := svc.ImportServerConfig(reportsConfig(t, "rev-a", 900), ""); err != nil {
		t.Fatal(err)
	}
	collecting := func() bool { svc.tickReports(); return svc.reports.agg.Load() != nil }
	if !collecting() {
		t.Fatal("not collecting")
	}
	svc.reports.mu.Lock()
	svc.reports.stopRev = "rev-a"
	svc.reports.mu.Unlock()
	if collecting() {
		t.Fatal("collecting after a 404 for this revision")
	}
	if err := svc.ImportServerConfig(reportsConfig(t, "rev-b", 900), ""); err != nil {
		t.Fatal(err)
	}
	if !collecting() {
		t.Fatal("a new config offers reports again: collecting")
	}
	svc.reports.mu.Lock()
	svc.reports.stopTok = "device-token"
	svc.reports.mu.Unlock()
	if collecting() {
		t.Fatal("collecting after a 401 for this token")
	}
	svc.enroll.mu.Lock()
	svc.enroll.device.Token = "new-token"
	svc.enroll.mu.Unlock()
	if !collecting() {
		t.Fatal("enrolled again: collecting")
	}
}

// With a running VPN the probes of the relay's routes end up in a window
// that the panel receives, with the device token, after the window closed;
// the queue is empty again afterwards.
func TestRouteReportsLive(t *testing.T) {
	rp := &reportPanel{}
	srv := httptest.NewServer(rp)
	defer srv.Close()
	var offset atomic.Int64
	now := func() time.Time { return time.Now().Add(time.Duration(offset.Load())) }
	r := newLiveRigWith(t, nil, func(o *Options) {
		o.Now = now
		o.Panel = func(string, panel.Endpoints) (*panel.Client, error) { return panel.New(srv.URL, panel.Endpoints{}) }
	})
	defer func(prev time.Duration) { reportTick = prev }(reportTick)
	reportTick = 50 * time.Millisecond

	enrollFor(r.svc, srv.URL)
	if err := r.svc.ImportServerConfig(reportsConfig(t, "rev-live", 300), ""); err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunReports(ctx)
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	r.waitFor("primary", failover.ModePrimary, "vless-main")
	time.Sleep(300 * time.Millisecond)

	// Move the clock to 1.5 s before the end of a 5-minute window.
	cur := now()
	end := cur.Truncate(5 * time.Minute).Add(5 * time.Minute)
	offset.Add(int64(end.Add(-1500 * time.Millisecond).Sub(cur)))

	deadline := time.Now().Add(20 * time.Second)
	var got routereport.Window
	var auth string
	for time.Now().Before(deadline) && got.From == "" {
		reps, auths := rp.received()
		for i, rep := range reps {
			for _, w := range rep.Windows {
				for _, route := range w.Routes {
					if route.ID == "vless-main" && route.Probes > 0 {
						got, auth = w, auths[i]
					}
				}
			}
			if rep.Schema != routereport.Schema || rep.Client.Platform != "windows" || rep.Client.Version == "" {
				t.Fatalf("report header: %+v", rep)
			}
		}
		time.Sleep(50 * time.Millisecond)
	}
	if got.From == "" {
		reps, _ := rp.received()
		t.Fatalf("no window with probes of vless-main reached the panel: %+v", reps)
	}
	if auth != "Bearer device-token" || got.ConfigRevision != "rev-live" || got.ConnectedS <= 0 {
		t.Fatalf("window: %+v (auth %q)", got, auth)
	}
	for _, route := range got.Routes {
		if !slices.Contains(ladder, route.ID) || route.OK+route.Fail != route.Probes {
			t.Fatalf("route %+v", route)
		}
	}
	if v := got.Routes[slices.IndexFunc(got.Routes, func(r routereport.RouteWindow) bool { return r.ID == "vless-main" })]; v.OK == 0 || v.Latency == nil {
		t.Fatalf("vless-main answered: %+v", v)
	}
	waitFor(t, "the queue emptied", func() bool { return !fileExists(r.svc.path(routereport.FileName)) })
}

func waitFor(t *testing.T, what string, ok func() bool) {
	t.Helper()
	deadline := time.Now().Add(10 * time.Second)
	for time.Now().Before(deadline) {
		if ok() {
			return
		}
		time.Sleep(20 * time.Millisecond)
	}
	t.Fatalf("timed out waiting for %s", what)
}

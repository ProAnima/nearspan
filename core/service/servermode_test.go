package service

import (
	"context"
	"encoding/json"
	"errors"
	"maps"
	"net/http"
	"net/http/httptest"
	"net/netip"
	"os"
	"path/filepath"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/sagernet/sing-box/adapter"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/panel"
	"github.com/ProAnima/nearspan/core/wifi"
)

// systemSpy counts everything a core can do to the system beyond the
// private network's adapter. On a server nothing of it may ever happen.
type systemSpy struct {
	vpnBuilds, killSwitch, routeOwner, wifi atomic.Int32
}

// serverOptionsFor gives a service every hook the daemon gives it; the spy
// tells which were used.
func serverOptionsFor(dir string, spy *systemSpy) Options {
	return Options{
		StateDir: dir, Platform: configgen.Linux, Server: true, BuildMesh: stubMeshBuild,
		RetryBackoff: []time.Duration{50 * time.Millisecond},
		Build: func(configgen.Input) ([]byte, error) {
			spy.vpnBuilds.Add(1)
			return nil, errors.New("a server must never build a VPN config")
		},
		KillSwitch:     func(bool, []string) error { spy.killSwitch.Add(1); return nil },
		KillSwitchHeld: func() bool { spy.killSwitch.Add(1); return true },
		RouteOwner:     func(netip.Addr) (string, error) { spy.routeOwner.Add(1); return "eth0", nil },
		WiFi:           func() (wifi.Network, error) { spy.wifi.Add(1); return wifi.Network{SSID: "Home"}, nil },
	}
}

func newServer(t *testing.T, o Options) *Service {
	t.Helper()
	svc, err := New(o)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = svc.Shutdown() })
	return svc
}

func panelFixture(t *testing.T) []byte {
	t.Helper()
	data, err := os.ReadFile("../contract/testdata/panel-config.json")
	if err != nil {
		t.Fatal(err)
	}
	return data
}

// supervise runs the supervisor for a few ticks: on a core that may have a
// VPN, that is when it connects by itself.
func supervise(t *testing.T, svc *Service) {
	t.Helper()
	ticks := make(chan struct{}, 64)
	tick := func() {
		select {
		case ticks <- struct{}{}:
		default:
		}
	}
	svc.afterTick.Store(&tick)
	ctx, cancel := context.WithCancel(context.Background())
	done := make(chan struct{})
	go func() { defer close(done); svc.RunSupervisor(ctx) }()
	for range 3 {
		svc.pokeSupervisor()
		select {
		case <-ticks:
		case <-time.After(30 * time.Second):
			t.Fatal("the supervisor does not tick")
		}
	}
	cancel()
	<-done
	svc.afterTick.Store(nil)
}

// check: the server runs its private network and touched nothing else.
func (spy *systemSpy) check(t *testing.T, svc *Service, when string) {
	t.Helper()
	st := svc.Status()
	if !st.ServerMode || st.Connected || st.Wanted || st.Starting || st.CanConnect || st.Blocking {
		t.Errorf("%s: the status says a VPN may run: %+v", when, st)
	}
	if n := spy.vpnBuilds.Load(); n != 0 {
		t.Errorf("%s: a VPN config was built %d times", when, n)
	}
	if n := spy.killSwitch.Load(); n != 0 {
		t.Errorf("%s: the kill switch was touched %d times", when, n)
	}
	if n := spy.routeOwner.Load() + spy.wifi.Load(); n != 0 {
		t.Errorf("%s: the default route or the Wi-Fi was watched %d times", when, n)
	}
	local := svc.Settings()
	if local.AutoConnect || local.KillSwitch || !local.MeshAlways || len(local.TrustedWiFi) != 0 {
		t.Errorf("%s: settings that start a VPN: %+v", when, local)
	}
	if _, err := os.Stat(svc.path(wantFile)); !errors.Is(err, os.ErrNotExist) {
		t.Errorf("%s: an intent to have the VPN on is kept: %v", when, err)
	}
}

// The mode is in the state folder: whatever starts on it later - the same
// core after a restart, a newer one after an update, one not told that this
// is a server - has the private network and no VPN.
func TestServerNeverHasAVPN(t *testing.T) {
	t.Parallel()
	dir, spy := t.TempDir(), &systemSpy{}
	svc := newServer(t, serverOptionsFor(dir, spy))
	ctx := context.Background()
	if err := svc.ImportServerConfig(panelFixture(t), "hskey-auth-fixture"); err != nil {
		t.Fatal(err)
	}
	supervise(t, svc)
	waitStatus(t, svc, "the private network", func(st Status) bool { return st.MeshOnly })
	spy.check(t, svc, "after joining")

	// Every way to ask for a VPN.
	if err := svc.Start(ctx); !errors.Is(err, ErrServerMode) {
		t.Errorf("connect: %v, want ErrServerMode", err)
	}
	if err := svc.Connect(ctx); !errors.Is(err, ErrServerMode) {
		t.Errorf("the engine alone: %v, want ErrServerMode", err)
	}
	for name, edit := range map[string]func(*contract.LocalSettings){
		"auto-connect":    func(l *contract.LocalSettings) { l.AutoConnect = true },
		"kill switch":     func(l *contract.LocalSettings) { l.KillSwitch = true },
		"mesh not always": func(l *contract.LocalSettings) { l.MeshAlways = false },
		"trusted Wi-Fi":   func(l *contract.LocalSettings) { l.TrustedWiFi = []string{"Home"} },
	} {
		next := svc.Settings()
		edit(&next)
		if err := svc.UpdateSettings(ctx, next); !errors.Is(err, ErrServerMode) {
			t.Errorf("%s: %v, want ErrServerMode", name, err)
		}
	}
	for _, mode := range []configgen.Mode{configgen.ModeGlobal, configgen.ModeDirect, configgen.ModeRules} {
		_ = svc.SetMode(ctx, mode)
	}
	_ = svc.Reconnect(ctx)
	svc.applyKillSwitch()
	svc.NetworkChanged()
	supervise(t, svc)
	spy.check(t, svc, "after every request for a VPN")
	if !svc.Status().MeshOnly {
		t.Error("the refused requests took the private network down")
	}

	// A new config from the relay.
	var config map[string]any
	if err := json.Unmarshal(panelFixture(t), &config); err != nil {
		t.Fatal(err)
	}
	config["revision"] = "next"
	next, _ := json.Marshal(config)
	if err := svc.ImportServerConfig(next, ""); err != nil {
		t.Fatal(err)
	}
	supervise(t, svc)
	spy.check(t, svc, "after a new config from the relay")

	// A restart, an update: a new core on the same folder, also one that
	// is not told about the mode.
	for _, asked := range []bool{true, false} {
		if err := svc.Shutdown(); err != nil {
			t.Fatal(err)
		}
		o := serverOptionsFor(dir, spy)
		o.Server = asked
		svc = newServer(t, o)
		supervise(t, svc)
		waitStatus(t, svc, "the private network after a restart", func(st Status) bool { return st.MeshOnly })
		if err := svc.Start(ctx); !errors.Is(err, ErrServerMode) {
			t.Errorf("connect after a restart: %v, want ErrServerMode", err)
		}
		spy.check(t, svc, "after a restart")
	}

	// Deleting the data does not turn a server into a desktop.
	if err := svc.EraseData(ctx); err != nil {
		t.Fatal(err)
	}
	supervise(t, svc)
	spy.check(t, svc, "after the data was erased")
}

// The files of a core that had a VPN on, or files that cannot be read (the
// defaults then are "connect automatically" and "kill switch on"), start no
// VPN on a server.
func TestServerIgnoresAnotherInstallsFiles(t *testing.T) {
	t.Parallel()
	desktop := contract.DefaultLocalSettings()
	desktop.TrustedWiFi = []string{"Home"}
	on, err := json.Marshal(desktop)
	if err != nil {
		t.Fatal(err)
	}
	for name, settings := range map[string][]byte{
		"a desktop's settings": on, "damaged settings": []byte("{\x00\x00"), "no settings": nil,
	} {
		t.Run(name, func(t *testing.T) {
			t.Parallel()
			dir, spy := t.TempDir(), &systemSpy{}
			files := map[string][]byte{serverFile: panelFixture(t), wantFile: []byte("on\n")}
			if settings != nil {
				files[localFile] = settings
			}
			for file, data := range files {
				if err := os.WriteFile(filepath.Join(dir, file), data, 0o600); err != nil {
					t.Fatal(err)
				}
			}
			svc := newServer(t, serverOptionsFor(dir, spy))
			supervise(t, svc)
			waitStatus(t, svc, "the private network", func(st Status) bool { return st.MeshOnly })
			spy.check(t, svc, name)
		})
	}
}

// A desktop core on the same files does connect: the tests above would
// notice a server that does.
func TestDesktopOnTheSameFilesConnects(t *testing.T) {
	t.Parallel()
	dir, spy := t.TempDir(), &systemSpy{}
	if err := os.WriteFile(filepath.Join(dir, serverFile), panelFixture(t), 0o600); err != nil {
		t.Fatal(err)
	}
	o := serverOptionsFor(dir, spy)
	o.Server = false
	svc := newServer(t, o)
	supervise(t, svc)
	if spy.vpnBuilds.Load() == 0 || spy.killSwitch.Load() == 0 || svc.Status().ServerMode {
		t.Fatalf("a desktop core did not try to connect: %+v", svc.Status())
	}
}

func TestServerModeMark(t *testing.T) {
	t.Parallel()
	// Not asked for: no mark, an ordinary install.
	dir := t.TempDir()
	if on, err := loadServerMode(dir, false); on || err != nil {
		t.Fatalf("an ordinary install: %v %v", on, err)
	}
	if _, err := os.Stat(filepath.Join(dir, serverModeFile)); !errors.Is(err, os.ErrNotExist) {
		t.Fatalf("an ordinary install got the mark: %v", err)
	}
	// Asked for once, it stays; an emptied mark still counts.
	if on, err := loadServerMode(dir, true); !on || err != nil {
		t.Fatalf("asked for: %v %v", on, err)
	}
	if err := os.Truncate(filepath.Join(dir, serverModeFile), 0); err != nil {
		t.Fatal(err)
	}
	if on, err := loadServerMode(dir, false); !on || err != nil {
		t.Fatalf("an emptied mark: %v %v", on, err)
	}
	// It cannot be saved: the core does not start without it.
	if on, err := loadServerMode(filepath.Join(dir, "missing"), true); on || err == nil {
		t.Fatalf("a mark that was not saved: %v %v", on, err)
	}
	// A phone's private network is a VPN tunnel: no server there.
	if _, err := New(Options{StateDir: t.TempDir(), Platform: configgen.Android, Server: true}); err == nil {
		t.Fatal("a server on Android")
	}
}

// What a server runs, as the real generator makes it: no adapter that takes
// the system's traffic, no routes but the private network's.
func TestServerRunsOnlyThePrivateNetwork(t *testing.T) {
	t.Parallel()
	cfg, err := contract.Parse(panelFixture(t))
	if err != nil {
		t.Fatal(err)
	}
	in := configgen.Input{
		Server: cfg, Local: serverSettings(contract.DefaultLocalSettings()),
		Platform: configgen.Linux, StateDir: t.TempDir(),
	}
	mesh, err := configgen.BuildMesh(in)
	if err != nil {
		t.Fatal(err)
	}
	if err := onlyPrivateNetwork(mesh); err != nil {
		t.Fatalf("the private network's own config: %v", err)
	}
	vpn, err := configgen.Build(in)
	if err != nil {
		t.Fatal(err)
	}
	in.Platform = configgen.Android
	phone, err := configgen.BuildMesh(in)
	if err != nil {
		t.Fatal(err)
	}
	for name, config := range map[string]string{
		"the VPN's config":    string(vpn),
		"a phone's":           string(phone),
		"another interface":   `{"endpoints": [{"type": "wireguard", "system": true}]}`,
		"subnet routes":       `{"endpoints": [{"type": "tailscale", "accept_routes": true}]}`,
		"an exit node":        `{"endpoints": [{"type": "tailscale", "exit_node": "gw"}]}`,
		"being an exit node":  `{"endpoints": [{"type": "tailscale", "advertise_exit_node": true}]}`,
		"announcing the LAN":  `{"endpoints": [{"type": "tailscale", "advertise_routes": ["192.0.2.0/24"]}]}`,
		"a proxy for the LAN": `{"inbounds": [{"type": "mixed", "listen": "0.0.0.0"}]}`,
	} {
		if err := onlyPrivateNetwork([]byte(config)); !errors.Is(err, ErrServerMode) {
			t.Errorf("%s: %v, want ErrServerMode", name, err)
		}
	}
	if err := onlyPrivateNetwork([]byte("{")); err == nil {
		t.Error("a config that cannot be read passed")
	}
}

// machineOf is a computer with these ids, which a test may change.
type machineOf struct {
	ids atomic.Pointer[map[string]string]
}

func newMachine(ids map[string]string) *machineOf {
	m := &machineOf{}
	m.ids.Store(&ids)
	return m
}

func (m *machineOf) get() map[string]string { return maps.Clone(*m.ids.Load()) }

// copyState copies a state folder as cloning the disk does.
func copyState(t *testing.T, from string) string {
	t.Helper()
	to := filepath.Join(t.TempDir(), "state")
	if err := os.CopyFS(to, os.DirFS(from)); err != nil {
		t.Fatal(err)
	}
	return to
}

func TestACopiedServerStaysOutUntilItJoins(t *testing.T) {
	t.Parallel()
	fp := newFakePanel(t)
	srv := httptest.NewServer(fp)
	defer srv.Close()
	ctx := context.Background()
	original := map[string]string{"machine-id": "m-1", "product-uuid": "u-1"}
	options := func(dir string, ids map[string]string, erased *atomic.Int32) Options {
		o := serverOptionsFor(dir, &systemSpy{})
		// The fake panel's code is for this platform.
		o.Platform = configgen.Windows
		o.MachineIDs = newMachine(ids).get
		o.OnErase = func() { erased.Add(1) }
		return o
	}
	erased := &atomic.Int32{}
	first := newServer(t, options(t.TempDir(), original, erased))
	if err := first.Enroll(ctx, EnrollRequest{Server: srv.URL, Code: "7KQ4-PX2M"}); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(first.path("mesh/node.key"), []byte("the original's"), 0o600); err != nil {
		t.Fatal(err)
	}
	if data, _ := os.ReadFile(first.path(machineFile)); len(data) == 0 || strings.Contains(string(data), "m-1") ||
		strings.Contains(string(data), "u-1") {
		t.Fatalf("the machine's ids are kept as hashes: %s", data)
	}
	if err := first.Shutdown(); err != nil {
		t.Fatal(err)
	}
	dir := first.opts.StateDir

	// The same machine, also with an id that cannot be read this time.
	for name, ids := range map[string]map[string]string{
		"the same": original, "no board id": {"machine-id": "m-1"}, "nothing readable": nil,
	} {
		svc := newServer(t, options(copyState(t, dir), ids, erased))
		if svc.Status().MachineCopied {
			t.Errorf("%s: taken for a copy", name)
		}
	}

	// A virtual machine's clone has another board id, a container's another
	// machine-id.
	for name, ids := range map[string]map[string]string{
		"a cloned virtual machine": {"machine-id": "m-1", "product-uuid": "u-2"},
		"a cloned container":       {"machine-id": "m-2"},
	} {
		state := copyState(t, dir)
		svc := newServer(t, options(state, ids, erased))
		supervise(t, svc)
		if st := svc.Status(); !st.MachineCopied || st.MeshOnly {
			t.Fatalf("%s: the private network runs under the original's identity: %+v", name, st)
		}
		if _, err := svc.RefreshConfig(ctx); !errors.Is(err, ErrMachineCopied) {
			t.Errorf("%s: asked the relay in the original's name: %v", name, err)
		}
		if _, err := svc.IssueCode(ctx); !errors.Is(err, ErrMachineCopied) {
			t.Errorf("%s: a key in the original's name: %v", name, err)
		}
		if err := svc.SetNetwork(ctx, contract.Network{Kind: contract.NetworkRelay}, ""); !errors.Is(err, ErrMachineCopied) {
			t.Errorf("%s: the original's network: %v", name, err)
		}
		// It is still a copy after a restart.
		if err := svc.Shutdown(); err != nil {
			t.Fatal(err)
		}
		svc = newServer(t, options(state, ids, erased))
		if !svc.Status().MachineCopied {
			t.Fatalf("%s: forgotten after a restart", name)
		}
		// A key of its own: it joins as itself, with a new node.
		before := erased.Load()
		if err := svc.Enroll(ctx, EnrollRequest{Server: srv.URL, Code: "7KQ4-PX2M"}); err != nil {
			t.Fatal(err)
		}
		if _, err := os.Stat(svc.path("mesh/node.key")); !errors.Is(err, os.ErrNotExist) {
			t.Errorf("%s: the original's node key went on: %v", name, err)
		}
		if erased.Load() != before+1 {
			t.Errorf("%s: the install id is still the original's", name)
		}
		supervise(t, svc)
		waitStatus(t, svc, name+": the private network", func(st Status) bool { return st.MeshOnly && !st.MachineCopied })
		if err := svc.Shutdown(); err != nil {
			t.Fatal(err)
		}
		if svc = newServer(t, options(state, ids, erased)); svc.Status().MachineCopied {
			t.Errorf("%s: a copy again after joining", name)
		}
	}

	// The same machine with new hardware: an administrator says so.
	state, ids := copyState(t, dir), map[string]string{"machine-id": "m-1", "product-uuid": "u-3"}
	svc := newServer(t, options(state, ids, erased))
	if err := svc.ConfirmMachine(); err != nil {
		t.Fatal(err)
	}
	supervise(t, svc)
	waitStatus(t, svc, "the confirmed machine", func(st Status) bool { return st.MeshOnly && !st.MachineCopied })
	if _, err := os.Stat(svc.path("mesh/node.key")); err != nil {
		t.Errorf("the confirmed machine lost its node: %v", err)
	}
	if _, err := svc.RefreshConfig(ctx); err != nil {
		t.Errorf("the confirmed machine asks its relay: %v", err)
	}
	if err := svc.Shutdown(); err != nil {
		t.Fatal(err)
	}
	if svc = newServer(t, options(state, ids, erased)); svc.Status().MachineCopied {
		t.Error("the confirmation was forgotten")
	}
}

// A server prepared as a template has nothing to share: its copies are not
// "copies", and neither is an ordinary install moved to another computer.
func TestOnlyAJoinedServerHasCopies(t *testing.T) {
	t.Parallel()
	dir := t.TempDir()
	o := serverOptionsFor(dir, &systemSpy{})
	o.MachineIDs = newMachine(map[string]string{"machine-id": "m-1"}).get
	if err := newServer(t, o).Shutdown(); err != nil {
		t.Fatal(err)
	}
	o.MachineIDs = newMachine(map[string]string{"machine-id": "m-2"}).get
	if newServer(t, o).Status().MachineCopied {
		t.Fatal("a template that never joined")
	}

	o = serverOptionsFor(t.TempDir(), &systemSpy{})
	o.Server = false
	o.MachineIDs = func() map[string]string { t.Error("an ordinary install asked for the machine's ids"); return nil }
	if newServer(t, o).Status().MachineCopied {
		t.Fatal("an ordinary install")
	}
}

// Leaving takes the server out of the relay and of its own network, node
// and all, and it can join again.
func TestServerLeavesItsNetworks(t *testing.T) {
	t.Parallel()
	dir, spy := t.TempDir(), &systemSpy{}
	o := serverOptionsFor(dir, spy)
	o.MachineIDs = newMachine(map[string]string{"machine-id": "m-1"}).get
	svc := newServer(t, o)
	ctx := context.Background()
	own := contract.Network{Kind: contract.NetworkHeadscale, ControlURL: "https://hs.example.com"}
	if err := svc.SetNetwork(ctx, own, "hskey-auth-own"); err != nil {
		t.Fatal(err)
	}
	if err := svc.ImportServerConfig(panelFixture(t), "hskey-auth-fixture"); err != nil {
		t.Fatal(err)
	}
	if st := svc.Status(); st.Network != contract.NetworkHeadscale {
		t.Fatalf("its own network: %q", st.Network)
	}
	if _, err := svc.LeaveNetworks(ctx); err != nil {
		t.Fatal(err)
	}
	st := svc.Status()
	if st.Enrolled || st.Network != contract.NetworkNone {
		t.Fatalf("after leaving: %+v", st)
	}
	left, err := os.ReadDir(dir)
	if err != nil {
		t.Fatal(err)
	}
	for _, e := range left {
		if name := e.Name(); name == serverFile || name == deviceFile || name == meshKeyFile || strings.HasPrefix(name, "mesh-") {
			t.Errorf("%s stayed after leaving", name)
		}
	}
	supervise(t, svc)
	if st := svc.Status(); st.MeshOnly || st.MeshError != "" {
		t.Errorf("a private network after leaving: %+v", st)
	}
	if _, err := svc.LeaveNetworks(ctx); err != nil {
		t.Errorf("leaving twice: %v", err)
	}
	spy.check(t, svc, "after leaving")
}

// serverKey is a key for servers as the relay writes it: its letters count.
const serverKey = "nss_aB3-dE6_gH9jK2mN5pQ8sT1vW4xY7zA0"

// A server joins with a server key, keeps a config that calls it a server,
// and tells the relay when it leaves. A copy never does: the relay would
// remove the original. A relay that is too old or gone does not keep it from
// leaving.
func TestServerTellsTheRelayItLeaves(t *testing.T) {
	t.Parallel()
	var fixture map[string]any
	if err := json.Unmarshal(panelFixture(t), &fixture); err != nil {
		t.Fatal(err)
	}
	fixture["device"].(map[string]any)["kind"] = "server"
	var leaves, leaveStatus atomic.Int32
	relay := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if !strings.Contains(r.Header.Get(panel.FeaturesHeader), panel.ServerFeature) {
			t.Errorf("%s: the server did not name itself", r.URL.Path)
		}
		switch r.URL.Path {
		case "/client/v1/enroll":
			var body map[string]string
			_ = json.NewDecoder(r.Body).Decode(&body)
			if body["code"] != serverKey {
				t.Errorf("the relay got the key %q", body["code"])
			}
			_ = json.NewEncoder(w).Encode(map[string]any{"device": fixture["device"], "device_token": "token-1",
				"mesh_auth_key": "hskey-auth-fixture", "config": fixture})
		case "/client/v1/leave":
			leaves.Add(1)
			if r.Header.Get("Authorization") != "Bearer token-1" {
				t.Errorf("leave without the device's token")
			}
			w.WriteHeader(int(leaveStatus.Load()))
			if leaveStatus.Load() == http.StatusOK {
				_, _ = w.Write([]byte(`{"left": true}`))
			} else {
				_, _ = w.Write([]byte(`{"detail": "Unknown or revoked device"}`))
			}
		default:
			w.WriteHeader(http.StatusNotFound)
		}
	}))
	defer relay.Close()

	ctx := context.Background()
	for _, c := range []struct {
		name           string
		status         int32
		copied, listed bool
		leaves         int32
	}{
		{name: "told", status: http.StatusOK, leaves: 1},
		{name: "removed there already", status: http.StatusUnauthorized, leaves: 1},
		{name: "an older relay", status: http.StatusNotFound, listed: true, leaves: 1},
		{name: "a relay in trouble", status: http.StatusBadGateway, listed: true, leaves: 1},
		{name: "a copy", status: http.StatusOK, copied: true},
	} {
		leaves.Store(0)
		leaveStatus.Store(c.status)
		machine := newMachine(map[string]string{"machine-id": "m-1"})
		o := serverOptionsFor(t.TempDir(), &systemSpy{})
		o.MachineIDs = machine.get
		svc := newServer(t, o)
		if err := svc.Enroll(ctx, EnrollRequest{Server: relay.URL, Code: serverKey}); err != nil {
			t.Fatalf("%s: %v", c.name, err)
		}
		if c.copied {
			if err := svc.Shutdown(); err != nil {
				t.Fatal(err)
			}
			o.MachineIDs = newMachine(map[string]string{"machine-id": "m-2"}).get
			if svc = newServer(t, o); !svc.Status().MachineCopied {
				t.Fatal("the copy was not noticed")
			}
		}
		listed, err := svc.LeaveNetworks(ctx)
		if err != nil || listed != c.listed || leaves.Load() != c.leaves {
			t.Errorf("%s: listed %v, %d calls, %v; want %v, %d", c.name, listed, leaves.Load(), err, c.listed, c.leaves)
		}
		if svc.Status().Enrolled {
			t.Errorf("%s: still in the relay's network", c.name)
		}
	}
}

// lostServer is a private network whose status changes without a word from
// the engine; each subscription begins with the state as it is.
type lostServer struct {
	adapter.TailscaleEndpoint
	online atomic.Bool
	out    atomic.Bool
}

func (l *lostServer) SubscribeTailscaleStatus(ctx context.Context, fn func(*adapter.TailscaleEndpointStatus)) error {
	state := "Running"
	if l.out.Load() {
		state = meshNeedsLogin
	}
	fn(&adapter.TailscaleEndpointStatus{BackendState: state, Self: &adapter.TailscalePeer{Online: l.online.Load()}})
	<-ctx.Done()
	return ctx.Err()
}

// A server nobody looks at still knows that it lost the network's server.
func TestServerNoticesItIsCutOff(t *testing.T) {
	t.Parallel()
	svc := newServer(t, serverOptionsFor(t.TempDir(), &systemSpy{}))
	mesh := &lostServer{}
	mesh.online.Store(true)
	ctx, stop := context.WithCancel(context.Background())
	done := make(chan struct{})
	go func() { defer close(done); svc.askMesh(ctx, mesh, 5*time.Millisecond) }()
	defer func() { stop(); <-done; svc.mesh.Store(nil) }()
	for _, online := range []bool{true, false, true} {
		mesh.online.Store(online)
		deadline := time.Now().Add(20 * time.Second)
		for {
			if info := svc.Mesh(); info.State == "Running" && info.Online == online {
				break
			}
			if time.Now().After(deadline) {
				t.Fatalf("online %v was not noticed", online)
			}
			time.Sleep(time.Millisecond)
		}
	}
	// Taken out of the network: the relay is asked why, once.
	mesh.out.Store(true)
	select {
	case <-svc.enroll.kick:
	case <-time.After(20 * time.Second):
		t.Fatal("the relay was not asked")
	}
	select {
	case <-svc.enroll.kick:
		t.Error("the relay was asked again")
	case <-time.After(100 * time.Millisecond):
	}
}

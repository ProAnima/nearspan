package service

import (
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/failover"
)

// A device without a relay: nothing to connect through until the user adds
// a server; then it connects through it alone.
func TestConnectsWithoutARelay(t *testing.T) {
	t.Parallel()
	probe, proxies := newProbeAndProxies(t, "u-0000000001")
	svc, err := New(Options{
		StateDir: t.TempDir(), Platform: configgen.Windows, Policy: fastPolicy(),
		Build: liveBuild(proxies, nil), BuildMesh: stubMeshBuild, ProbeTargets: []string{probe},
		RetryBackoff: []time.Duration{100 * time.Millisecond}, DeviceName: "laptop",
	})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = svc.Shutdown() })

	st := svc.Status()
	if st.Enrolled || st.CanConnect || st.Network != contract.NetworkNone || st.Device.Name != "laptop" {
		t.Fatalf("a fresh device without a relay: %+v", st)
	}
	if err := svc.Start(context.Background()); !errors.Is(err, ErrNoRoutes) {
		t.Fatalf("no route yet: want ErrNoRoutes, got %v", err)
	}

	next := svc.Settings()
	next.ExtraRoutes = []contract.ExtraRoute{{ID: "u-0000000001", Label: "My server", Link: "trojan://secret@127.0.0.1:443?sni=example.com"}}
	if err := svc.UpdateSettings(context.Background(), next); err != nil {
		t.Fatal(err)
	}
	if st := svc.Status(); !st.CanConnect || len(st.Routes) != 1 || st.Routes[0].Protocol != "trojan" {
		t.Fatalf("one own route: %+v", st)
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go svc.RunSupervisor(ctx)
	if err := svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	waitStatus(t, svc, "on the own route", func(st Status) bool {
		return st.Connected && st.Failover.Mode == failover.ModePrimary && st.Failover.Active == "u-0000000001"
	})
}

// The user's order is the failover priority and the order the UI lists.
func TestRouteOrderIsTheLadder(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	next := r.svc.Settings()
	next.RouteOrder = []string{"trojan-main", "vless-ingress"}
	if err := r.svc.UpdateSettings(context.Background(), next); err != nil {
		t.Fatal(err)
	}
	var got []string
	for _, rt := range r.svc.Status().Routes {
		got = append(got, rt.ID)
	}
	if strings.Join(got, ",") != "trojan-main,vless-ingress,vless-main,hy2-main" {
		t.Fatalf("the listed order: %v", got)
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	r.waitFor("the user's first route", failover.ModePrimary, "trojan-main")
}

// Joining an own Headscale keeps its key in that network's own folder;
// switching networks never mixes their node state.
func TestSetNetworkKeepsEachNetworkApart(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	ctx := context.Background()
	if err := r.svc.SetNetwork(ctx, contract.Network{Kind: contract.NetworkHeadscale, ControlURL: "https://hs.example.com/"}, "  hskey-123  "); err != nil {
		t.Fatal(err)
	}
	info := r.svc.Mesh()
	if info.Network != contract.NetworkHeadscale || info.ControlURL != "https://hs.example.com" {
		t.Fatalf("the own Headscale: %+v", info)
	}
	matches, _ := filepath.Glob(filepath.Join(r.svc.opts.StateDir, "mesh-headscale-*", "auth.key"))
	if len(matches) != 1 {
		t.Fatalf("the key lives in the network's own folder: %v", matches)
	}
	if data, _ := os.ReadFile(matches[0]); string(data) != "hskey-123" {
		t.Fatalf("the key, trimmed: %q", data)
	}
	if err := r.svc.SetNetwork(ctx, contract.Network{Kind: "zerotier"}, ""); err == nil {
		t.Fatal("an unknown network kind must be refused")
	}
	if err := r.svc.SetNetwork(ctx, contract.Network{Kind: contract.NetworkTailscale}, ""); err != nil {
		t.Fatal(err)
	}
	if info := r.svc.Mesh(); info.Network != contract.NetworkTailscale || info.ControlURL != contract.TailscaleControlURL {
		t.Fatalf("Tailscale: %+v", info)
	}
	if err := r.svc.SetNetwork(ctx, contract.Network{Kind: contract.NetworkRelay}, ""); err != nil {
		t.Fatal(err)
	}
	if info := r.svc.Mesh(); info.Network != contract.NetworkRelay {
		t.Fatalf("back on the relay's network: %+v", info)
	}
}

func TestFoldersComeFromTheRelayOrTheDevice(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	r.svc.mu.Lock()
	r.svc.server.DeviceFolders = []contract.Folder{{Name: "Office", Devices: []string{"home-pc"}}}
	r.svc.mu.Unlock()
	if info := r.svc.Mesh(); info.FolderSource != "relay" || !info.RelayFolders || len(info.Folders) != 1 {
		t.Fatalf("the relay's folders by default: %+v", info)
	}
	next := r.svc.Settings()
	next.FolderSource = "local"
	next.Folders = []contract.Folder{{Name: "Home", Devices: []string{"phone"}}, {Name: "Work"}}
	if err := r.svc.UpdateSettings(context.Background(), next); err != nil {
		t.Fatal(err)
	}
	if info := r.svc.Mesh(); info.FolderSource != "local" || len(info.Folders) != 2 || info.Folders[0].Name != "Home" {
		t.Fatalf("the device's own folders: %+v", info)
	}
}

func newProbeAndProxies(t *testing.T, ids ...string) (string, map[string]*switchableProxy) {
	probe := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusNoContent) }))
	t.Cleanup(probe.Close)
	proxies := map[string]*switchableProxy{}
	for _, id := range ids {
		proxies[id] = newProxy(t)
	}
	return probe.URL, proxies
}

// Reordering again and again on a running VPN (a drag, then another) keeps
// it up and ends on the user's latest first route; nothing hangs.
func TestReorderingOnARunningVPN(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	r.waitFor("relay primary", failover.ModePrimary, "vless-main")
	orders := [][]string{
		{"trojan-main", "vless-main", "vless-ingress", "hy2-main"},
		{"hy2-main", "trojan-main", "vless-main", "vless-ingress"},
		{"vless-ingress", "hy2-main", "trojan-main", "vless-main"},
		{"trojan-main", "vless-ingress", "hy2-main", "vless-main"},
	}
	for i := range 3 {
		for _, order := range orders {
			next := r.svc.Settings()
			next.RouteOrder = order
			done := make(chan error, 1)
			go func() { done <- r.svc.UpdateSettings(ctx, next) }()
			select {
			case err := <-done:
				if err != nil {
					t.Fatalf("round %d: %v", i, err)
				}
			case <-time.After(20 * time.Second):
				t.Fatalf("round %d: reordering hangs", i)
			}
		}
	}
	r.waitFor("the latest first route", failover.ModePrimary, "trojan-main")
	if st := r.svc.Status(); !st.Connected {
		t.Fatalf("still connected: %+v", st)
	}
}

package service

import (
	"bufio"
	"context"
	"encoding/json"
	"errors"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"slices"
	"sync/atomic"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/failover"
)

// switchableProxy is an HTTP CONNECT proxy that can be "cut" like a blocked
// route: while down it refuses new tunnels.
type switchableProxy struct {
	ln net.Listener
	up atomic.Bool
}

func newProxy(t *testing.T) *switchableProxy {
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	p := &switchableProxy{ln: ln}
	p.up.Store(true)
	go func() {
		for {
			conn, err := ln.Accept()
			if err != nil {
				return
			}
			go p.serve(conn)
		}
	}()
	t.Cleanup(func() { _ = ln.Close() })
	return p
}

func (p *switchableProxy) serve(conn net.Conn) {
	defer conn.Close()
	req, err := http.ReadRequest(bufio.NewReader(conn))
	if err != nil || req.Method != http.MethodConnect || !p.up.Load() {
		return // a blocked route: the tunnel never opens
	}
	upstream, err := net.DialTimeout("tcp", req.Host, 2*time.Second)
	if err != nil {
		return
	}
	defer upstream.Close()
	_, _ = io.WriteString(conn, "HTTP/1.1 200 Connection established\r\n\r\n")
	go func() {
		_, _ = io.Copy(upstream, conn)
		// The client hung up: end the tunnel (else it waits on upstream).
		_ = upstream.Close()
	}()
	_, _ = io.Copy(conn, upstream)
}

func (p *switchableProxy) port() int { return p.ln.Addr().(*net.TCPAddr).Port }

var ladder = []string{"vless-main", "vless-ingress", "hy2-main", "trojan-main"}

// liveBuild runs the real engine without a TUN: a loopback inbound and one
// HTTP-proxy outbound per route of the ladder, each through its own proxy.
func liveBuild(proxies map[string]*switchableProxy, fail *atomic.Int32) BuildFunc {
	return func(in configgen.Input) ([]byte, error) {
		if fail != nil && fail.Add(-1) >= 0 {
			return nil, errors.New("simulated start failure (network not ready)")
		}
		ids := in.Local.LadderIDs(in.Server)
		def := ids[0]
		if in.Local.PinnedRoute != "" {
			def = in.Local.PinnedRoute
		} else if slices.Contains(ids, in.StartRoute) {
			def = in.StartRoute
		}
		members := append(append([]string(nil), ids...), "direct")
		outbounds := []any{map[string]any{"type": "selector", "tag": "proxy", "outbounds": members, "default": def, "interrupt_exist_connections": false}}
		for _, id := range in.Local.UsedGroups() {
			// Sorted like configgen's: an order is the controller's business.
			ladder := slices.Sorted(slices.Values(in.Local.GroupLadder(in.Server, id)))
			outbounds = append(outbounds, map[string]any{"type": "selector", "tag": configgen.GroupTag(id), "outbounds": ladder, "default": ladder[0]})
		}
		for _, id := range ids {
			// Routes added by a test (a subscription) share the first proxy.
			p := proxies[id]
			if p == nil {
				p = proxies[ladder[0]]
			}
			outbounds = append(outbounds, map[string]any{"type": "http", "tag": id, "server": "127.0.0.1", "server_port": p.port()})
		}
		outbounds = append(outbounds, map[string]any{"type": "direct", "tag": "direct"})
		// The user's direct domains: a change of them is a change of the
		// tunnel (a restart), as with the real configgen.
		rules := []any{}
		for _, r := range in.Local.Rules {
			if r.Kind == contract.KindDomain && r.Action == contract.ActionDirect {
				rules = append(rules, map[string]any{"domain_suffix": []string{r.Value}, "outbound": "direct"})
			}
		}
		return json.Marshal(map[string]any{
			"log":       map[string]any{"level": "error"},
			"inbounds":  []any{map[string]any{"type": "mixed", "tag": "in", "listen": "127.0.0.1", "listen_port": 0}},
			"outbounds": outbounds,
			"route":     map[string]any{"final": "proxy", "rules": rules},
		})
	}
}

func fastPolicy() failover.Policy {
	return failover.Policy{
		CheckInterval: 150 * time.Millisecond, FailThreshold: 3, ProbeTimeout: 800 * time.Millisecond,
		RecoverInterval: 200 * time.Millisecond, RecoverSuccesses: 2, RecoverMin: 300 * time.Millisecond,
		FlapWindow: time.Second, HoldMax: 3 * time.Second, StableReset: 10 * time.Second,
		Backoff: []time.Duration{100 * time.Millisecond, 200 * time.Millisecond}, RefreshEvery: 3,
	}
}

type liveRig struct {
	t       *testing.T
	svc     *Service
	proxies map[string]*switchableProxy
}

func newLiveRig(t *testing.T, fail *atomic.Int32) *liveRig {
	return newLiveRigWith(t, fail, nil)
}

// newLiveRigWith lets a test adjust the service options.
func newLiveRigWith(t *testing.T, fail *atomic.Int32, adjust func(*Options)) *liveRig {
	probe := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusNoContent) }))
	t.Cleanup(probe.Close)
	proxies := map[string]*switchableProxy{}
	for _, id := range ladder {
		proxies[id] = newProxy(t)
	}
	opts := Options{
		StateDir: t.TempDir(), Platform: configgen.Windows, Policy: fastPolicy(),
		Build: liveBuild(proxies, fail), BuildMesh: stubMeshBuild, ProbeTargets: []string{probe.URL},
		RetryBackoff: []time.Duration{100 * time.Millisecond},
	}
	if adjust != nil {
		adjust(&opts)
	}
	svc, err := New(opts)
	if err != nil {
		t.Fatal(err)
	}
	fixture, err := os.ReadFile("../contract/testdata/panel-config.json")
	if err != nil {
		t.Fatal(err)
	}
	if err := svc.ImportServerConfig(fixture, ""); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = svc.Shutdown() })
	return &liveRig{t: t, svc: svc, proxies: proxies}
}

func (r *liveRig) waitFor(desc string, mode failover.Mode, active string) {
	r.t.Helper()
	deadline := time.Now().Add(30 * time.Second)
	for time.Now().Before(deadline) {
		f := r.svc.Status().Failover
		if f.Mode == mode && f.Active == active {
			return
		}
		time.Sleep(50 * time.Millisecond)
	}
	f := r.svc.Status().Failover
	r.t.Fatalf("%s: want %s/%q, got %s/%q", desc, mode, active, f.Mode, f.Active)
}

func (r *liveRig) set(up bool, ids ...string) {
	for _, id := range ids {
		r.proxies[id].up.Store(up)
	}
}

func TestLiveFailoverWalksTheWholeLadderAndComesBack(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	r.waitFor("start on the primary", failover.ModePrimary, "vless-main")

	r.set(false, "vless-main")
	r.waitFor("primary cut", failover.ModeReserve, "vless-ingress")

	r.set(false, "vless-ingress", "hy2-main")
	r.waitFor("two reserves cut too", failover.ModeReserve, "trojan-main")

	r.set(false, "trojan-main")
	r.waitFor("everything cut", failover.ModeReconnecting, "")

	r.set(true, "hy2-main")
	r.waitFor("any route back", failover.ModeReserve, "hy2-main")

	r.set(true, "vless-main", "vless-ingress", "trojan-main")
	r.waitFor("primary stable again", failover.ModePrimary, "vless-main")

	events := 0
	_, evs := r.svc.Traffic(0)
	for _, e := range evs {
		if e.Kind == failover.EventSwitched || e.Kind == failover.EventAllDown {
			events++
		}
	}
	if events < 5 {
		t.Fatalf("expected the timeline to record every switch, got %d events: %+v", events, evs)
	}
}

func TestLiveStartSkipsDeadRoutes(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	r.set(false, "vless-main", "vless-ingress")
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	r.waitFor("first answering route", failover.ModeReserve, "hy2-main")
}

func TestSupervisorRetriesAFailedStart(t *testing.T) {
	t.Parallel()
	var fail atomic.Int32
	fail.Store(2) // the first two attempts fail like a network that is not up yet
	r := newLiveRig(t, &fail)
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()

	// The supervisor starts after Start has failed: running beside it, it
	// auto-connects (on by default) and races Start for the failures the
	// rig hands out, so on a slow runner it used both up and Start found
	// the VPN already up (Windows CI, run 50256871291).
	if err := r.svc.Start(ctx); err == nil {
		t.Fatal("the first attempt was set up to fail")
	}
	st := r.svc.Status()
	if !st.Wanted || st.Connected {
		t.Fatalf("intent must survive a failed attempt: %+v", st)
	}
	go r.svc.RunSupervisor(ctx)
	r.waitFor("connected after retries", failover.ModePrimary, "vless-main")

	if err := r.svc.Stop(); err != nil {
		t.Fatal(err)
	}
	time.Sleep(400 * time.Millisecond)
	if st := r.svc.Status(); st.Connected || st.Wanted {
		t.Fatalf("after Stop the supervisor must leave it disconnected: %+v", st)
	}
}

func TestAutoConnectOnSupervisorStart(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	r.waitFor("auto-connect at start-up", failover.ModePrimary, "vless-main")

	off := r.svc.Settings()
	off.AutoConnect = false
	if err := r.svc.UpdateSettings(ctx, off); err != nil {
		t.Fatal(err)
	}
	_ = r.svc.Stop()
	again, err := New(Options{StateDir: r.svc.opts.StateDir, Platform: configgen.Windows, BuildMesh: stubMeshBuild})
	if err != nil {
		t.Fatal(err)
	}
	if again.Settings().AutoConnect {
		t.Fatal("auto-connect off must persist")
	}
}

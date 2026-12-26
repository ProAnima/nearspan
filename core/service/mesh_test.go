package service

import (
	"context"
	"encoding/json"
	"errors"
	"sync/atomic"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/engine"
)

// stubMeshBuild stands in for the private network in tests: a config that
// starts offline, so no test talks to the real Headscale.
func stubMeshBuild(configgen.Input) ([]byte, error) {
	return json.Marshal(map[string]any{
		"log":       map[string]any{"level": "error"},
		"outbounds": []any{map[string]any{"type": "direct", "tag": "direct"}},
	})
}

func waitStatus(t *testing.T, svc *Service, what string, ok func(Status) bool) {
	t.Helper()
	// Generous: it returns as soon as the state is there, and a loaded CI
	// machine can take seconds to start an engine.
	deadline := time.Now().Add(30 * time.Second)
	for time.Now().Before(deadline) {
		if ok(svc.Status()) {
			return
		}
		time.Sleep(50 * time.Millisecond)
	}
	t.Fatalf("timed out waiting for %s: %+v", what, svc.Status())
}

func TestPrivateNetworkStaysUpWithoutVPN(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)

	// Auto-connect brings the VPN up; on Windows the mesh runs beside it.
	waitStatus(t, r.svc, "VPN up", func(st Status) bool { return st.Connected && !st.MeshOnly })
	waitMeshEngine(t, r.svc)
	meshBefore := r.svc.meshEngine()

	// "Disconnect" turns the VPN off but keeps the device reachable.
	if err := r.svc.Stop(); err != nil {
		t.Fatal(err)
	}
	if st := r.svc.Status(); st.Connected || !st.MeshOnly {
		t.Fatalf("after Disconnect the private network must stay up: %+v", st)
	}

	// Toggling the VPN never restarts the private network (RDP stays up).
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	if st := r.svc.Status(); !st.Connected || st.MeshOnly {
		t.Fatalf("VPN must be up again: %+v", st)
	}
	if r.svc.meshEngine() != meshBefore {
		t.Fatal("the mesh engine must survive Disconnect and Connect")
	}

	// The setting switches the always-on mesh off.
	_ = r.svc.Stop()
	off := r.svc.Settings()
	off.MeshAlways = false
	if err := r.svc.UpdateSettings(ctx, off); err != nil {
		t.Fatal(err)
	}
	waitStatus(t, r.svc, "mesh off by setting", func(st Status) bool { return !st.MeshOnly && !st.Connected })

	on := r.svc.Settings()
	on.MeshAlways = true
	if err := r.svc.UpdateSettings(ctx, on); err != nil {
		t.Fatal(err)
	}
	waitStatus(t, r.svc, "mesh back on", func(st Status) bool { return st.MeshOnly })

	// Exiting the core stops everything.
	if err := r.svc.Shutdown(); err != nil {
		t.Fatal(err)
	}
	cancel()
	if st := r.svc.Status(); st.MeshOnly || st.Connected {
		t.Fatalf("Shutdown must stop both engines: %+v", st)
	}
}

// iOS: the core in the app, with the tunnel off, has no tunnel to open. By
// itself it starts neither the VPN (auto-connect is on by default) nor the
// private network, so the app opens without an error nobody caused.
func TestACoreWithoutATunnelStartsNothingByItself(t *testing.T) {
	t.Parallel()
	ticks := make(chan struct{}, 100)
	starts := &atomic.Int32{}
	r := newLiveRigWith(t, nil, func(o *Options) { o.NoTunnel = true })
	r.svc.startMesh = func(context.Context, []byte) (*engine.Engine, error) {
		starts.Add(1)
		return nil, errors.New("VPN permission is not granted")
	}
	if s := r.svc.Settings(); !s.AutoConnect || !s.MeshAlways {
		t.Fatalf("the test needs the defaults: %+v", s)
	}
	tick := func() {
		select {
		case ticks <- struct{}{}:
		default:
		}
	}
	r.svc.afterTick.Store(&tick)
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	for range 2 {
		r.svc.pokeSupervisor()
		<-ticks
	}
	if st := r.svc.Status(); st.Wanted || st.Connected || st.LastError != "" || st.MeshError != "" || !st.NextRetryAt.IsZero() {
		t.Fatalf("nothing was asked for: %+v", st)
	}
	if n := starts.Load(); n != 0 {
		t.Fatalf("the private network was started %d times", n)
	}
}

func TestPrivateNetworkCoversAFailedVPNStart(t *testing.T) {
	t.Parallel()
	fail := &atomic.Int32{}
	fail.Store(2)
	r := newLiveRig(t, fail)
	off := r.svc.Settings()
	off.AutoConnect = false
	if err := r.svc.UpdateSettings(context.Background(), off); err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()

	// The supervisor starts after the failed Start, not beside it: its tick
	// would race Start for the failures the rig hands out.
	if err := r.svc.Start(ctx); err == nil {
		t.Fatal("the first attempt was set up to fail")
	}
	if st := r.svc.Status(); !st.Wanted || st.Connected || !st.MeshOnly {
		t.Fatalf("while the VPN retries, RDP must stay reachable: %+v", st)
	}
	go r.svc.RunSupervisor(ctx)
	waitStatus(t, r.svc, "VPN after retries", func(st Status) bool { return st.Connected && !st.MeshOnly })
}

func (s *Service) meshEngine() any {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.meshEng
}

func waitMeshEngine(t *testing.T, svc *Service) {
	t.Helper()
	deadline := time.Now().Add(10 * time.Second)
	for time.Now().Before(deadline) {
		if svc.meshEngine() != (*engine.Engine)(nil) {
			return
		}
		time.Sleep(50 * time.Millisecond)
	}
	t.Fatal("the private network did not start beside the VPN")
}

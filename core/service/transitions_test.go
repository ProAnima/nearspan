package service

import (
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"os"
	"testing"

	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/failover"
	"github.com/ProAnima/nearspan/core/panel"
)

const ownRoute = "u-0000000001"

// relayRigWithOwnRoute: enrolled with the fixture relay and also one own
// route, with a panel that answers as tests need.
func relayRigWithOwnRoute(t *testing.T, panelHandler http.HandlerFunc) *liveRig {
	srv := httptest.NewTLSServer(panelHandler)
	t.Cleanup(srv.Close)
	r := newLiveRigWith(t, nil, func(o *Options) {
		o.Panel = func(string, panel.Endpoints) (*panel.Client, error) {
			return &panel.Client{Bases: []string{srv.URL}, HTTP: srv.Client()}, nil
		}
	})
	r.proxies[ownRoute] = newProxy(t)
	r.svc.enroll.mu.Lock()
	r.svc.enroll.device = &deviceState{PanelBase: srv.URL, ID: "dev_0000000000000001", Name: "pc", Token: "t"}
	r.svc.enroll.mu.Unlock()
	if err := writeFile(r.svc.path(deviceFile), []byte(`{"panel_base":"x","id":"dev_1","name":"pc","token":"t"}`)); err != nil {
		t.Fatal(err)
	}
	next := r.svc.Settings()
	next.ExtraRoutes = []contract.ExtraRoute{{ID: ownRoute, Label: "Own", Link: "trojan://secret@127.0.0.1:443?sni=example.com"}}
	if err := r.svc.UpdateSettings(context.Background(), next); err != nil {
		t.Fatal(err)
	}
	return r
}

// A relay that revoked this device gives it nothing more, but the device's
// own route keeps the VPN up, and the relay's network is left.
func TestRevokedRelayKeepsOwnRoutesWorking(t *testing.T) {
	t.Parallel()
	r := relayRigWithOwnRoute(t, func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusUnauthorized)
		_, _ = w.Write([]byte(`{"detail":"revoked"}`))
	})
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	r.waitFor("relay primary", failover.ModePrimary, "vless-main")

	if _, err := r.svc.RefreshConfig(ctx); !errors.Is(err, panel.ErrRevoked) {
		t.Fatalf("the panel revoked the device: %v", err)
	}
	waitStatus(t, r.svc, "on the own route", func(st Status) bool {
		return st.Connected && st.Failover.Active == ownRoute && len(st.Routes) == 1
	})
	st := r.svc.Status()
	if !st.Enrolled || st.Network != contract.NetworkNone || !r.svc.Enrollment().Revoked {
		t.Fatalf("still enrolled (the UI says revoked), no relay network: %+v", st)
	}
}

// Revoked with nothing of its own: the VPN goes off, not into a retry loop.
func TestRevokedRelayWithoutOwnRoutesTurnsOff(t *testing.T) {
	t.Parallel()
	r := relayRigWithOwnRoute(t, func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusUnauthorized)
		_, _ = w.Write([]byte(`{"detail":"Unknown or revoked device"}`))
	})
	ctx := context.Background()
	if err := r.svc.RemoveRoute(ctx, ownRoute); err != nil {
		t.Fatal(err)
	}
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	_, _ = r.svc.RefreshConfig(ctx)
	waitStatus(t, r.svc, "off", func(st Status) bool { return !st.Connected && !st.Wanted && !st.CanConnect })
	if err := r.svc.Start(ctx); !errors.Is(err, ErrNoRoutes) {
		t.Fatalf("nothing to connect through: %v", err)
	}
}

// Leaving the relay forgets its config, token and network; the own route
// takes over without the VPN going down.
func TestLeaveRelayKeepsOwnRoutes(t *testing.T) {
	t.Parallel()
	r := relayRigWithOwnRoute(t, func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusOK) })
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	r.waitFor("relay primary", failover.ModePrimary, "vless-main")
	pinned := r.svc.Settings()
	pinned.PinnedRoute = "vless-ingress"
	pinned.Network = &contract.Network{Kind: contract.NetworkRelay}
	if err := r.svc.UpdateSettings(ctx, pinned); err != nil {
		t.Fatal(err)
	}

	if err := r.svc.LeaveRelay(ctx); err != nil {
		t.Fatal(err)
	}
	waitStatus(t, r.svc, "own route only", func(st Status) bool {
		return st.Connected && st.Failover.Active == ownRoute && !st.Enrolled && st.Network == contract.NetworkNone
	})
	for _, f := range []string{serverFile, deviceFile} {
		if _, err := os.Stat(r.svc.path(f)); !os.IsNotExist(err) {
			t.Fatalf("%s must be gone: %v", f, err)
		}
	}
	local := r.svc.Settings()
	if local.PinnedRoute != "" || local.Network != nil {
		t.Fatalf("a pin on a relay route and the relay's network are dropped: %+v", local)
	}
	if e := r.svc.Enrollment(); e.DeviceID != "" || e.Revoked {
		t.Fatalf("no enrollment left: %+v", e)
	}
}

// Removing the last route while connected turns the VPN off without an
// error (the route was removed; there is simply nothing left).
func TestRemovingTheLastRouteTurnsTheVPNOff(t *testing.T) {
	t.Parallel()
	r := relayRigWithOwnRoute(t, func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusOK) })
	ctx := context.Background()
	if err := r.svc.LeaveRelay(ctx); err != nil {
		t.Fatal(err)
	}
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	if err := r.svc.RemoveRoute(ctx, ownRoute); err != nil {
		t.Fatalf("removing the route must not fail: %v", err)
	}
	if st := r.svc.Status(); st.Connected || st.Wanted || st.CanConnect {
		t.Fatalf("off, not retrying: %+v", st)
	}
}

// A new key for the same Headscale (it asked to sign in again) restarts the
// private network so the key is used; the settings alone did not change.
func TestNewKeyForTheSameNetworkRestartsIt(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	off := r.svc.Settings()
	off.AutoConnect = false
	if err := r.svc.UpdateSettings(ctx, off); err != nil {
		t.Fatal(err)
	}
	go r.svc.RunSupervisor(ctx)
	hs := contract.Network{Kind: contract.NetworkHeadscale, ControlURL: "https://hs.example.com"}
	if err := r.svc.SetNetwork(ctx, hs, "key-1"); err != nil {
		t.Fatal(err)
	}
	waitMeshEngine(t, r.svc)
	first := r.svc.meshEngine()
	if err := r.svc.SetNetwork(ctx, hs, "key-2"); err != nil {
		t.Fatal(err)
	}
	waitStatus(t, r.svc, "a restarted private network", func(Status) bool {
		e := r.svc.meshEngine()
		return e != nil && e != first
	})
}

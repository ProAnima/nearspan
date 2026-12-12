package service

import (
	"context"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/panel"
)

// blockerSpy records what the service asks of the kill switch.
type blockerSpy struct {
	mu    sync.Mutex
	calls []string
	fail  atomic.Bool
}

func (b *blockerSpy) apply(on bool, ifaces []string) error {
	iface := strings.Join(ifaces, ",")
	if b.fail.Load() {
		return errors.New("WFP unavailable")
	}
	b.mu.Lock()
	defer b.mu.Unlock()
	b.calls = append(b.calls, fmt.Sprintf("%v %s", on, iface))
	return nil
}

func (b *blockerSpy) last() string {
	b.mu.Lock()
	defer b.mu.Unlock()
	if len(b.calls) == 0 {
		return ""
	}
	return b.calls[len(b.calls)-1]
}

func (b *blockerSpy) waitLast(t *testing.T, want string) {
	t.Helper()
	deadline := time.Now().Add(10 * time.Second)
	for time.Now().Before(deadline) {
		if b.last() == want {
			return
		}
		time.Sleep(20 * time.Millisecond)
	}
	t.Fatalf("kill switch: want %q, last %q (all %v)", want, b.last(), b.calls)
}

func TestKillSwitchHoldsTheInternetWhileTheVPNIsDown(t *testing.T) {
	spy := &blockerSpy{}
	fail := &atomic.Int32{}
	fail.Store(2)
	r := newLiveRigWith(t, fail, func(o *Options) { o.KillSwitch = spy.apply })
	manual := r.svc.Settings()
	manual.AutoConnect = false
	if err := r.svc.UpdateSettings(context.Background(), manual); err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	spy.waitLast(t, "false ")

	// The first start fails: the internet is closed before it, not after.
	if err := r.svc.Start(ctx); err == nil {
		t.Fatal("the first attempt was set up to fail")
	}
	if spy.last() != "true " {
		t.Fatalf("a failed start must leave the blocker on: %v", spy.calls)
	}
	if st := r.svc.Status(); !st.Blocking {
		t.Fatalf("the UI must say the internet is held: %+v", st)
	}

	// Once the VPN is up, its adapter's traffic goes through.
	spy.waitLast(t, "true "+configgen.TunName(0))
	if st := r.svc.Status(); !st.Connected || st.Blocking {
		t.Fatalf("connected, nothing held: %+v", st)
	}

	// A reconnect (settings change) never opens the internet in between.
	spy.mu.Lock()
	spy.calls = nil
	spy.mu.Unlock()
	next := r.svc.Settings()
	next.PinnedRoute = "vless-ingress"
	if err := r.svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}
	waitStatus(t, r.svc, "VPN back", func(st Status) bool { return st.Connected })
	_, slot := r.svc.running()
	if l := spy.last(); l != "true "+configgen.TunName(slot) {
		t.Fatalf("after the reconnect the new adapter must be let through: %v", spy.calls)
	}
	spy.mu.Lock()
	for _, c := range spy.calls {
		if c == "false " {
			t.Fatalf("the blocker came off during a reconnect: %v", spy.calls)
		}
	}
	spy.mu.Unlock()

	// Disconnect is the user's choice: the internet opens.
	if err := r.svc.Stop(); err != nil {
		t.Fatal(err)
	}
	if spy.last() != "false " {
		t.Fatalf("Disconnect must lift the blocker: %v", spy.calls)
	}
}

func TestKillSwitchSettingOffNeverBlocks(t *testing.T) {
	spy := &blockerSpy{}
	r := newLiveRigWith(t, nil, func(o *Options) { o.KillSwitch = spy.apply })
	off := r.svc.Settings()
	off.KillSwitch = false
	if err := r.svc.UpdateSettings(context.Background(), off); err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	waitStatus(t, r.svc, "VPN up", func(st Status) bool { return st.Connected })
	spy.mu.Lock()
	defer spy.mu.Unlock()
	for _, c := range spy.calls {
		if c != "false " {
			t.Fatalf("kill switch off: nothing may be blocked: %v", spy.calls)
		}
	}
}

func TestKillSwitchErrorIsReportedAndRetried(t *testing.T) {
	spy := &blockerSpy{}
	spy.fail.Store(true)
	r := newLiveRigWith(t, nil, func(o *Options) { o.KillSwitch = spy.apply })
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	waitStatus(t, r.svc, "error shown", func(st Status) bool { return st.Connected && st.KillSwitchError != "" })
	spy.fail.Store(false)
	spy.waitLast(t, "true "+configgen.TunName(0))
	waitStatus(t, r.svc, "error cleared", func(st Status) bool { return st.KillSwitchError == "" })
}

// A core that stops with the VPN on (a crash, the installer stopping the
// service for an update) comes back connected, with the internet closed
// again at once, also with auto-connect off; one stopped with the VPN off
// stays off.
func TestTheVPNComesBackAfterTheCoreRestarts(t *testing.T) {
	spy := &blockerSpy{}
	r := newLiveRigWith(t, nil, func(o *Options) { o.KillSwitch = spy.apply })
	manual := r.svc.Settings()
	manual.AutoConnect = false
	if err := r.svc.UpdateSettings(context.Background(), manual); err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	waitStatus(t, r.svc, "VPN up", func(st Status) bool { return st.Connected })
	_ = r.svc.Shutdown() // the process ends; Windows drops the WFP filters with it

	restart := func() *Service {
		t.Helper()
		next, err := New(r.svc.opts)
		if err != nil {
			t.Fatal(err)
		}
		t.Cleanup(func() { _ = next.Shutdown() })
		go next.RunSupervisor(ctx)
		return next
	}
	again := restart()
	waitStatus(t, again, "reconnected after the restart", func(st Status) bool { return st.Connected && st.Wanted })
	_, slot := again.running()
	spy.waitLast(t, "true "+configgen.TunName(slot))

	// Turned off by the user: the next start leaves it off.
	if err := again.Stop(); err != nil {
		t.Fatal(err)
	}
	_ = again.Shutdown()
	third := restart()
	time.Sleep(500 * time.Millisecond)
	if st := third.Status(); st.Wanted || st.Connected {
		t.Fatalf("off before the restart, off after it: %+v", st)
	}
}

// A relay that revokes this device takes its routes away, but not the
// user's choice: with the kill switch on and nothing else to go through, the
// internet stays held (a 401 may also be the panel's fault) until the user
// turns the VPN off.
func TestRevokedRelayKeepsTheInternetHeld(t *testing.T) {
	spy := &blockerSpy{}
	srv := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusUnauthorized)
	}))
	t.Cleanup(srv.Close)
	r := newLiveRigWith(t, nil, func(o *Options) {
		o.KillSwitch = spy.apply
		o.Panel = func(string, panel.Endpoints) (*panel.Client, error) {
			return &panel.Client{Bases: []string{srv.URL}, HTTP: srv.Client()}, nil
		}
	})
	r.svc.enroll.mu.Lock()
	r.svc.enroll.device = &deviceState{PanelBase: srv.URL, ID: "dev_0000000000000001", Name: "pc", Token: "t"}
	r.svc.enroll.mu.Unlock()
	ctx := context.Background()
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	waitStatus(t, r.svc, "VPN up", func(st Status) bool { return st.Connected })

	if _, err := r.svc.RefreshConfig(ctx); !errors.Is(err, panel.ErrRevoked) {
		t.Fatalf("the panel revoked the device: %v", err)
	}
	waitStatus(t, r.svc, "held", func(st Status) bool {
		return !st.Connected && st.Wanted && st.Blocking && !st.CanConnect
	})
	if spy.last() != "true " {
		t.Fatalf("the tunnel is gone and everything else is blocked: %v", spy.calls)
	}

	// Disconnect is the user's choice: the internet opens.
	if err := r.svc.Stop(); err != nil {
		t.Fatal(err)
	}
	if st := r.svc.Status(); st.Wanted || st.Blocking || spy.last() != "false " {
		t.Fatalf("after Disconnect nothing is held: %+v %v", st, spy.calls)
	}
}

func TestTunBusyOnlyOnWindows(t *testing.T) {
	err := errors.New("engine: start: start inbound: start inbound/tun[tun-in]: configure tun interface: The system cannot find the file specified.")
	win := &Service{opts: Options{Platform: configgen.Windows}}
	if !win.tunBusy(err) {
		t.Fatal("a half-removed adapter must be retried")
	}
	if win.tunBusy(errors.New("engine: start: parse config")) {
		t.Fatal("other errors are not retried")
	}
	android := &Service{opts: Options{Platform: configgen.Android}}
	if android.tunBusy(err) {
		t.Fatal("Android has no wintun adapter")
	}
}

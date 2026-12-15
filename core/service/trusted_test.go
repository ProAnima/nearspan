package service

import (
	"context"
	"encoding/json"
	"errors"
	"os"
	"sync"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/wifi"
)

// trustedRig is a live rig with the kill switch on and recorded, the
// trusted network "Home", auto-connect off and the supervisor running.
func trustedRig(t *testing.T, adjust func(*Options)) (*liveRig, *blockerSpy) {
	t.Helper()
	spy := &blockerSpy{}
	r := newLiveRigWith(t, nil, func(o *Options) {
		o.KillSwitch = spy.apply
		if adjust != nil {
			adjust(o)
		}
	})
	next := r.svc.Settings()
	next.KillSwitch, next.AutoConnect = true, false
	next.TrustedWiFi = []string{"Home"}
	if err := r.svc.UpdateSettings(context.Background(), next); err != nil {
		t.Fatal(err)
	}
	ctx, cancel := context.WithCancel(context.Background())
	t.Cleanup(cancel)
	go r.svc.RunSupervisor(ctx)
	return r, spy
}

// on reports a secured network (Android's SetWiFi).
func on(t *testing.T, r *liveRig, ssid string) {
	t.Helper()
	sec := wifi.SecuritySecured
	if ssid == "" {
		sec = wifi.SecurityUnknown
	}
	if err := r.svc.SetWiFi(WiFiReport{SSID: ssid, Security: sec}); err != nil {
		t.Fatal(err)
	}
}

func waitTrusted(t *testing.T, r *liveRig, desc string, ok func(Status) bool) Status {
	t.Helper()
	deadline := time.Now().Add(10 * time.Second)
	for time.Now().Before(deadline) {
		if st := r.svc.Status(); ok(st) {
			return st
		}
		time.Sleep(20 * time.Millisecond)
	}
	st := r.svc.Status()
	t.Fatalf("%s: %+v", desc, st)
	return st
}

// holds checks that ok stays true for a while: nothing acts behind it.
func holds(t *testing.T, r *liveRig, desc string, ok func(Status) bool) {
	t.Helper()
	deadline := time.Now().Add(400 * time.Millisecond)
	for time.Now().Before(deadline) {
		if st := r.svc.Status(); !ok(st) {
			t.Fatalf("%s: %+v", desc, st)
		}
		time.Sleep(20 * time.Millisecond)
	}
}

func paused(name string) func(Status) bool {
	return func(st Status) bool { return st.Wanted && !st.Connected && st.TrustedNetwork == name }
}

func connected(st Status) bool { return st.Wanted && st.Connected && st.TrustedNetwork == "" }

// On a trusted network the VPN pauses: it stays wanted (and remembered on
// disk), the engine stops and the block is lifted; on another network both
// come back.
func TestTrustedWiFiPausesTheVPNAndKeepsTheIntent(t *testing.T) {
	r, spy := trustedRig(t, nil)
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	on(t, r, "Cafe")
	holds(t, r, "an untrusted network as the first report", connected)

	on(t, r, "Home")
	st := waitTrusted(t, r, "the trusted network pauses it", paused("Home"))
	if st.WiFi != "Home" || st.Blocking {
		t.Fatalf("the home screen must say why, with no block: %+v", st)
	}
	spy.waitLast(t, "false ")
	if _, err := os.Stat(r.svc.path(wantFile)); err != nil {
		t.Fatalf("a pause is not the user's Off: the intent stays on disk: %v", err)
	}

	on(t, r, "Cafe")
	waitTrusted(t, r, "off the trusted network", connected)
	spy.waitLast(t, "true "+configgen.TunName(r.svc.tunSlot))
}

// The first report after a start never turns the VPN on; a real change of
// network does, also after a Disconnect on the previous one. A Disconnect
// holds on the same network.
func TestTrustedWiFiActsOnlyOnARealChange(t *testing.T) {
	r, _ := trustedRig(t, nil)
	on(t, r, "Cafe")
	holds(t, r, "the first report after a start (a reboot, the app opened)", func(st Status) bool { return !st.Wanted })

	on(t, r, "Office")
	waitTrusted(t, r, "a real change to an untrusted network", connected)

	if err := r.svc.Stop(); err != nil {
		t.Fatal(err)
	}
	on(t, r, "Office")
	holds(t, r, "the user's Disconnect on the same network", func(st Status) bool { return !st.Wanted && !st.Connected })

	on(t, r, "Home")
	holds(t, r, "a trusted network with the VPN off", func(st Status) bool { return !st.Wanted && st.TrustedNetwork == "" })
	on(t, r, "Cafe")
	waitTrusted(t, r, "the next real change", connected)
}

// The first report may pause: auto-connect at home is the user's own rule
// for that network.
func TestTrustedWiFiFirstReportMayPause(t *testing.T) {
	r, _ := trustedRig(t, nil)
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	on(t, r, "Home")
	waitTrusted(t, r, "paused at once", paused("Home"))
}

// A network named like a trusted one but joined without a password is not
// trusted: anyone can open a network named "Home".
func TestTrustedWiFiNeedsAPassword(t *testing.T) {
	r, spy := trustedRig(t, nil)
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	if err := r.svc.SetWiFi(WiFiReport{SSID: "Home", Security: wifi.SecurityOpen}); err != nil {
		t.Fatal(err)
	}
	holds(t, r, "an open network named Home", connected)
	if st := r.svc.Status(); !st.WiFiOpen || st.WiFi != "Home" {
		t.Fatalf("the card must say the network is open: %+v", st)
	}
	spy.waitLast(t, "true "+configgen.TunName(r.svc.tunSlot))

	// The real one, with its password: a change of network.
	on(t, r, "Home")
	waitTrusted(t, r, "the real Home", paused("Home"))
}

// Wi-Fi gone for a moment changes nothing but the block, which is back at
// once; gone for longer, the device left the network.
func TestTrustedWiFiDropOfAFewSecondsChangesNothing(t *testing.T) {
	prev := wifiBlip
	wifiBlip = 500 * time.Millisecond
	t.Cleanup(func() { wifiBlip = prev })
	r, spy := trustedRig(t, nil)
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	on(t, r, "Home")
	waitTrusted(t, r, "paused", paused("Home"))
	spy.waitLast(t, "false ")

	on(t, r, "")
	spy.waitLast(t, "true ")
	if st := r.svc.Status(); !paused("Home")(st) {
		t.Fatalf("a drop is not leaving yet: %+v", st)
	}
	on(t, r, "Home")
	spy.waitLast(t, "false ")
	holds(t, r, "back on the same network: no start, no stop", paused("Home"))

	on(t, r, "")
	spy.waitLast(t, "true ")
	waitTrusted(t, r, "gone for longer than the drop", connected)
}

// The user's Connect on a trusted network holds until the next real change.
func TestTrustedWiFiUserConnectWins(t *testing.T) {
	r, _ := trustedRig(t, nil)
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	on(t, r, "Home")
	waitTrusted(t, r, "paused", paused("Home"))
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	waitTrusted(t, r, "the user's Connect", connected)
	on(t, r, "Home")
	holds(t, r, "the same network again", connected)
	on(t, r, "Cafe")
	on(t, r, "Home")
	waitTrusted(t, r, "a real change back home", paused("Home"))

	// Disconnect during a pause is Off, not a pause.
	if err := r.svc.Stop(); err != nil {
		t.Fatal(err)
	}
	if st := r.svc.Status(); st.Wanted || st.TrustedNetwork != "" {
		t.Fatalf("Off on a trusted network: %+v", st)
	}
	if _, err := os.Stat(r.svc.path(wantFile)); !errors.Is(err, os.ErrNotExist) {
		t.Fatalf("Off forgets the intent: %v", err)
	}
}

// A change of the list counts only for the network the device is on, and
// never turns on a VPN the user turned off.
func TestTrustedListChangesActOnTheCurrentNetwork(t *testing.T) {
	r, spy := trustedRig(t, nil)
	ctx := context.Background()
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	on(t, r, "Office")
	set := func(list ...string) {
		t.Helper()
		next := r.svc.Settings()
		next.TrustedWiFi = list
		if err := r.svc.UpdateSettings(ctx, next); err != nil {
			t.Fatal(err)
		}
	}
	set("Home", "Office")
	waitTrusted(t, r, "trusted now", paused("Office"))
	spy.waitLast(t, "false ")

	set()
	waitTrusted(t, r, "no longer trusted", connected)

	set("Office")
	waitTrusted(t, r, "trusted again", paused("Office"))
	_ = r.svc.Stop()
	set("Home")
	holds(t, r, "taken off the list with the VPN off", func(st Status) bool { return !st.Wanted })
}

// Android's always-on VPN that blocks connections without it: a pause
// would leave the phone with no internet, so none is made.
func TestTrustedWiFiNoPauseUnderLockdown(t *testing.T) {
	r, _ := trustedRig(t, nil)
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	if err := r.svc.SetWiFi(WiFiReport{SSID: "Home", Security: wifi.SecuritySecured, Lockdown: true}); err != nil {
		t.Fatal(err)
	}
	holds(t, r, "lockdown", connected)
	if !r.svc.Status().WiFiLockdown {
		t.Fatal("the card must say why")
	}
	on(t, r, "Home")
	waitTrusted(t, r, "lockdown turned off", paused("Home"))
}

// Windows reads the network every few seconds, only while there are
// trusted networks; a failed read counts as no network; a wake or another
// interface puts the block back until the network is read again; a report
// from outside is refused.
func TestTrustedWiFiIsPolledWhereThePlatformKnowsIt(t *testing.T) {
	prevPoll, prevBlip := wifiPoll, wifiBlip
	wifiPoll, wifiBlip = 30*time.Millisecond, 300*time.Millisecond
	t.Cleanup(func() { wifiPoll, wifiBlip = prevPoll, prevBlip })
	var mu sync.Mutex
	net, readErr, reads := wifi.Network{SSID: "Home", Security: wifi.SecuritySecured}, error(nil), 0
	// The first read waits for Start: read before it, the network would be
	// known with the VPN off, and Start (a press of Connect) wins over a
	// trusted network until the next real change, so nothing would pause.
	first := make(chan struct{})
	gate := first
	r, spy := trustedRig(t, func(o *Options) {
		o.WiFi = func() (wifi.Network, error) {
			mu.Lock()
			g := gate
			mu.Unlock()
			if g != nil {
				<-g
			}
			mu.Lock()
			defer mu.Unlock()
			reads++
			return net, readErr
		}
	})
	if err := r.svc.SetWiFi(WiFiReport{SSID: "Cafe"}); !errors.Is(err, ErrWiFiOwnSource) {
		t.Fatalf("two sources must not mix: %v", err)
	}
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	mu.Lock()
	gate = nil
	mu.Unlock()
	close(first)
	waitTrusted(t, r, "polled: trusted", paused("Home"))
	spy.waitLast(t, "false ")

	// A wake from sleep: the block is back before the network is read.
	hold := make(chan struct{})
	mu.Lock()
	gate = hold
	mu.Unlock()
	r.svc.networkMayHaveChanged()
	spy.waitLast(t, "true ")
	mu.Lock()
	gate = nil
	mu.Unlock()
	close(hold)
	spy.waitLast(t, "false ")
	if st := r.svc.Status(); !paused("Home")(st) {
		t.Fatalf("read again, still home: %+v", st)
	}

	mu.Lock()
	net, readErr = wifi.Network{}, errors.New("access denied")
	mu.Unlock()
	st := waitTrusted(t, r, "a failed read is no trusted network", connected)
	if st.WiFiError == "" {
		t.Fatalf("the card must say the name cannot be read: %+v", st)
	}

	next := r.svc.Settings()
	next.TrustedWiFi = nil
	if err := r.svc.UpdateSettings(context.Background(), next); err != nil {
		t.Fatal(err)
	}
	time.Sleep(100 * time.Millisecond)
	mu.Lock()
	before := reads
	mu.Unlock()
	time.Sleep(200 * time.Millisecond)
	mu.Lock()
	after := reads
	mu.Unlock()
	if after != before {
		t.Fatalf("polled %d more times without trusted networks", after-before)
	}
}

// The quick mode holds for the session: a running VPN restarts on it, and
// turning the VPN off brings the rules back.
func TestQuickModeIsForTheSession(t *testing.T) {
	var mu sync.Mutex
	var modes []configgen.Mode
	var rig *liveRig
	rig = newLiveRigWith(t, nil, func(o *Options) {
		build := o.Build
		o.Build = func(in configgen.Input) ([]byte, error) {
			mu.Lock()
			modes = append(modes, in.Mode)
			mu.Unlock()
			return build(in)
		}
	})
	ctx := context.Background()
	if err := rig.svc.SetMode(ctx, configgen.Mode("everything")); !errors.Is(err, ErrUnknownMode) {
		t.Fatalf("an unknown mode: %v", err)
	}
	if err := rig.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	if st := rig.svc.Status(); st.Mode != "rules" {
		t.Fatalf("the default: %q", st.Mode)
	}
	if err := rig.svc.SetMode(ctx, configgen.ModeDirect); err != nil {
		t.Fatal(err)
	}
	st := waitTrusted(t, rig, "restarted direct", func(st Status) bool { return st.Connected && st.Mode == "direct" })
	data, _ := json.Marshal(st)
	if len(data) == 0 {
		t.Fatal("status")
	}
	mu.Lock()
	last := modes[len(modes)-1]
	mu.Unlock()
	if last != configgen.ModeDirect {
		t.Fatalf("the engine was built for %q", last)
	}
	if err := rig.svc.Stop(); err != nil {
		t.Fatal(err)
	}
	if st := rig.svc.Status(); st.Mode != "rules" {
		t.Fatalf("after the VPN went off: %q", st.Mode)
	}
}

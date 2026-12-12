package service

import (
	"context"
	"encoding/json"
	"errors"
	"sync"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
)

// trustedRig is a live rig with the kill switch on and recorded, and the
// trusted network "Home".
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
	return r, spy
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

// On a trusted network the VPN goes off and with it the kill switch's
// block (the user chose this); on any other network both come back.
func TestTrustedWiFiTurnsTheVPNAndTheKillSwitchOffAndOn(t *testing.T) {
	r, spy := trustedRig(t, nil)
	ctx := context.Background()
	r.svc.SetWiFi("Cafe")
	waitTrusted(t, r, "an untrusted network turns the VPN on", func(st Status) bool { return st.Connected && st.Wanted })
	spy.waitLast(t, "true "+configgen.TunName(r.svc.tunSlot))

	r.svc.SetWiFi("Home")
	st := waitTrusted(t, r, "the trusted network turns it off", func(st Status) bool { return !st.Connected && !st.Wanted })
	if st.TrustedNetwork != "Home" || st.WiFi != "Home" {
		t.Fatalf("the home screen must say why: %+v", st)
	}
	spy.waitLast(t, "false ")
	if st.Blocking {
		t.Fatal("no block on a trusted network")
	}

	// The user's own press holds until the network changes.
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	r.svc.SetWiFi("Home")
	if st := r.svc.Status(); !st.Wanted || st.TrustedNetwork != "" {
		t.Fatalf("the same network again must not undo the press: %+v", st)
	}
	_ = r.svc.Stop()

	// Mobile data (no Wi-Fi) is another network: on again, block back.
	r.svc.SetWiFi("")
	waitTrusted(t, r, "off the trusted network", func(st Status) bool { return st.Connected && st.TrustedNetwork == "" })
	spy.waitLast(t, "true "+configgen.TunName(r.svc.tunSlot))
}

// Making the network the device is on trusted turns the VPN off at once;
// taking it off the list turns it on again, also when no list is left.
func TestTrustedListChangesActOnTheCurrentNetwork(t *testing.T) {
	r, spy := trustedRig(t, nil)
	ctx := context.Background()
	r.svc.SetWiFi("Office")
	waitTrusted(t, r, "an untrusted network", func(st Status) bool { return st.Connected })

	next := r.svc.Settings()
	next.TrustedWiFi = []string{"Home", "Office"}
	if err := r.svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}
	waitTrusted(t, r, "trusted now", func(st Status) bool { return !st.Wanted && st.TrustedNetwork == "Office" })
	spy.waitLast(t, "false ")

	next = r.svc.Settings()
	next.TrustedWiFi = nil
	if err := r.svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}
	waitTrusted(t, r, "no longer trusted", func(st Status) bool { return st.Connected && st.TrustedNetwork == "" })
}

// Windows asks the system for the network every few seconds, only while
// there are trusted networks; a failed read changes nothing.
func TestTrustedWiFiIsPolledWhereThePlatformKnowsIt(t *testing.T) {
	prev := wifiPoll
	wifiPoll = 30 * time.Millisecond
	t.Cleanup(func() { wifiPoll = prev })
	var mu sync.Mutex
	ssid, readErr, reads := "Home", error(nil), 0
	r, _ := trustedRig(t, func(o *Options) {
		o.WiFi = func() (string, error) {
			mu.Lock()
			defer mu.Unlock()
			reads++
			return ssid, readErr
		}
	})
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	go r.svc.RunSupervisor(ctx)
	waitTrusted(t, r, "polled: trusted", func(st Status) bool { return !st.Wanted && st.TrustedNetwork == "Home" })

	mu.Lock()
	ssid, readErr = "", errors.New("access denied")
	mu.Unlock()
	st := waitTrusted(t, r, "a failed read", func(st Status) bool { return st.WiFiError != "" })
	if st.Wanted {
		t.Fatal("a failed read must not turn the VPN on")
	}
	mu.Lock()
	readErr = nil
	mu.Unlock()
	waitTrusted(t, r, "polled: left home", func(st Status) bool { return st.Connected })

	next := r.svc.Settings()
	next.TrustedWiFi = nil
	if err := r.svc.UpdateSettings(ctx, next); err != nil {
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

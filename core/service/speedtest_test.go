package service

import (
	"context"
	"encoding/json"
	"errors"
	"net"
	"strconv"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
)

// probeBuild is liveBuild without the inbound: each route an HTTP proxy of
// the rig, nothing that takes traffic (what configgen.BuildProbe makes).
func probeBuild(r *liveRig) BuildFunc {
	return func(in configgen.Input) ([]byte, error) {
		ids := in.Local.LadderIDs(in.Server)
		outbounds := []any{map[string]any{"type": "selector", "tag": "proxy", "outbounds": append(append([]string(nil), ids...), "direct"), "default": ids[0]}}
		for _, id := range ids {
			outbounds = append(outbounds, map[string]any{"type": "http", "tag": id, "server": "127.0.0.1", "server_port": r.proxies[id].port()})
		}
		outbounds = append(outbounds, map[string]any{"type": "direct", "tag": "direct"})
		return json.Marshal(map[string]any{"log": map[string]any{"disabled": true}, "outbounds": outbounds, "route": map[string]any{"final": "direct"}})
	}
}

func speedsByID(t *testing.T, results []RouteSpeed, err error) map[string]RouteSpeed {
	t.Helper()
	if err != nil {
		t.Fatal(err)
	}
	out := map[string]RouteSpeed{}
	for _, r := range results {
		out[r.ID] = r
	}
	return out
}

// With the VPN off every route is timed by a real request through it, on
// an engine of its own; nothing is started, pinned or changed.
func TestSpeedTestWithTheVPNOff(t *testing.T) {
	var rig *liveRig
	rig = newLiveRigWith(t, nil, func(o *Options) {
		o.BuildProbe = func(in configgen.Input) ([]byte, error) { return probeBuild(rig)(in) }
	})
	rig.set(false, "hy2-main")
	before := rig.svc.Settings()
	results, err := rig.svc.SpeedTest(context.Background())
	got := speedsByID(t, results, err)
	if len(results) != len(ladder) || results[0].ID != ladder[0] {
		t.Fatalf("results must follow the ladder: %+v", results)
	}
	for _, id := range []string{"vless-main", "vless-ingress", "trojan-main"} {
		if r := got[id]; r.LatencyMs <= 0 || r.Error != "" || r.Method != SpeedRequest {
			t.Fatalf("%s: %+v", id, r)
		}
	}
	if r := got["hy2-main"]; r.Error == "" || r.LatencyMs != 0 {
		t.Fatalf("a route that does not answer: %+v", r)
	}
	st := rig.svc.Status()
	if st.Connected || st.Wanted || rig.svc.Settings().PinnedRoute != before.PinnedRoute {
		t.Fatalf("a speed test changed the state: %+v", st)
	}
}

// With the VPN on the routes are timed through the running engine, the way
// the failover controller checks them.
func TestSpeedTestWithTheVPNOn(t *testing.T) {
	rig := newLiveRigWith(t, nil, func(o *Options) {
		o.BuildProbe = func(configgen.Input) ([]byte, error) { return nil, errors.New("must not be used") }
	})
	if err := rig.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	rig.set(false, "trojan-main")
	results, err := rig.svc.SpeedTest(context.Background())
	got := speedsByID(t, results, err)
	if r := got["vless-main"]; r.Method != SpeedVPN || r.LatencyMs <= 0 {
		t.Fatalf("%+v", r)
	}
	if r := got["trojan-main"]; r.Error == "" {
		t.Fatalf("a cut route: %+v", r)
	}
}

// Where the routes-only engine cannot run, a route is timed by a TCP
// connection to its server; one over UDP says it is measured with the VPN on.
func TestSpeedTestFallsBackToTCP(t *testing.T) {
	prevTimeout := speedTimeout
	speedTimeout = 500 * time.Millisecond
	t.Cleanup(func() { speedTimeout = prevTimeout })
	rig := newLiveRigWith(t, nil, func(o *Options) {
		o.BuildProbe = func(configgen.Input) ([]byte, error) { return nil, errors.New("no engine here") }
	})
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer ln.Close()
	go func() {
		for {
			c, err := ln.Accept()
			if err != nil {
				return
			}
			_ = c.Close()
		}
	}()
	port := strconv.Itoa(ln.Addr().(*net.TCPAddr).Port)
	if _, err := rig.svc.AddRoutes(context.Background(), "trojan://secret@127.0.0.1:"+port+"?security=tls&sni=example.com#Local"); err != nil {
		t.Fatal(err)
	}
	results, err := rig.svc.SpeedTest(context.Background())
	got := speedsByID(t, results, err)
	local := results[len(results)-1]
	if local.Method != SpeedTCP || local.LatencyMs <= 0 || local.Error != "" {
		t.Fatalf("an own route on this computer: %+v", local)
	}
	if r := got["hy2-main"]; r.Error != ErrSpeedNeedsVPN.Error() {
		t.Fatalf("a route over UDP: %+v", r)
	}
}

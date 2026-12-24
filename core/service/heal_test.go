package service

import (
	"context"
	"encoding/json"
	"net"
	"os"
	"path/filepath"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/failover"
)

// healRig is a running VPN with a clock of the test's own.
type healRig struct {
	*liveRig
	spy      *blockerSpy
	h        healer
	ahead    atomic.Int64 // of the real clock
	answers  atomic.Bool  // a server answers past the VPN
	asked    atomic.Int32
	restarts atomic.Int32 // of the core
}

func newHealRig(t *testing.T, killSwitch bool) *healRig {
	t.Helper()
	r := &healRig{spy: &blockerSpy{}}
	r.answers.Store(true)
	r.liveRig = newLiveRigWith(t, nil, func(o *Options) {
		o.KillSwitch = r.spy.apply
		o.Now = func() time.Time { return time.Now().Add(time.Duration(r.ahead.Load())) }
		o.Restart = func() { r.restarts.Add(1) }
	})
	r.svc.askServer = func() bool { r.asked.Add(1); return r.answers.Load() }
	set := r.svc.Settings()
	set.KillSwitch = killSwitch
	if err := r.svc.UpdateSettings(context.Background(), set); err != nil {
		t.Fatal(err)
	}
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	r.waitRoute()
	return r
}

func (r *healRig) waitRoute() {
	r.t.Helper()
	waitStatus(r.t, r.svc, "a route", func(st Status) bool {
		return st.Connected && st.Failover.Mode != failover.ModeStarting && st.Failover.Mode != failover.ModeReconnecting
	})
}

// pass lets d go by, the names resolving (dnsError "") or not.
func (r *healRig) pass(d time.Duration, dnsError string) {
	for ; d > 0; d -= healTick {
		r.ahead.Add(int64(healTick))
		r.look(dnsError)
	}
}

func (r *healRig) look(dnsError string) {
	r.svc.mu.Lock()
	r.svc.netIface = "Ethernet"
	r.svc.dnsError, r.svc.dnsWorked, r.svc.dnsChecked = dnsError, dnsError == "", r.svc.opts.Now()
	r.svc.mu.Unlock()
	r.svc.heal(context.Background(), &r.h)
}

const broken = "lookup: i/o timeout"

func TestHealerStartsTheVPNAnew(t *testing.T) {
	t.Parallel()
	r := newHealRig(t, true)
	before, _ := r.svc.running()
	r.pass(time.Minute, "")
	r.pass(healAfter-healTick, broken)
	if eng, _ := r.svc.running(); eng != before || r.asked.Load() != 0 {
		t.Fatal("too early: a short outage passes by itself")
	}
	r.spy.mu.Lock()
	r.spy.calls = nil
	r.spy.mu.Unlock()
	r.pass(2*healTick, broken)
	eng, _ := r.svc.running()
	if eng == before || !r.svc.Status().Connected {
		t.Fatal("the VPN was not started anew")
	}
	for _, c := range r.spy.calls {
		if c == "false " {
			t.Fatalf("the internet opened meanwhile: %v", r.spy.calls)
		}
	}
	// What was wrong is kept, for whoever looks for the reason.
	data, err := os.ReadFile(filepath.Join(r.svc.opts.StateDir, stallLog))
	if err != nil || !strings.Contains(string(data), broken) || !strings.Contains(string(data), "goroutine ") {
		t.Fatalf("%s: %v\n%.600s", stallLog, err, data)
	}
	if logs := r.svc.Logs(50); !strings.Contains(logs, "== "+stallLog+" ==") || !strings.Contains(logs, broken) {
		t.Fatalf("not in the log the app shows:\n%.600s", logs)
	}
	// It helped: nothing else happens, and the next outage starts over.
	r.waitRoute()
	r.pass(10*time.Minute, "")
	if now, _ := r.svc.running(); now != eng || r.svc.Status().NotRecovering || r.h.step != 0 {
		t.Fatalf("after the recovery: %+v", r.h)
	}
	r.pass(healAfter+healTick, broken)
	if now, _ := r.svc.running(); now == eng {
		t.Fatal("the next outage got nothing")
	}
}

func TestHealerNeedsAServerThatAnswers(t *testing.T) {
	t.Parallel()
	r := newHealRig(t, false)
	r.answers.Store(false)
	before, _ := r.svc.running()
	r.pass(20*time.Minute, broken)
	if eng, _ := r.svc.running(); eng != before || r.restarts.Load() != 0 {
		t.Fatal("restarted for the network's fault")
	}
	if n := r.asked.Load(); n < 5 || n > 20 {
		t.Fatalf("asked %d times in 20 minutes", n)
	}
	r.answers.Store(true)
	r.pass(healAsk+healTick, broken)
	if eng, _ := r.svc.running(); eng == before {
		t.Fatal("the server answers again, and nothing happened")
	}
}

func TestHealerRestartsTheCoreOnceInHours(t *testing.T) {
	t.Parallel()
	r := newHealRig(t, false)
	r.pass(healAfter+healTick, broken)
	r.pass(healAgain-2*healTick, broken)
	if r.restarts.Load() != 0 {
		t.Fatal("the new start of the VPN was given no time")
	}
	r.pass(time.Minute, broken)
	if r.restarts.Load() != 1 {
		t.Fatalf("restarts: %d", r.restarts.Load())
	}
	// The next core finds the same: it does not restart again and again.
	r.h = healer{}
	r.pass(20*time.Minute, broken)
	if r.restarts.Load() != 1 || !r.svc.Status().NotRecovering {
		t.Fatalf("restarts: %d, status %+v", r.restarts.Load(), r.svc.Status())
	}
	r.waitRoute()
	r.pass(healTick, "")
	if r.svc.Status().NotRecovering {
		t.Fatal("it recovered")
	}
	r.ahead.Add(int64(healRestartGap))
	r.look("")
	r.pass(20*time.Minute, broken)
	if r.restarts.Load() != 2 {
		t.Fatalf("hours later: %d restarts", r.restarts.Load())
	}
}

// A restart of the core would open the internet the user wants closed.
func TestHealerKeepsTheCoreWithTheKillSwitch(t *testing.T) {
	t.Parallel()
	r := newHealRig(t, true)
	r.pass(20*time.Minute, broken)
	if r.restarts.Load() != 0 || !r.svc.Status().NotRecovering {
		t.Fatalf("restarts: %d, status %+v", r.restarts.Load(), r.svc.Status())
	}
	if err := r.svc.Stop(); err != nil {
		t.Fatal(err)
	}
	if r.svc.Status().NotRecovering {
		t.Fatal("the VPN is off")
	}
}

// The process of a stuck engine does not end: the next core could not start.
func TestHealerKeepsACoreWithAStuckEngine(t *testing.T) {
	t.Parallel()
	r := newHealRig(t, false)
	r.svc.stuck.add(configgen.MeshAdapter)
	r.pass(20*time.Minute, broken)
	if r.restarts.Load() != 0 || !r.svc.Status().NotRecovering {
		t.Fatalf("restarts: %d, status %+v", r.restarts.Load(), r.svc.Status())
	}
}

func TestHealerActsWhenEveryRouteIsDown(t *testing.T) {
	t.Parallel()
	r := newHealRig(t, false)
	for _, p := range r.proxies {
		p.up.Store(false)
	}
	r.svc.NetworkChanged()
	waitStatus(t, r.svc, "the routes to be down", func(st Status) bool { return st.Failover.Mode == failover.ModeReconnecting })
	before, _ := r.svc.running()
	r.pass(healAfter+healTick, "")
	if eng, _ := r.svc.running(); eng == before {
		t.Fatal("the VPN was not started anew")
	}
}

func TestHealerSeesChecksThatHang(t *testing.T) {
	t.Parallel()
	r := newHealRig(t, false)
	r.answers.Store(false) // not even asked: the core itself hangs
	before, _ := r.svc.running()
	r.look("")
	for range int((checksHang + healAfter + time.Minute) / healTick) {
		r.ahead.Add(int64(healTick))
		r.svc.heal(context.Background(), &r.h)
	}
	if eng, _ := r.svc.running(); eng == before || r.asked.Load() != 0 {
		t.Fatal("a check that never comes back is not noticed")
	}
}

func TestHealerStartsOverAfterSleep(t *testing.T) {
	t.Parallel()
	r := newHealRig(t, false)
	before, _ := r.svc.running()
	r.pass(healAfter-healTick, broken)
	r.ahead.Add(int64(8 * time.Hour))
	r.look(broken)
	r.pass(healAfter-healTick, broken)
	if eng, _ := r.svc.running(); eng != before {
		t.Fatal("the night counted as an outage")
	}
}

func TestHealerLeavesAVPNThatIsOffAlone(t *testing.T) {
	t.Parallel()
	r := newHealRig(t, false)
	if err := r.svc.Stop(); err != nil {
		t.Fatal(err)
	}
	r.pass(20*time.Minute, broken)
	if r.svc.Status().Connected || r.asked.Load() != 0 || r.restarts.Load() != 0 {
		t.Fatal("something started")
	}
}

// The servers are asked past the VPN, over TCP.
func TestServerAnswersPastTheVPN(t *testing.T) {
	t.Parallel()
	r := newHealRig(t, false)
	r.svc.askServer = nil
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer ln.Close()
	at := func(kind string, port int) {
		out, _ := json.Marshal(map[string]any{"type": kind, "server": "127.0.0.1", "server_port": port})
		r.svc.mu.Lock()
		defer r.svc.mu.Unlock()
		server := *r.svc.server
		server.Mesh.ControlURL = ""
		server.Routes = append(server.Routes[:0:0], server.Routes...)
		for i := range server.Routes {
			server.Routes[i].Outbound = out
		}
		r.svc.server = &server
	}
	eng := r.svc.engine
	port := ln.Addr().(*net.TCPAddr).Port
	at("vless", port)
	if !r.svc.serverAnswers(context.Background(), eng) {
		t.Fatal("the server listens")
	}
	at("hysteria2", port)
	if r.svc.serverAnswers(context.Background(), eng) {
		t.Fatal("a route over UDP says nothing over TCP")
	}
	ln.Close()
	at("vless", port)
	if r.svc.serverAnswers(context.Background(), eng) {
		t.Fatal("nobody listens")
	}
}

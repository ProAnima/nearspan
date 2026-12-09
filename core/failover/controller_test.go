package failover

import (
	"context"
	"errors"
	"strings"
	"sync"
	"testing"
	"time"
)

var t0 = time.Date(2026, 11, 26, 12, 0, 0, 0, time.UTC)

func at(sec int) time.Time { return t0.Add(time.Duration(sec) * time.Second) }

// world says whether a route works at a given virtual time.
type world struct {
	mu   sync.Mutex
	now  time.Time
	down map[string][][2]int // route -> [from, to) seconds when it is down; to<0 = forever
	log  []string            // probes as "route@sec"
}

func newWorld() *world { return &world{down: map[string][][2]int{}} }

func (w *world) outage(route string, from, to int) {
	w.down[route] = append(w.down[route], [2]int{from, to})
}

func (w *world) Probe(_ context.Context, id string) (time.Duration, error) {
	w.mu.Lock()
	defer w.mu.Unlock()
	sec := int(w.now.Sub(t0) / time.Second)
	w.log = append(w.log, id+"@"+itoa(sec))
	for _, o := range w.down[id] {
		if sec >= o[0] && (o[1] < 0 || sec < o[1]) {
			return 0, errors.New("timeout")
		}
	}
	return 40 * time.Millisecond, nil
}

type switches struct {
	mu  sync.Mutex
	log []string
}

func (s *switches) Switch(id string) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.log = append(s.log, id)
	return nil
}

func itoa(v int) string {
	if v == 0 {
		return "0"
	}
	neg := v < 0
	if neg {
		v = -v
	}
	var b []byte
	for v > 0 {
		b = append([]byte{byte('0' + v%10)}, b...)
		v /= 10
	}
	if neg {
		b = append([]byte{'-'}, b...)
	}
	return string(b)
}

var ladder = []string{"vless-main", "vless-ingress", "hy2-main", "trojan-main"}

type harness struct {
	t       *testing.T
	w       *world
	sw      *switches
	c       *Controller
	now     time.Time
	events  []Event
	refresh int
}

func newHarness(t *testing.T) *harness {
	h := &harness{t: t, w: newWorld(), sw: &switches{}, now: t0}
	c, err := New(ladder, DefaultPolicy(), h.w, h.sw, Options{
		OnEvent:   func(e Event) { h.events = append(h.events, e) },
		OnRefresh: func() { h.refresh++ },
	})
	if err != nil {
		t.Fatal(err)
	}
	h.c = c
	return h
}

// runUntil acts at every due moment up to and including sec.
func (h *harness) runUntil(sec int) {
	end := at(sec)
	for i := 0; i < 100000; i++ {
		next := h.c.Next()
		if next.IsZero() || next.Before(h.now) {
			next = h.now
		}
		if next.After(end) {
			h.now = end
			return
		}
		h.now = next
		h.w.mu.Lock()
		h.w.now = next
		h.w.mu.Unlock()
		h.c.Act(context.Background(), next)
	}
	h.t.Fatal("runner did not converge")
}

func (h *harness) expect(sec int, mode Mode, active string) {
	h.t.Helper()
	h.runUntil(sec)
	s := h.c.Snapshot()
	if s.Mode != mode || s.Active != active {
		h.t.Fatalf("at %ds: got mode=%s active=%q, want mode=%s active=%q", sec, s.Mode, s.Active, mode, active)
	}
}

func TestStartsOnPrimaryWhenEverythingWorks(t *testing.T) {
	h := newHarness(t)
	h.expect(0, ModePrimary, "vless-main")
	h.expect(600, ModePrimary, "vless-main")
	if len(h.sw.log) != 1 {
		t.Fatalf("expected a single initial switch, got %v", h.sw.log)
	}
}

func TestStartSkipsADeadPrimary(t *testing.T) {
	h := newHarness(t)
	h.w.outage("vless-main", 0, -1)
	h.expect(0, ModeReserve, "vless-ingress")
}

func TestFailsOverOnlyAfterThreeConsecutiveFailures(t *testing.T) {
	h := newHarness(t)
	h.w.outage("vless-main", 60, -1)
	h.expect(69, ModePrimary, "vless-main") // failures at 60 and 65 are not enough
	h.expect(70, ModeReserve, "vless-ingress")
	last := h.events[len(h.events)-1]
	if last.Kind != EventSwitched || last.From != "vless-main" || last.To != "vless-ingress" {
		t.Fatalf("unexpected event %+v", last)
	}
}

func TestSingleFailedProbeDoesNotSwitch(t *testing.T) {
	h := newHarness(t)
	h.w.outage("vless-main", 60, 61) // one bad probe
	h.expect(300, ModePrimary, "vless-main")
	// The failure is re-checked after Recheck (65), and the route having
	// answered, the checks go back to every CheckInterval (80, 95, ...).
	var around []string
	for _, p := range h.w.log {
		if p == "vless-main@60" || p == "vless-main@65" || p == "vless-main@70" || p == "vless-main@80" {
			around = append(around, p)
		}
	}
	if want := []string{"vless-main@60", "vless-main@65", "vless-main@80"}; !equal(around, want) {
		t.Fatalf("probes around the failure = %v, want %v", around, want)
	}
}

// Without Recheck the active route is checked at the plain interval, as
// policies written before it expect.
func TestZeroRecheckKeepsThePlainInterval(t *testing.T) {
	h := &harness{t: t, w: newWorld(), sw: &switches{}, now: t0}
	policy := DefaultPolicy()
	policy.Recheck = 0
	c, err := New(ladder, policy, h.w, h.sw, Options{})
	if err != nil {
		t.Fatal(err)
	}
	h.c = c
	h.w.outage("vless-main", 60, -1)
	h.expect(89, ModePrimary, "vless-main")
	h.expect(90, ModeReserve, "vless-ingress")
}

func equal(a, b []string) bool {
	if len(a) != len(b) {
		return false
	}
	for i := range a {
		if a[i] != b[i] {
			return false
		}
	}
	return true
}

func TestFailoverPicksHighestPriorityRouteThatAnswers(t *testing.T) {
	h := newHarness(t)
	h.w.outage("vless-main", 60, -1)
	h.w.outage("vless-ingress", 60, -1)
	h.expect(90, ModeReserve, "hy2-main")
}

func TestAllDownRetriesForeverWithBackoffAndRefreshes(t *testing.T) {
	h := newHarness(t)
	for _, r := range ladder {
		h.w.outage(r, 60, 1000)
	}
	h.expect(90, ModeReconnecting, "")
	h.expect(999, ModeReconnecting, "")

	var attempts []int
	for _, p := range h.w.log {
		if at, ok := strings.CutPrefix(p, "vless-main@"); ok {
			var sec int
			for _, ch := range at {
				sec = sec*10 + int(ch-'0')
			}
			if sec > 70 {
				attempts = append(attempts, sec)
			}
		}
	}
	want := []int{75, 85, 105, 145, 205, 265, 325}
	for i, w := range want {
		if i >= len(attempts) || attempts[i] != w {
			t.Fatalf("retry schedule = %v, want prefix %v", attempts, want)
		}
	}
	if h.refresh == 0 {
		t.Fatal("expected config refresh requests while everything is down")
	}
	s := h.c.Snapshot()
	if s.Attempt < 10 || s.NextAttemptAt.IsZero() {
		t.Fatalf("snapshot should expose retry progress: %+v", s)
	}
	h.expect(1045, ModePrimary, "vless-main") // first retry after the outage ends
}

func TestReturnsToPrimaryOnlyAfterStableRecovery(t *testing.T) {
	h := newHarness(t)
	h.w.outage("vless-main", 60, 300)
	h.expect(90, ModeReserve, "vless-ingress")
	// On the reserve from 70; recovery probes run every 60s from 130:
	// 130/190/250 fail, 310/370/430 pass.
	h.expect(429, ModeReserve, "vless-ingress")
	h.expect(430, ModePrimary, "vless-main")
	last := h.events[len(h.events)-1]
	if last.To != "vless-main" || last.Reason == "" {
		t.Fatalf("unexpected return event %+v", last)
	}
}

func TestFlappingPrimaryIsHeldOffForLonger(t *testing.T) {
	h := newHarness(t)
	h.w.outage("vless-main", 60, 300)
	h.expect(430, ModePrimary, "vless-main")
	// Fails again right after the return: 460, 465, 470 -> back to reserve.
	h.w.outage("vless-main", 460, 500)
	h.expect(470, ModeReserve, "vless-ingress")
	// Stable again from 500, but held off for 4 minutes (until 710) instead
	// of returning after three probes at 650.
	h.expect(709, ModeReserve, "vless-ingress")
	h.expect(710, ModePrimary, "vless-main")
}

func TestPinnedRouteIsNeverSwitchedAutomatically(t *testing.T) {
	h := newHarness(t)
	h.expect(0, ModePrimary, "vless-main")
	if err := h.c.Pin(h.now, "trojan-main"); err != nil {
		t.Fatal(err)
	}
	h.w.outage("trojan-main", 30, -1)
	h.expect(600, ModePinned, "trojan-main")
	h.c.Unpin()
	h.expect(601, ModePrimary, "vless-main")
}

// A pin set before the first Act (a restart with a pinned route) and a
// network change both keep the user's choice.
func TestPinSurvivesStartAndNetworkChange(t *testing.T) {
	h := newHarness(t)
	if err := h.c.Pin(h.now, "hy2-main"); err != nil {
		t.Fatal(err)
	}
	h.expect(0, ModePinned, "hy2-main")
	h.c.NetworkChanged(h.now)
	h.expect(1, ModePinned, "hy2-main")
	if last := h.sw.log[len(h.sw.log)-1]; last != "hy2-main" {
		t.Fatalf("the selector must stay on the pinned route: %v", h.sw.log)
	}
}

func TestPinRejectsUnknownRoute(t *testing.T) {
	h := newHarness(t)
	if err := h.c.Pin(h.now, "nope"); err == nil {
		t.Fatal("expected an error")
	}
}

func TestNetworkChangeReselectsFromPrimaryImmediately(t *testing.T) {
	h := newHarness(t)
	h.w.outage("vless-main", 60, 100)
	h.expect(120, ModeReserve, "vless-ingress")
	h.c.NetworkChanged(h.now)
	h.expect(120, ModePrimary, "vless-main")
}

// Failing connections make the check immediate, and a check that fails
// then counts as two failures: the next one, Recheck later, switches. A
// single failed probe never does.
func TestPassiveFailuresPlusTwoProbesSwitch(t *testing.T) {
	h := newHarness(t)
	h.w.outage("vless-main", 62, -1)
	h.expect(62, ModePrimary, "vless-main")
	h.c.ReportFailures()
	h.expect(66, ModePrimary, "vless-main") // checked at 62: failed, not yet down
	h.expect(67, ModeReserve, "vless-ingress")
	var probes []string
	for _, p := range h.w.log {
		if p == "vless-main@62" || p == "vless-main@67" {
			probes = append(probes, p)
		}
	}
	if !equal(probes, []string{"vless-main@62", "vless-main@67"}) {
		t.Fatalf("checked at once and again after Recheck: %v", probes)
	}
}

// A report on a healthy route (connections to a dead site got no answer)
// followed by one probe lost by chance does not switch.
func TestReportPlusOneUnluckyProbeDoesNotSwitch(t *testing.T) {
	h := newHarness(t)
	h.w.outage("vless-main", 62, 63) // exactly the probe after the report
	h.expect(62, ModePrimary, "vless-main")
	h.c.ReportFailures()
	h.expect(600, ModePrimary, "vless-main")
	if log := h.sw.snapshot(); len(log) != 1 {
		t.Fatalf("no switch on one lost probe: %v", log)
	}
}

// A report is about the route that was active when it came: after a network
// change or a switch it is dropped, not applied to what was chosen since.
func TestStaleReportIsDropped(t *testing.T) {
	// Before a network change.
	h := newHarness(t)
	h.expect(30, ModePrimary, "vless-main")
	h.c.ReportFailures()
	h.c.NetworkChanged(h.now)
	h.runUntil(30) // the reselect
	if next := h.c.Next(); next.IsZero() || !next.After(h.now) {
		t.Fatalf("no urgent check left after the reselect: next = %v", next)
	}
	// Raced by the reselect request itself.
	h = newHarness(t)
	h.expect(30, ModePrimary, "vless-main")
	h.c.NetworkChanged(h.now)
	h.c.ReportFailures()
	h.runUntil(30)
	if next := h.c.Next(); next.IsZero() || !next.After(h.now) {
		t.Fatalf("a report that came with the reselect is dropped too: next = %v", next)
	}
	// Before a pin (a switch made by the user).
	h = newHarness(t)
	h.expect(30, ModePrimary, "vless-main")
	h.c.ReportFailures()
	if err := h.c.Pin(h.now, "hy2-main"); err != nil {
		t.Fatal(err)
	}
	h.w.outage("hy2-main", 30, 31)
	if next := h.c.Next(); next.IsZero() {
		t.Fatal("the report was about the route before the pin")
	}
}

// A pinned route that is down stays in use, and is then checked at the plain
// interval: 5 s of probe and 10 s of rest, not one probe after another.
func TestPinnedDeadRouteIsNotProbedBackToBack(t *testing.T) {
	h := newHarness(t)
	h.expect(0, ModePrimary, "vless-main")
	if err := h.c.Pin(h.now, "trojan-main"); err != nil {
		t.Fatal(err)
	}
	h.w.outage("trojan-main", 10, -1)
	h.expect(120, ModePinned, "trojan-main")
	var probes []string
	for _, p := range h.w.log {
		if at, ok := strings.CutPrefix(p, "trojan-main@"); ok && at != "0" {
			probes = append(probes, at)
		}
	}
	// Up at 15 (the first check after the pin at 0 is at 15): fails at 15,
	// re-checked at 20 and 25 (confirmed), then every 15 s.
	want := []string{"15", "20", "25", "40", "55", "70", "85", "100", "115"}
	if !equal(probes, want) {
		t.Fatalf("checks of the pinned route at %v, want %v", probes, want)
	}
}

// After a wake the active route is checked at the given moment and nothing
// else changes: no observation is dropped, nothing is reselected, a flapping
// primary stays held off, and no event is logged.
func TestCheckAtChecksWithoutForgetting(t *testing.T) {
	h := newHarness(t)
	h.w.outage("vless-main", 60, 300)
	h.expect(430, ModePrimary, "vless-main")
	h.w.outage("vless-main", 460, 500)
	h.expect(470, ModeReserve, "vless-ingress") // held off until 710
	events := len(h.events)
	switches := len(h.sw.snapshot())

	// Many wakes, the primary answering at each: it is not taken back early.
	for sec := 480; sec < 700; sec += 20 {
		h.runUntil(sec)
		h.c.CheckAt(at(sec + 2))
		if next := h.c.Next(); next.After(at(sec + 2)) {
			t.Fatalf("at %d: the check is due at %d, got %v", sec, sec+2, next)
		}
	}
	h.expect(709, ModeReserve, "vless-ingress")
	if len(h.events) != events || len(h.sw.snapshot()) != switches {
		t.Fatalf("wakes logged events %v or switched %v", h.events[events:], h.sw.snapshot()[switches:])
	}
	for _, r := range h.c.Snapshot().Routes {
		if r.Health == HealthUnknown {
			t.Fatalf("observations are kept: %+v", r)
		}
	}
	h.expect(710, ModePrimary, "vless-main")

	// A check that was overdue is not made before the given moment.
	h.runUntil(800)
	h.c.CheckAt(at(803))
	if next := h.c.Next(); !next.Equal(at(803)) {
		t.Fatalf("the check waits for the network: next = %v, want %v", next, at(803))
	}
	// One failed check after a wake is one failure of three.
	h.w.outage("vless-main", 803, 804)
	h.expect(900, ModePrimary, "vless-main")
}

// With every route down a wake brings the next attempt forward.
func TestCheckAtBringsTheReconnectForward(t *testing.T) {
	h := newHarness(t)
	for _, r := range ladder {
		h.w.outage(r, 60, 400)
	}
	h.expect(399, ModeReconnecting, "")
	// The next attempt is far off (the 60 s step); a wake at 410 makes it 412.
	h.runUntil(410)
	if next := h.c.Next(); !next.After(at(412)) {
		t.Fatalf("the test wants a later attempt to bring forward: %v", next)
	}
	h.c.CheckAt(at(412))
	h.expect(411, ModeReconnecting, "")
	h.expect(412, ModePrimary, "vless-main")
}

func TestEventCallbackMayReadSnapshot(t *testing.T) {
	w, sw := newWorld(), &switches{}
	var c *Controller
	var seen []Mode
	c, err := New(ladder, DefaultPolicy(), w, sw, Options{OnEvent: func(Event) { seen = append(seen, c.Snapshot().Mode) }})
	if err != nil {
		t.Fatal(err)
	}
	done := make(chan struct{})
	go func() { c.Act(context.Background(), t0); close(done) }()
	select {
	case <-done:
	case <-time.After(5 * time.Second):
		t.Fatal("deadlock: callback could not read the snapshot")
	}
	if len(seen) != 1 || seen[0] != ModePrimary {
		t.Fatalf("unexpected modes seen by callback: %v", seen)
	}
}

func TestNewRejectsBadInput(t *testing.T) {
	if _, err := New(nil, DefaultPolicy(), newWorld(), &switches{}, Options{}); err == nil {
		t.Fatal("empty ladder must fail")
	}
	if _, err := New([]string{"a", "a"}, DefaultPolicy(), newWorld(), &switches{}, Options{}); err == nil {
		t.Fatal("duplicate routes must fail")
	}
	bad := DefaultPolicy()
	bad.Backoff = nil
	if _, err := New(ladder, bad, newWorld(), &switches{}, Options{}); err == nil {
		t.Fatal("invalid policy must fail")
	}
}

// gate is a prober whose routes answer, fail or hang until released.
type gate struct {
	mu      sync.Mutex
	fail    map[string]bool
	hang    map[string]chan struct{}
	started chan string
}

func (g *gate) Probe(ctx context.Context, id string) (time.Duration, error) {
	g.mu.Lock()
	fail, hang, started := g.fail[id], g.hang[id], g.started
	g.mu.Unlock()
	if started != nil {
		started <- id
	}
	if hang != nil {
		select {
		case <-hang:
		case <-ctx.Done():
			return 0, ctx.Err()
		}
	}
	if fail {
		return 0, errors.New("timeout")
	}
	return 40 * time.Millisecond, nil
}

func (s *switches) snapshot() []string {
	s.mu.Lock()
	defer s.mu.Unlock()
	return append([]string(nil), s.log...)
}

func waitSwitch(t *testing.T, sw *switches, want string) {
	t.Helper()
	deadline := time.Now().Add(5 * time.Second)
	for time.Now().Before(deadline) {
		if log := sw.snapshot(); len(log) > 0 && log[len(log)-1] == want {
			return
		}
		time.Sleep(time.Millisecond)
	}
	t.Fatalf("no switch to %s: %v", want, sw.snapshot())
}

// The switch does not wait for routes below the one chosen: a reserve that
// answers at once takes over while a dead route further down is still
// timing out, and the outcome of that route is still recorded when it ends.
func TestSwitchDoesNotWaitForSlowerLowerRoutes(t *testing.T) {
	g := &gate{fail: map[string]bool{"vless-main": true, "trojan-main": true}, hang: map[string]chan struct{}{"trojan-main": make(chan struct{})}}
	sw := &switches{}
	var mu sync.Mutex
	var events []Event
	c, err := New(ladder, DefaultPolicy(), g, sw, Options{OnEvent: func(e Event) {
		mu.Lock()
		events = append(events, e)
		mu.Unlock()
	}})
	if err != nil {
		t.Fatal(err)
	}
	acted := make(chan struct{})
	go func() { c.Act(context.Background(), t0); close(acted) }()
	waitSwitch(t, sw, "vless-ingress")
	// Already switched and announced, with trojan-main still unanswered.
	deadline := time.Now().Add(5 * time.Second)
	for {
		mu.Lock()
		announced := len(events) == 1 && events[0].To == "vless-ingress"
		mu.Unlock()
		if announced {
			break
		}
		if time.Now().After(deadline) {
			t.Fatalf("the switch is announced at once: %v", events)
		}
		time.Sleep(time.Millisecond)
	}
	if s := c.Snapshot(); s.Mode != ModeReserve || s.Active != "vless-ingress" {
		t.Fatalf("switched before the slow route ended: %+v", s)
	}
	select {
	case <-acted:
		t.Fatal("Act must still wait for the slow probe to record it")
	default:
	}
	close(g.hang["trojan-main"])
	<-acted
	for _, r := range c.Snapshot().Routes {
		if r.ID == "trojan-main" && r.Health != HealthDown {
			t.Fatalf("the outcome of the slow route is recorded: %+v", r)
		}
		if r.ID == "hy2-main" && r.Health != HealthUp {
			t.Fatalf("a lower route that answered is recorded: %+v", r)
		}
	}
	if log := sw.snapshot(); len(log) != 1 {
		t.Fatalf("one switch only: %v", log)
	}
}

// A higher-priority route that is slow but alive still wins: nothing below
// it is chosen while it has not answered.
func TestSlowPrimaryStillWinsOverAFastReserve(t *testing.T) {
	g := &gate{fail: map[string]bool{}, hang: map[string]chan struct{}{"vless-main": make(chan struct{})}, started: make(chan string, 8)}
	sw := &switches{}
	c, err := New(ladder, DefaultPolicy(), g, sw, Options{})
	if err != nil {
		t.Fatal(err)
	}
	acted := make(chan struct{})
	go func() { c.Act(context.Background(), t0); close(acted) }()
	for range ladder {
		<-g.started
	}
	time.Sleep(20 * time.Millisecond) // the three fast routes have answered
	if early := sw.snapshot(); len(early) != 0 {
		t.Fatalf("nothing is chosen before the primary answers: %v", early)
	}
	close(g.hang["vless-main"])
	<-acted
	if s := c.Snapshot(); s.Mode != ModePrimary || s.Active != "vless-main" || len(sw.snapshot()) != 1 {
		t.Fatalf("the primary wins: %+v, switches %v", s, sw.snapshot())
	}
}

// Stopping the VPN cancels the check under way. A cancelled probe says
// nothing about a route: no failure is counted, no switch is made and no
// "everything is down" event reaches the log.
func TestCancelledCheckLeavesNoTrace(t *testing.T) {
	for _, phase := range []string{"start", "active check", "reconnecting"} {
		t.Run(phase, func(t *testing.T) {
			g := &gate{fail: map[string]bool{}, hang: map[string]chan struct{}{}}
			sw := &switches{}
			var mu sync.Mutex
			var events []Event
			c, err := New(ladder, DefaultPolicy(), g, sw, Options{OnEvent: func(e Event) {
				mu.Lock()
				events = append(events, e)
				mu.Unlock()
			}})
			if err != nil {
				t.Fatal(err)
			}
			now := t0
			switch phase {
			case "active check":
				c.Act(context.Background(), now) // on the primary
				now = now.Add(15 * time.Second)
			case "reconnecting":
				g.mu.Lock()
				for _, id := range ladder {
					g.fail[id] = true
				}
				g.mu.Unlock()
				c.Act(context.Background(), now) // everything is down
				now = now.Add(5 * time.Second)
			}
			before := c.Snapshot()
			mu.Lock()
			eventsBefore := len(events)
			mu.Unlock()
			switchesBefore := len(sw.snapshot())

			// Every probe hangs until the context ends.
			g.mu.Lock()
			for _, id := range ladder {
				g.hang[id] = make(chan struct{})
			}
			g.started = make(chan string, 8)
			g.mu.Unlock()
			ctx, cancel := context.WithCancel(context.Background())
			acted := make(chan struct{})
			go func() { c.Act(ctx, now); close(acted) }()
			<-g.started
			cancel()
			select {
			case <-acted:
			case <-time.After(5 * time.Second):
				t.Fatal("Act did not return after its context ended")
			}

			after := c.Snapshot()
			if after.Mode != before.Mode || after.Active != before.Active || after.Attempt != before.Attempt {
				t.Fatalf("state changed by a cancelled check: %+v -> %+v", before, after)
			}
			for i, r := range after.Routes {
				if r.Health != before.Routes[i].Health {
					t.Fatalf("route %s: health %s -> %s after a cancelled probe", r.ID, before.Routes[i].Health, r.Health)
				}
			}
			mu.Lock()
			defer mu.Unlock()
			if log := sw.snapshot(); len(events) != eventsBefore || len(log) != switchesBefore {
				t.Fatalf("a cancelled check left events %v, switches %v", events[eventsBefore:], log[switchesBefore:])
			}
		})
	}
}

// A dead active route is confirmed within two Recheck steps, not two full
// intervals: the whole switch takes 10 virtual seconds from the first
// failed probe.
func TestDeadRouteIsConfirmedQuickly(t *testing.T) {
	h := newHarness(t)
	h.w.outage("hy2-main", 0, -1)
	h.w.outage("vless-main", 30, -1)
	h.w.outage("vless-ingress", 30, -1)
	h.expect(39, ModePrimary, "vless-main")
	h.expect(40, ModeReserve, "trojan-main")
}

// Routes that are not in use are probed every RecoverInterval too: one that
// missed a probe at start is not shown as down until the next failure of
// the active route, and one that died quietly is shown as down.
func TestIdleRoutesAreRecheckedInTheBackground(t *testing.T) {
	h := newHarness(t)
	h.w.outage("hy2-main", 0, 30) // a hiccup while starting
	h.expect(0, ModePrimary, "vless-main")
	health := func(id string) Health {
		for _, r := range h.c.Snapshot().Routes {
			if r.ID == id {
				return r.Health
			}
		}
		return ""
	}
	if health("hy2-main") != HealthDown {
		t.Fatalf("hy2-main missed its probe at start: %s", health("hy2-main"))
	}
	h.expect(59, ModePrimary, "vless-main")
	if health("hy2-main") != HealthDown {
		t.Fatal("not re-checked before RecoverInterval")
	}
	h.expect(60, ModePrimary, "vless-main")
	if health("hy2-main") != HealthUp {
		t.Fatalf("re-checked after a minute: %s", health("hy2-main"))
	}
	// A reserve that dies while the primary works is noticed as well, and
	// none of this ever switches away from a working primary.
	h.w.outage("trojan-main", 100, -1)
	h.expect(120, ModePrimary, "vless-main")
	if health("trojan-main") != HealthDown {
		t.Fatalf("a dead reserve is shown as down: %s", health("trojan-main"))
	}
	if log := h.sw.snapshot(); len(log) != 1 {
		t.Fatalf("background checks never switch: %v", log)
	}
	// The same on a pinned route.
	if err := h.c.Pin(h.now, "vless-ingress"); err != nil {
		t.Fatal(err)
	}
	h.w.outage("hy2-main", 130, -1)
	h.expect(200, ModePinned, "vless-ingress")
	if health("hy2-main") != HealthDown {
		t.Fatalf("checked while pinned: %s", health("hy2-main"))
	}
}

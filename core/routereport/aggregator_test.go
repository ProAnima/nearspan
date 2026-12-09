package routereport

import (
	"encoding/json"
	"errors"
	"strings"
	"testing"
	"time"
)

// t0 is a window boundary for every interval the panel may give (an hour).
var t0 = time.Date(2026, 12, 9, 11, 0, 0, 0, time.UTC)

func at(sec int) time.Time { return t0.Add(time.Duration(sec) * time.Second) }

var relayRoutes = []string{"vless", "hysteria2-ingress"}

func newAgg(interval int) *Aggregator {
	return NewAggregator(Config{
		Interval: time.Duration(interval) * time.Second, Revision: "1a2b3c4d5e6f7a8b", RelayRoutes: relayRoutes,
	})
}

// run observes st every second from second from to second to, inclusive.
func run(a *Aggregator, from, to int, st State) {
	for s := from; s <= to; s++ {
		a.Observe(at(s), st)
	}
}

func on(route string) State { return State{Connected: true, Route: route} }

func routeOf(t *testing.T, w Window, id string) RouteWindow {
	t.Helper()
	for _, r := range w.Routes {
		if r.ID == id {
			return r
		}
	}
	t.Fatalf("window %s has no route %q: %+v", w.From, id, w.Routes)
	return RouteWindow{}
}

func TestWindowsAreAlignedAndCloseAtTheirEnd(t *testing.T) {
	a := newAgg(900)
	// Connected at 11:07; windows close at 11:15 and 11:30, not before.
	run(a, 7*60, 15*60-1, on("vless"))
	if got := a.TakeClosed(); len(got) != 0 {
		t.Fatalf("a window closed before its end: %+v", got)
	}
	run(a, 15*60, 30*60, on("vless"))
	got := a.TakeClosed()
	if len(got) != 2 {
		t.Fatalf("want two closed windows, got %+v", got)
	}
	first, second := got[0], got[1]
	if first.From != "2026-12-09T11:00:00Z" || first.To != "2026-12-09T11:15:00Z" ||
		second.From != "2026-12-09T11:15:00Z" || second.To != "2026-12-09T11:30:00Z" {
		t.Fatalf("windows are not aligned to :00 and :15: %s-%s, %s-%s", first.From, first.To, second.From, second.To)
	}
	if first.ConnectedS != 8*60 || second.ConnectedS != 900 {
		t.Fatalf("connected_s: %d and %d, want 480 and 900", first.ConnectedS, second.ConnectedS)
	}
	if r := routeOf(t, first, "vless"); r.ActiveS != 8*60 || r.Probes != 0 || r.Latency != nil {
		t.Fatalf("active route of the first window: %+v", r)
	}
	if first.ConfigRevision != "1a2b3c4d5e6f7a8b" {
		t.Fatalf("revision: %q", first.ConfigRevision)
	}
}

func TestAlignmentIsUTCAndCountsFromTheEpoch(t *testing.T) {
	plus3 := time.FixedZone("UTC+3", 3*3600)
	for _, c := range []struct {
		interval int
		local    time.Time
		want     string
	}{
		{900, time.Date(2026, 12, 9, 14, 44, 59, 0, plus3), "2026-12-09T11:30:00Z"},
		{300, time.Date(2026, 12, 9, 14, 45, 0, 0, plus3), "2026-12-09T11:45:00Z"},
		{3600, time.Date(2026, 12, 9, 14, 59, 59, 0, plus3), "2026-12-09T11:00:00Z"},
		// An interval that does not divide a day still counts from the epoch.
		{700, time.Unix(1765278000+699, 0), formatTime(time.Unix(1765278000+699-(1765278000+699)%700, 0))},
	} {
		got := formatTime(align(c.local, time.Duration(c.interval)*time.Second))
		if got != c.want {
			t.Errorf("align(%v, %d) = %s, want %s", c.local, c.interval, got, c.want)
		}
	}
}

func TestProbesGiveCountsMedianAndMax(t *testing.T) {
	a := newAgg(300)
	run(a, 0, 10, on("vless"))
	for i, ms := range []int{140, 85, 60, 90, 85} {
		a.Probe("vless", at(10+i), time.Duration(ms)*time.Millisecond, nil)
	}
	a.Probe("hysteria2-ingress", at(20), 120*time.Millisecond, nil)
	a.Probe("hysteria2-ingress", at(21), 210*time.Millisecond, nil)
	a.Probe("hysteria2-ingress", at(22), 0, errors.New("i/o timeout"))
	a.Probe("hysteria2-ingress", at(23), 0, errors.New("connection refused"))
	run(a, 11, 300, on("vless"))
	got := a.TakeClosed()
	if len(got) != 1 {
		t.Fatalf("closed: %+v", got)
	}
	v := routeOf(t, got[0], "vless")
	if v.Probes != 5 || v.OK != 5 || v.Fail != 0 || v.Latency == nil || v.Latency.P50 != 85 || v.Latency.Max != 140 {
		t.Fatalf("vless: %+v latency %+v", v, v.Latency)
	}
	h := routeOf(t, got[0], "hysteria2-ingress")
	// Two answered: the lower of the two middle values.
	if h.Probes != 4 || h.OK != 2 || h.Fail != 2 || h.Latency.P50 != 120 || h.Latency.Max != 210 {
		t.Fatalf("hysteria2-ingress: %+v latency %+v", h, h.Latency)
	}
	if h.Errors[ErrTimeout] != 1 || h.Errors[ErrRefused] != 1 || len(h.Errors) != 2 {
		t.Fatalf("errors: %v", h.Errors)
	}
	if h.ActiveS != 0 || v.ActiveS != 300 {
		t.Fatalf("active: vless %d, hysteria2-ingress %d", v.ActiveS, h.ActiveS)
	}
}

func TestNoLatencyWithoutAnAnsweredProbe(t *testing.T) {
	a := newAgg(300)
	run(a, 0, 5, on("vless"))
	a.Probe("vless", at(5), 0, errors.New("tls: handshake failure"))
	run(a, 6, 300, on("vless"))
	w := a.TakeClosed()[0]
	r := routeOf(t, w, "vless")
	if r.Latency != nil || r.OK != 0 || r.Fail != 1 || r.Errors[ErrTLS] != 1 {
		t.Fatalf("route: %+v", r)
	}
	data, err := json.Marshal(w)
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(string(data), "latency_ms") {
		t.Fatalf("latency_ms must be absent when nothing answered: %s", data)
	}
	if !strings.Contains(string(data), `"errors":{"tls":1}`) {
		t.Fatalf("errors: %s", data)
	}
}

func TestOwnRoutesCountAsOneCustomBucket(t *testing.T) {
	a := newAgg(300)
	run(a, 0, 100, on("u-0123456789"))
	a.Probe("u-0123456789", at(100), 60*time.Millisecond, nil)
	a.Probe("s-abcdef0123", at(101), 70*time.Millisecond, nil)
	a.Probe("u-9999999999", at(102), 0, errors.New("connection reset by peer"))
	run(a, 101, 300, on("s-abcdef0123"))
	w := a.TakeClosed()[0]
	if len(w.Routes) != 1 {
		t.Fatalf("own routes must be one bucket, got %+v", w.Routes)
	}
	c := routeOf(t, w, CustomRoute)
	if c.Probes != 3 || c.OK != 2 || c.Fail != 1 || c.Latency.P50 != 60 || c.Latency.Max != 70 || c.ActiveS != 300 ||
		c.Errors[ErrReset] != 1 {
		t.Fatalf("custom: %+v %+v", c, c.Latency)
	}
	data, _ := json.Marshal(w)
	for _, leak := range []string{"u-0123456789", "s-abcdef0123", "u-9999999999", "reset by peer"} {
		if strings.Contains(string(data), leak) {
			t.Fatalf("the report names %q: %s", leak, data)
		}
	}
}

func TestWindowsWithoutTheVPNAreDropped(t *testing.T) {
	a := newAgg(300)
	run(a, 0, 300, State{})
	// Probes alone (a controller that was being stopped) do not keep it.
	a.Probe("vless", at(301), 40*time.Millisecond, nil)
	run(a, 301, 600, State{})
	if got := a.TakeClosed(); len(got) != 0 {
		t.Fatalf("windows with connected_s 0 were kept: %+v", got)
	}
	// Half a second connected rounds to nothing as well.
	a.Observe(at(600), on("vless"))
	a.Observe(at(600).Add(400*time.Millisecond), State{})
	run(a, 601, 900, State{})
	if got := a.TakeClosed(); len(got) != 0 {
		t.Fatalf("a window rounded to connected_s 0 was kept: %+v", got)
	}
}

func TestReconnectingSwitchesAndNetworkChanges(t *testing.T) {
	a := newAgg(300)
	run(a, 0, 99, on("vless"))
	a.Switched(at(100))
	run(a, 100, 159, State{Connected: true, Reconnecting: true})
	a.NetworkChanged(at(160))
	a.Switched(at(160))
	run(a, 160, 199, on("hysteria2-ingress"))
	run(a, 200, 300, State{})
	w := a.TakeClosed()[0]
	if w.ConnectedS != 200 || w.ReconnectingS != 60 || w.Switches != 2 || w.NetworkChanges != 1 {
		t.Fatalf("window: %+v", w)
	}
	if v, h := routeOf(t, w, "vless"), routeOf(t, w, "hysteria2-ingress"); v.ActiveS != 100 || h.ActiveS != 40 {
		t.Fatalf("active: vless %d, hysteria2-ingress %d", v.ActiveS, h.ActiveS)
	}
}

func TestSleepIsNotCountedAsConnected(t *testing.T) {
	a := newAgg(900)
	run(a, 0, 100, on("vless"))
	// The next observation comes ten minutes later: the machine slept.
	run(a, 700, 900, on("vless"))
	w := a.TakeClosed()[0]
	if w.ConnectedS != 300 {
		t.Fatalf("connected_s %d, want 100 + 200 (the sleep left out)", w.ConnectedS)
	}
}

func TestAGapClosesTheWindowItSkippedPast(t *testing.T) {
	a := newAgg(300)
	run(a, 0, 100, on("vless"))
	run(a, 1000, 1001, on("vless")) // asleep across two boundaries
	got := a.TakeClosed()
	if len(got) != 1 || got[0].From != "2026-12-09T11:00:00Z" || got[0].ConnectedS != 100 {
		t.Fatalf("closed: %+v", got)
	}
}

func TestNotBeforeKeepsWindowsFromOverlappingQueuedOnes(t *testing.T) {
	a := newAgg(900)
	a.NotBefore(at(15 * 60)) // the queue already holds 11:00-11:15
	run(a, 7*60, 20*60, on("vless"))
	a.Probe("vless", at(8*60), 50*time.Millisecond, nil) // in the slot that may not start again
	run(a, 20*60, 30*60, on("vless"))
	got := a.TakeClosed()
	if len(got) != 1 || got[0].From != "2026-12-09T11:15:00Z" || got[0].ConnectedS != 900 {
		t.Fatalf("closed: %+v", got)
	}
}

func TestALateProbeCountsInTheWindowUnderWay(t *testing.T) {
	a := newAgg(300)
	run(a, 0, 302, on("vless"))
	// Made at 298, reported at 303 (the probe took five seconds).
	a.Probe("vless", at(298), 30*time.Millisecond, nil)
	run(a, 303, 600, on("vless"))
	got := a.TakeClosed()
	if len(got) != 2 || len(got[0].Routes) != 1 || got[0].Routes[0].Probes != 0 || routeOf(t, got[1], "vless").Probes != 1 {
		t.Fatalf("closed: %+v", got)
	}
}

func TestANewIntervalAppliesFromTheNextWindow(t *testing.T) {
	a := newAgg(900)
	run(a, 0, 600, on("vless"))
	a.Configure(Config{Interval: 300 * time.Second, Revision: "next", RelayRoutes: relayRoutes})
	run(a, 601, 1200, on("vless"))
	got := a.TakeClosed()
	if len(got) != 2 || got[0].To != "2026-12-09T11:15:00Z" || got[0].ConfigRevision != "next" ||
		got[1].From != "2026-12-09T11:15:00Z" || got[1].To != "2026-12-09T11:20:00Z" {
		t.Fatalf("closed: %+v", got)
	}
}

// The interval grows (900 -> 3600): the next window starts where the last
// one ended and ends on the new grid, shorter than an hour, instead of
// nothing being collected until the next full hour.
func TestALongerIntervalStartsAShorterWindowAtOnce(t *testing.T) {
	a := newAgg(900)
	run(a, 0, 600, on("vless"))
	a.Configure(Config{Interval: 3600 * time.Second, Revision: "next", RelayRoutes: relayRoutes})
	run(a, 601, 3600, on("vless"))
	got := a.TakeClosed()
	if len(got) != 2 || got[0].From != "2026-12-09T11:00:00Z" || got[0].To != "2026-12-09T11:15:00Z" ||
		got[1].From != "2026-12-09T11:15:00Z" || got[1].To != "2026-12-09T12:00:00Z" || got[1].ConnectedS != 2700 {
		t.Fatalf("closed: %+v", got)
	}
	run(a, 3601, 7200, on("vless"))
	if got := a.TakeClosed(); len(got) != 1 || got[0].From != "2026-12-09T12:00:00Z" || got[0].To != "2026-12-09T13:00:00Z" {
		t.Fatalf("then whole hours: %+v", got)
	}
}

// After a restart with a 15-minute window queued and an hour asked for now,
// collecting starts where the queued window ended.
func TestAfterARestartTheWindowStartsWhereTheQueueEnds(t *testing.T) {
	a := newAgg(3600)
	a.NotBefore(at(15 * 60))
	run(a, 20*60, 3600, on("vless"))
	got := a.TakeClosed()
	if len(got) != 1 || got[0].From != "2026-12-09T11:15:00Z" || got[0].To != "2026-12-09T12:00:00Z" ||
		got[0].ConnectedS != 40*60 {
		t.Fatalf("closed: %+v", got)
	}
	// What is left of a slot is too short for a window (under a minute):
	// it is skipped, the next window starts on the grid.
	b := newAgg(3600)
	b.NotBefore(at(3600 - 30))
	run(b, 3600-40, 2*3600, on("vless"))
	if got := b.TakeClosed(); len(got) != 1 || got[0].From != "2026-12-09T12:00:00Z" {
		t.Fatalf("closed: %+v", got)
	}
}

// The clock jumped a month ahead and came back: the windows of that month
// do not keep anything from being collected until it comes round again,
// and nothing that was collected before the jump is collected twice.
func TestAClockSetBackDoesNotStopTheCollection(t *testing.T) {
	a := newAgg(900)
	run(a, 0, 15*60, on("vless")) // 11:00-11:15 closed
	month := 30 * 24 * 3600
	run(a, month+60, month+300, on("vless")) // a window a month ahead opens
	run(a, 15*60+10, 30*60+10, on("vless"))  // the clock is right again
	got := a.TakeClosed()
	var froms []string
	for _, w := range got {
		froms = append(froms, w.From)
	}
	if len(got) != 3 || got[0].From != "2026-12-09T11:00:00Z" || got[2].From != "2026-12-09T11:15:00Z" ||
		got[2].ConnectedS != 900-10 {
		t.Fatalf("closed: %v %+v", froms, got)
	}
	// After a restart the queue's newest window may be the one from ahead:
	// the newest one that is not counts.
	b := newAgg(900)
	b.NotBefore(at(15 * 60))
	b.NotBefore(at(month + 900))
	run(b, 20*60, 30*60, on("vless"))
	if got := b.TakeClosed(); len(got) != 1 || got[0].From != "2026-12-09T11:15:00Z" {
		t.Fatalf("after a restart: %+v", got)
	}
}

func TestCountersStayWithinTheContract(t *testing.T) {
	a := newAgg(300)
	run(a, 0, 1, on("vless"))
	for i := 0; i < MaxCount+5; i++ {
		a.Probe("vless", at(1), 200*time.Second, nil)
	}
	for i := 0; i < MaxRoutes+5; i++ {
		// Relay ids beyond the window's limit of routes are not listed.
		a.Configure(Config{Interval: 300 * time.Second, RelayRoutes: []string{"r" + itoa(i)}})
		a.Probe("r"+itoa(i), at(2), time.Millisecond, nil)
	}
	run(a, 2, 300, State{Connected: true})
	w := a.TakeClosed()[0]
	// A route keeps the bucket it was counted in when the probe came.
	v := routeOf(t, w, "vless")
	if len(w.Routes) > MaxRoutes || v.Probes > MaxCount || v.OK+v.Fail != v.Probes || v.Latency.Max > MaxLatencyMs {
		t.Fatalf("limits: %d routes, %+v %+v", len(w.Routes), v, v.Latency)
	}
}

func itoa(i int) string {
	data, _ := json.Marshal(i)
	return string(data)
}

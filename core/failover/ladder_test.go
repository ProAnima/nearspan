package failover

import (
	"context"
	"testing"
)

// The routes of these tests: a German one first in the full ladder, then
// two Polish ones and a Dutch one.
var countries = []string{"de-1", "pl-1", "pl-2", "nl-1"}

func newCountriesHarness(t *testing.T) *harness {
	h := &harness{t: t, w: newWorld(), sw: &switches{}, now: t0}
	c, err := New(countries, DefaultPolicy(), h.w, h.sw, Options{
		OnEvent: func(e Event) { h.events = append(h.events, e) },
	})
	if err != nil {
		t.Fatal(err)
	}
	h.c = c
	return h
}

// The group of Poland is chosen while the VPN is on Germany: it is used at
// once, and when its first route fails the VPN goes to the second Polish
// route, not back to Germany; once the first is stable again, back to it.
func TestAGroupFailsOverInsideItself(t *testing.T) {
	h := newCountriesHarness(t)
	h.expect(0, ModePrimary, "de-1")
	if err := h.c.SetLadder([]string{"pl-1", "pl-2", "de-1", "nl-1"}); err != nil {
		t.Fatal(err)
	}
	h.expect(1, ModePrimary, "pl-1")

	h.w.outage("pl-1", 100, 400)
	h.expect(200, ModeReserve, "pl-2")
	h.expect(900, ModePrimary, "pl-1")
	for _, e := range h.events {
		if e.Kind == EventSwitched && e.To == "de-1" && e.At.After(at(1)) {
			t.Fatalf("left the group although a route of it answered: %+v", h.events)
		}
	}
}

// With the whole group down the VPN goes on to the next group and comes back
// once the group is stable again (the default, "next").
func TestAGroupThatIsDownGivesWayToTheNext(t *testing.T) {
	h := newCountriesHarness(t)
	if err := h.c.SetLadder([]string{"pl-1", "pl-2", "nl-1", "de-1"}); err != nil {
		t.Fatal(err)
	}
	h.expect(0, ModePrimary, "pl-1")
	h.w.outage("pl-1", 100, 500)
	h.w.outage("pl-2", 100, 500)
	h.expect(200, ModeReserve, "nl-1")
	h.expect(1000, ModePrimary, "pl-1")
}

// A group that waits for its own routes never takes another one: with all
// of them down the VPN reconnects (and the kill switch, when on, holds the
// internet), and comes back on the group's first route that answers.
func TestAGroupThatWaitsKeepsToItsRoutes(t *testing.T) {
	h := newCountriesHarness(t)
	if err := h.c.SetLadder([]string{"pl-1", "pl-2"}); err != nil {
		t.Fatal(err)
	}
	h.expect(0, ModePrimary, "pl-1")
	h.w.outage("pl-1", 100, -1)
	h.w.outage("pl-2", 100, 300)
	h.expect(200, ModeReconnecting, "")
	h.expect(400, ModeReserve, "pl-2")
	for _, sw := range h.sw.log {
		if sw == "de-1" || sw == "nl-1" {
			t.Fatalf("a waiting group switched outside itself: %v", h.sw.log)
		}
	}
}

// Back to the full ladder: the automatic choice starts from its top again.
func TestBackToAllRoutes(t *testing.T) {
	h := newCountriesHarness(t)
	if err := h.c.SetLadder([]string{"pl-1", "pl-2"}); err != nil {
		t.Fatal(err)
	}
	h.expect(0, ModePrimary, "pl-1")
	if err := h.c.SetLadder(countries); err != nil {
		t.Fatal(err)
	}
	h.expect(1, ModePrimary, "de-1")
}

// A pinned route stays pinned whatever ladder comes, even one without it;
// and a ladder can only name routes the controller has.
func TestANewLadderLeavesAPinAndKnowsItsRoutes(t *testing.T) {
	h := newCountriesHarness(t)
	h.expect(0, ModePrimary, "de-1")
	if err := h.c.Pin(h.now, "nl-1"); err != nil {
		t.Fatal(err)
	}
	if err := h.c.SetLadder([]string{"pl-1", "pl-2"}); err != nil {
		t.Fatal(err)
	}
	h.expect(30, ModePinned, "nl-1")
	for _, bad := range [][]string{nil, {"pl-1", "pl-1"}, {"xx-1"}} {
		if err := h.c.SetLadder(bad); err == nil {
			t.Fatalf("ladder %v accepted", bad)
		}
	}
	h.c.Unpin()
	h.expect(31, ModePrimary, "pl-1")
}

// What was measured stays across a new ladder (the UI goes on showing it),
// and the choice that follows goes by what answers: a group whose first
// route is down starts on its second.
func TestANewLadderKeepsWhatWasMeasured(t *testing.T) {
	h := newCountriesHarness(t)
	h.w.outage("pl-1", 0, -1)
	h.expect(0, ModePrimary, "de-1")
	h.expect(70, ModePrimary, "de-1") // the others were probed meanwhile
	before := h.c.Snapshot()
	if before.Routes[1].Health != HealthDown || before.Routes[2].Health != HealthUp {
		t.Fatalf("pl-1 known down, pl-2 up: %+v", before.Routes)
	}
	if err := h.c.SetLadder([]string{"pl-1", "pl-2", "de-1", "nl-1"}); err != nil {
		t.Fatal(err)
	}
	after := h.c.Snapshot()
	for i := range before.Routes {
		if after.Routes[i] != before.Routes[i] {
			t.Fatalf("a new ladder lost what was measured: %+v -> %+v", before.Routes, after.Routes)
		}
	}
	h.c.Act(context.Background(), at(71))
	if s := h.c.Snapshot(); s.Active != "pl-2" || s.Mode != ModeReserve {
		t.Fatalf("pl-1 is down: the group's second route: %+v", s)
	}
}

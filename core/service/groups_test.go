package service

import (
	"context"
	"slices"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/failover"
)

const (
	groupB = "g-00000000b1" // hy2-main, trojan-main
	groupA = "g-00000000a1" // vless-ingress
)

// withGroups gives the live rig's routes two groups; vless-main is in none.
func withGroups(t *testing.T, r *liveRig, waitB bool) {
	t.Helper()
	next := r.svc.Settings()
	when := contract.WhenDownNext
	if waitB {
		when = contract.WhenDownWait
	}
	next.RouteGroups = []contract.RouteGroup{
		{ID: groupA, Label: "A", Routes: []string{"vless-ingress"}},
		{ID: groupB, Label: "B", Routes: []string{"hy2-main", "trojan-main"}, WhenDown: when},
	}
	if err := r.svc.UpdateSettings(context.Background(), next); err != nil {
		t.Fatal(err)
	}
}

// A group chosen while the VPN runs is used at once, without a new tunnel;
// a route of it that fails gives way to the group's next route, not to the
// route that was in use before; back to all routes, the top of the ladder.
func TestChoosingAGroupKeepsTheTunnelAndFailsOverInside(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	withGroups(t, r, false)
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	// The groups order the ladder: A, then B, then the route in no group.
	r.waitFor("start on the first group", failover.ModePrimary, "vless-ingress")
	if got := r.svc.Settings().RouteOrder; !slices.Equal(got, []string{"vless-ingress", "hy2-main", "trojan-main", "vless-main"}) {
		t.Fatalf("RouteOrder follows the groups: %v", got)
	}
	engine, _ := r.svc.running()

	if err := r.svc.SelectGroup(context.Background(), groupB); err != nil {
		t.Fatal(err)
	}
	r.waitFor("the chosen group", failover.ModePrimary, "hy2-main")
	r.set(false, "hy2-main")
	r.waitFor("the group's second route", failover.ModeReserve, "trojan-main")
	r.set(true, "hy2-main")
	r.waitFor("back on the group's first", failover.ModePrimary, "hy2-main")

	if err := r.svc.SelectGroup(context.Background(), ""); err != nil {
		t.Fatal(err)
	}
	r.waitFor("all routes again", failover.ModePrimary, "vless-ingress")
	if now, _ := r.svc.running(); now != engine {
		t.Fatal("a choice of group restarted the tunnel")
	}
	if st := r.svc.Settings(); st.SelectedGroup != "" || st.PinnedRoute != "" {
		t.Fatalf("saved: %+v", st)
	}
}

// With its routes down, a group goes on to the next ones by default, and a
// group that waits keeps to its own.
func TestAGroupDownGoesOnOrWaits(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	withGroups(t, r, false)
	if err := r.svc.SelectGroup(context.Background(), groupB); err != nil {
		t.Fatal(err)
	}
	if err := r.svc.Start(context.Background()); err != nil {
		t.Fatal(err)
	}
	r.waitFor("the chosen group from the start", failover.ModePrimary, "hy2-main")
	r.set(false, "hy2-main", "trojan-main")
	r.waitFor("the next group", failover.ModeReserve, "vless-ingress")

	withGroups(t, r, true)
	r.waitFor("waiting for the group", failover.ModeReconnecting, "")
	r.set(true, "trojan-main")
	r.waitFor("the group's route back", failover.ModeReserve, "trojan-main")
}

// A rule to a group fails over inside the group while the VPN stays on its
// own route; a new order of the group is taken without a restart.
func TestARuleToAGroupHasItsOwnFailover(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	withGroups(t, r, false)
	ctx := context.Background()
	next := r.svc.Settings()
	next.Rules = append(next.Rules, contract.LocalRule{Kind: contract.KindDomain, Value: "example.org", Action: contract.ActionProxy, Group: groupB})
	if err := r.svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	r.waitFor("the VPN on the first group", failover.ModePrimary, "vless-ingress")
	waitGroup := func(desc string, mode failover.Mode, active string) {
		t.Helper()
		waitStatus(t, r.svc, desc, func(st Status) bool {
			return len(st.Groups) == 1 && st.Groups[0].ID == groupB && st.Groups[0].Mode == mode && st.Groups[0].Active == active
		})
	}
	waitGroup("the rule's group", failover.ModePrimary, "hy2-main")
	engine, _ := r.svc.running()

	r.set(false, "hy2-main")
	waitGroup("inside the group", failover.ModeReserve, "trojan-main")
	if f := r.svc.Status().Failover; f.Active != "vless-ingress" {
		t.Fatalf("the VPN stays where it was: %+v", f)
	}
	r.set(true, "hy2-main")
	waitGroup("back", failover.ModePrimary, "hy2-main")

	next = r.svc.Settings()
	next.RouteGroups[1].Routes = []string{"trojan-main", "hy2-main"}
	if err := r.svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}
	waitGroup("the group's new first route", failover.ModePrimary, "trojan-main")
	if now, _ := r.svc.running(); now != engine {
		t.Fatal("a new order inside a group restarted the tunnel")
	}
}

// "Group by country" sorts the routes by the country known for each, and
// an own route added later joins the group of its country (its label has a
// flag).
func TestGroupByCountryAndNewRoutes(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	ctx := context.Background()
	next := r.svc.Settings()
	next.RouteCountries = map[string]string{"vless-main": "DE", "vless-ingress": "PL", "hy2-main": "PL"}
	if err := r.svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}
	if err := r.svc.GroupByCountry(ctx); err != nil {
		t.Fatal(err)
	}
	st := r.svc.Settings()
	if len(st.RouteGroups) != 2 || st.RouteGroups[0].Country != "DE" || !slices.Equal(st.RouteGroups[1].Routes, []string{"vless-ingress", "hy2-main"}) {
		t.Fatalf("groups: %+v", st.RouteGroups)
	}
	if n, err := r.svc.AddRoutes(ctx, "trojan://secret@pl.example.com:443?sni=pl.example.com#%F0%9F%87%B5%F0%9F%87%B1%20own"); err != nil || n != 1 {
		t.Fatalf("add: %d %v", n, err)
	}
	st = r.svc.Settings()
	if pl := st.RouteGroups[1].Routes; len(pl) != 3 || pl[2] == "" || pl[2][:2] != "u-" {
		t.Fatalf("the new Polish route joins Poland: %+v", st.RouteGroups)
	}
	var listed bool
	for _, rt := range r.svc.Status().Routes {
		if rt.ID == st.RouteGroups[1].Routes[2] {
			listed = rt.Country == "PL" && rt.Group == st.RouteGroups[1].ID
		}
	}
	if !listed {
		t.Fatalf("the status names the route's country and group: %+v", r.svc.Status().Routes)
	}
}

// A pin and a group exclude each other; the choice survives a restart of
// the core; a group that is removed takes the choice along.
func TestTheChoiceOfGroupIsKept(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	withGroups(t, r, false)
	ctx := context.Background()
	if err := r.svc.Pin(ctx, "vless-main"); err != nil {
		t.Fatal(err)
	}
	if err := r.svc.SelectGroup(ctx, groupB); err != nil {
		t.Fatal(err)
	}
	if st := r.svc.Settings(); st.PinnedRoute != "" || st.SelectedGroup != groupB {
		t.Fatalf("a group takes the pin's place: %+v", st)
	}
	if err := r.svc.SelectGroup(ctx, "g-0000000fff"); err == nil {
		t.Fatal("an unknown group was chosen")
	}

	again, err := New(r.svc.opts)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = again.Shutdown() })
	if err := again.Start(ctx); err != nil {
		t.Fatal(err)
	}
	r2 := &liveRig{t: t, svc: again, proxies: r.proxies}
	r2.waitFor("the group after a restart", failover.ModePrimary, "hy2-main")

	if err := again.Pin(ctx, "vless-main"); err != nil {
		t.Fatal(err)
	}
	r2.waitFor("pinned", failover.ModePinned, "vless-main")
	if st := again.Settings(); st.SelectedGroup != "" {
		t.Fatalf("a pin takes the group's place: %+v", st)
	}

	if err := again.SelectGroup(ctx, groupB); err != nil {
		t.Fatal(err)
	}
	next := again.Settings()
	next.RouteGroups = next.RouteGroups[:1] // B goes
	if err := again.UpdateSettings(ctx, next); err != nil {
		t.Fatalf("removing the chosen group: %v", err)
	}
	if st := again.Settings(); st.SelectedGroup != "" {
		t.Fatalf("the removed group is still chosen: %+v", st)
	}
	r2.waitFor("all routes", failover.ModePrimary, "vless-ingress")
}

// A group that waits, chosen while the VPN is on a route outside it and
// with every route of the group down: no traffic stays on that route. With
// the kill switch on the selector rests on the group's route (held); with
// it off traffic goes direct (the fail-open); turned on again, back to the
// group's route, not to the first of all routes; a route of the group that
// answers takes the traffic.
func TestAWaitingGroupChosenWhileDownLeavesTheRouteOutsideIt(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	withGroups(t, r, true)
	ctx := context.Background()
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	r.waitFor("start on the first group", failover.ModePrimary, "vless-ingress")
	r.set(false, "hy2-main", "trojan-main")
	if err := r.svc.SelectGroup(ctx, groupB); err != nil {
		t.Fatal(err)
	}
	r.waitFor("waiting for the group", failover.ModeReconnecting, "")
	inGroup := func(what string) {
		t.Helper()
		// The selector moves just after the state is shown: wait for it.
		var got string
		for deadline := time.Now().Add(5 * time.Second); time.Now().Before(deadline); time.Sleep(20 * time.Millisecond) {
			if got = r.svc.selected(); got == "hy2-main" || got == "trojan-main" {
				return
			}
		}
		t.Fatalf("%s: traffic must not leave through a route outside the group, selected %q", what, got)
	}
	inGroup("kill switch on")

	setKill := func(on bool) {
		t.Helper()
		next := r.svc.Settings()
		next.KillSwitch = on
		if err := r.svc.UpdateSettings(ctx, next); err != nil {
			t.Fatal(err)
		}
	}
	setKill(false)
	waitStatus(t, r.svc, "fail-open", func(st Status) bool { return st.FailOpen })
	if got := r.svc.selected(); got != configgen.TagDirect {
		t.Fatalf("with the kill switch off the outage goes direct, selected %q", got)
	}
	setKill(true)
	waitStatus(t, r.svc, "held again", func(st Status) bool { return !st.FailOpen })
	inGroup("kill switch back on")

	r.set(true, "trojan-main")
	r.waitFor("the group's route back", failover.ModeReserve, "trojan-main")
	if got := r.svc.selected(); got != "trojan-main" {
		t.Fatalf("the group's route takes the traffic, selected %q", got)
	}
}

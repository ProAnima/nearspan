package mcp

import (
	"strings"
	"testing"
)

func TestListRouteGroups(t *testing.T) {
	f, client := newFake(t)
	f.group = "g-00000000a1"
	s := New(Options{API: client})
	got, msg := call(t, s, "list_route_groups", nil)
	if msg != "" {
		t.Fatal(msg)
	}
	if sel := got["selected_group"].(map[string]any); sel["id"] != "g-00000000a1" || sel["name"] != "Poland" {
		t.Errorf("selected: %v", got["selected_group"])
	}
	groups := got["groups"].([]any)
	if len(groups) != 2 {
		t.Fatalf("groups: %v", groups)
	}
	pl, work := groups[0].(map[string]any), groups[1].(map[string]any)
	if pl["country"] != "PL" || pl["by_country"] != true || pl["when_down"] != "next" || pl["selected"] != true {
		t.Errorf("Poland: %v", pl)
	}
	members := pl["routes"].([]any)
	if len(members) != 2 || members[0].(map[string]any)["health"] != "up" ||
		members[0].(map[string]any)["label"] != "Moscow ingress" || members[1].(map[string]any)["health"] != "gone" {
		t.Errorf("Poland's routes: %v", members)
	}
	if work["when_down"] != "wait" || work["selected"] != false {
		t.Errorf("Work: %v", work)
	}
	// The rules sent to Work go through its own failover.
	if rs := work["rule_traffic"].(map[string]any); rs["mode"] != "reserve" || rs["active_route"] != "hy2-direct" {
		t.Errorf("Work's rule traffic: %v", work["rule_traffic"])
	}
	if _, ok := pl["rule_traffic"]; ok {
		t.Errorf("no rule goes to Poland: %v", pl)
	}
	// The route list and the status name the group too.
	rs, _ := call(t, s, "list_routes", nil)
	if rs["route_group"].(map[string]any)["id"] != "g-00000000a1" {
		t.Errorf("list_routes: %v", rs["route_group"])
	}
	st, _ := call(t, s, "get_vpn_status", nil)
	if st["route_group"].(map[string]any)["name"] != "Poland" {
		t.Errorf("status: %v", st["route_group"])
	}
	if strings.Contains(strings.Join(f.calls, ","), "PUT") {
		t.Errorf("a read-only tool changed something: %v", f.calls)
	}
	f.checkNoForbidden()
}

func TestSelectRouteGroup(t *testing.T) {
	f, client := newFake(t)
	f.pinned = "hy2-direct"
	// Read only: the tool is not there.
	if _, msg := call(t, New(Options{API: client}), "select_route_group", map[string]any{"group": "g-00000000a1"}); msg == "" {
		t.Error("select_route_group ran without --allow-changes")
	}
	s := New(Options{API: client, AllowChanges: true})
	got, msg := call(t, s, "select_route_group", map[string]any{"group": "g-00000000a1"})
	if msg != "" {
		t.Fatal(msg)
	}
	if !strings.Contains(got["changed"].(string), `group "g-00000000a1" (Poland)`) || f.group != "g-00000000a1" ||
		f.pinned != "" {
		t.Errorf("select: %v, group %q, pin %q", got, f.group, f.pinned)
	}
	if f.bodies["PUT /v1/routes/group"][0] != `{"group":"g-00000000a1"}` {
		t.Errorf("body: %v", f.bodies)
	}
	for _, bad := range []string{"g-00000000ff", "../status", "g-0000", "vless-ingress"} {
		before := len(f.bodies["PUT /v1/routes/group"])
		if _, msg := call(t, s, "select_route_group", map[string]any{"group": bad}); msg == "" {
			t.Errorf("%q was taken", bad)
		}
		if len(f.bodies["PUT /v1/routes/group"]) != before {
			t.Errorf("%q reached the core", bad)
		}
	}
	if _, msg := call(t, s, "select_route_group", map[string]any{}); msg == "" {
		t.Error("no group argument was taken")
	}
	got, msg = call(t, s, "select_route_group", map[string]any{"group": ""})
	if msg != "" || f.group != "" || !strings.Contains(got["changed"].(string), "all routes") {
		t.Errorf("back to all routes: %v %q", got, msg)
	}
	f.checkNoForbidden()
}

package configgen

import (
	"strings"
	"testing"

	"github.com/ProAnima/nearspan/core/contract"
)

func tunOf(t *testing.T, data []byte) map[string]any {
	t.Helper()
	for _, ib := range decode(t, data)["inbounds"].([]any) {
		if m := ib.(map[string]any); m["type"] == "tun" {
			return m
		}
	}
	t.Fatal("no tun inbound")
	return nil
}

// A restart overlaps two engines: their adapters need their own names and
// addresses, and both configs must be valid.
func TestTunSlotsDoNotCollide(t *testing.T) {
	var names, addrs []string
	for slot := range 2 {
		in := input(t, Windows)
		in.TunSlot = slot
		data, err := Build(in)
		if err != nil {
			t.Fatal(err)
		}
		singBoxAccepts(t, data)
		tun := tunOf(t, data)
		names = append(names, tun["interface_name"].(string))
		addrs = append(addrs, tun["address"].([]any)[0].(string))
		if tun["interface_name"] != TunName(slot) {
			t.Fatalf("slot %d: %v", slot, tun["interface_name"])
		}
	}
	if names[0] == names[1] || addrs[0] == addrs[1] {
		t.Fatalf("the two slots collide: %v %v", names, addrs)
	}
}

func TestStartRouteIsTheDefaultUnlessPinned(t *testing.T) {
	in := input(t, Windows)
	in.StartRoute = "vless-ingress"
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	if sel := decode(t, data)["outbounds"].([]any)[0].(map[string]any); sel["default"] != "vless-ingress" {
		t.Fatalf("a restart must begin on the route that worked: %v", sel["default"])
	}
	in.Local.PinnedRoute = "trojan-main"
	data, _ = Build(in)
	if sel := decode(t, data)["outbounds"].([]any)[0].(map[string]any); sel["default"] != "trojan-main" {
		t.Fatalf("a pinned route wins: %v", sel["default"])
	}
	in.Local.PinnedRoute, in.StartRoute = "", "gone-route"
	data, _ = Build(in)
	if sel := decode(t, data)["outbounds"].([]any)[0].(map[string]any); sel["default"] != "vless-main" {
		t.Fatalf("an unknown start route falls back to the primary: %v", sel["default"])
	}
}

// Without a private network (no relay, or the user chose none) the
// Android VPN carries no Tailscale endpoint, rules or DNS for it.
func TestAndroidWithoutAPrivateNetwork(t *testing.T) {
	in := input(t, Android)
	in.Server.Mesh = contract.Mesh{}
	in.Server.Local = true
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	if strings.Contains(string(data), `"tailscale"`) || strings.Contains(string(data), TagMeshPath) {
		t.Fatalf("no private network, nothing of it in the config:\n%s", data)
	}
}

func TestNoRoutesIsAClearError(t *testing.T) {
	in := input(t, Windows)
	in.Server.Routes = nil
	in.Server.Local = true
	if _, err := Build(in); err == nil || !strings.Contains(err.Error(), "no routes") {
		t.Fatalf("want a clear error, got %v", err)
	}
}

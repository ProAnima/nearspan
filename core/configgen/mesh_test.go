package configgen

import (
	"reflect"
	"strings"
	"testing"

	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/internal/systemdns"
)

func TestMeshOnlyWindowsHasNoVPNTunnel(t *testing.T) {
	in := input(t, Windows)
	data, err := BuildMesh(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	cfg := decode(t, data)
	if _, ok := cfg["inbounds"]; ok {
		t.Fatal("without the VPN nothing may capture the PC's traffic")
	}
	mesh := cfg["endpoints"].([]any)[0].(map[string]any)
	if mesh["system_interface"] != true || mesh["auth_key"] != "hskey-auth-test" {
		t.Fatalf("mesh endpoint must keep its interface and enrollment key: %v", mesh)
	}
	route := cfg["route"].(map[string]any)
	if route["final"] != TagDirect {
		t.Fatalf("everything else goes out directly: %v", route)
	}
	if dir, _ := mesh["taildrop_directory"].(string); !strings.HasPrefix(dir, in.StateDir) {
		t.Fatalf("taildrop must live in the mesh state, got %q", dir)
	}
	if mesh["detour"] != TagMeshPath {
		t.Fatalf("the mesh must reach its server through mesh-path: %v", mesh)
	}
	var path map[string]any
	for _, ob := range cfg["outbounds"].([]any) {
		if o := ob.(map[string]any); o["tag"] == TagMeshPath {
			path = o
		}
	}
	if path == nil || path["type"] != "urltest" {
		t.Fatalf("mesh-path must pick a working way automatically: %v", path)
	}
	ways := path["outbounds"].([]any)
	if len(ways) < 2 || ways[0] == TagDirect || ways[len(ways)-1] != TagDirect {
		t.Fatalf("our routes first, direct last (a throttled direct path must not be the first pick): %v", ways)
	}
	if path["url"] != "https://hs.example.net/key?v=88" {
		t.Fatalf("mesh-path must check the control server itself: %v", path["url"])
	}
	if _, ok := route["rules"]; ok {
		t.Fatalf("no rule may send the PC's traffic through our routes in the mesh-only config: %v", route)
	}
}

func TestMeshOnlyAndroidTunnelsOnlyMeshRanges(t *testing.T) {
	data, err := BuildMesh(input(t, Android))
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	tun := decode(t, data)["inbounds"].([]any)[0].(map[string]any)
	got := tun["route_address"].([]any)
	if len(got) != len(MeshPrefixes) || got[0] != MeshPrefixes[0] {
		t.Fatalf("the phone's tunnel must carry the mesh ranges only: %v", got)
	}
	// The system stack's TCP replies would leave our own (excluded) app
	// outside the VPN: RDP from the phone hung.
	if tun["stack"] != "gvisor" {
		t.Fatalf("the phone's tunnel must use the gvisor stack: %v", tun["stack"])
	}
	if !strings.Contains(string(data), `"tailscale"`) {
		t.Fatal("mesh names must resolve on the phone")
	}
}

func TestMeshOnlyNeedsAPrivateNetwork(t *testing.T) {
	in := input(t, Windows)
	in.Server.Mesh.ControlURL = ""
	if _, err := BuildMesh(in); err == nil {
		t.Fatal("a server config without a mesh cannot run mesh-only")
	}
}

// The private network's first way to its server is a route that carries
// traffic at once: an AmneziaWG route the user put first comes after the
// others there (it needs a handshake of its own), and direct is last.
func TestMeshPathStartsOnARouteThatWorksAtOnce(t *testing.T) {
	in := input(t, Windows)
	in.Server.Routes = append(in.Server.Routes, contract.Route{
		ID: "awg-main", Label: "AmneziaWG",
		Outbound: []byte(`{"type":"amneziawg","server":"192.0.2.10","server_port":51820,
			"address":["10.66.0.7/32"],"private_key":"yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk=",
			"peer_public_key":"xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg="}`),
	})
	in.Local.RouteOrder = []string{"awg-main", "trojan-main"}
	data, err := BuildMesh(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	var ways []any
	for _, ob := range decode(t, data)["outbounds"].([]any) {
		if o := ob.(map[string]any); o["tag"] == TagMeshPath {
			ways = o["outbounds"].([]any)
		}
	}
	if len(ways) < 3 || ways[0] != "trojan-main" || ways[len(ways)-2] != "awg-main" || ways[len(ways)-1] != TagDirect {
		t.Fatalf("the user's order, tunnels after the rest, direct last: %v", ways)
	}
}

// An own route that opens with an HTTP request resolves its server through
// dns-own. The private network alone carries the same outbounds, so it
// needs that resolver too: without it sing-box refuses the whole config and
// the user's devices cannot reach each other while the VPN is off.
func TestMeshOnlyKeepsTheResolverOfHTTPLikeOwnRoutes(t *testing.T) {
	for _, platform := range []Platform{Windows, Android} {
		in := input(t, platform)
		in.Local.ExtraRoutes = []contract.ExtraRoute{
			{ID: "u-0000000002", Label: "CDN ws", Link: "vless://11111111-1111-4111-8111-111111111111@cdn.example.com:443?security=tls&type=ws&path=%2Fws&host=cdn.example.com"},
			{ID: "u-0000000003", Label: "Trojan", Link: "trojan://pass@example.com:443?sni=example.com"},
		}
		data, err := BuildMesh(in)
		if err != nil {
			t.Fatalf("%s: %v", platform, err)
		}
		singBoxAccepts(t, data)
		cfg := decode(t, data)
		var own int
		for _, server := range cfg["dns"].(map[string]any)["servers"].([]any) {
			if server.(map[string]any)["tag"] == TagDNSOwn {
				own++
			}
		}
		if own != 1 {
			t.Fatalf("%s: want one %s server, got %d", platform, TagDNSOwn, own)
		}
	}
}

func TestMeshOnlyWithoutHTTPLikeRoutesHasNoExtraResolver(t *testing.T) {
	in := input(t, Windows)
	in.Local.ExtraRoutes = []contract.ExtraRoute{
		{ID: "u-0000000003", Label: "Trojan", Link: "trojan://pass@example.com:443?sni=example.com"},
	}
	data, err := BuildMesh(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	for _, server := range decode(t, data)["dns"].(map[string]any)["servers"].([]any) {
		if server.(map[string]any)["tag"] == TagDNSOwn {
			t.Fatal("no route needs dns-own here")
		}
	}
}

// On Windows and Linux the VPN and the private network run at once, each in
// its own sing-box with the same routes. An AmneziaWG route must be the same
// to the letter in both: internal/awg gives equal outbounds one tunnel, and
// two tunnels with one key take the server's session from each other.
func TestVPNAndMeshHaveTheSameAmneziaWGRoute(t *testing.T) {
	const priv, pub = "yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk=", "xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg="
	route := func(server string) []byte {
		return []byte(`{"type":"amneziawg","server":"` + server + `","server_port":51820,"address":["10.66.0.7/32"],
			"private_key":"` + priv + `","peer_public_key":"` + pub + `","persistent_keepalive_interval":25}`)
	}
	for _, platform := range []Platform{Windows, Linux} {
		in := input(t, platform)
		in.Server.Routes = append(in.Server.Routes,
			contract.Route{ID: "awg-main", Label: "AmneziaWG", Outbound: route("192.0.2.10")},
			contract.Route{ID: "awg-name", Label: "AmneziaWG by name", Outbound: route("awg.example.com")})
		in.Local.ExtraRoutes = []contract.ExtraRoute{{ID: "u-00000000a1", Label: "Own", Link: "[Interface]\nPrivateKey = " + priv +
			"\nAddress = 10.8.1.2/32\n[Peer]\nPublicKey = " + pub + "\nEndpoint = vpn.example.com:51820\nAllowedIPs = 0.0.0.0/0\n"}}
		vpn, err := Build(in)
		if err != nil {
			t.Fatal(err)
		}
		mesh, err := BuildMesh(in)
		if err != nil {
			t.Fatal(err)
		}
		for _, id := range []string{"awg-main", "awg-name", "u-00000000a1"} {
			a, b := outboundByTag(t, decode(t, vpn), id), outboundByTag(t, decode(t, mesh), id)
			if len(a) == 0 || !reflect.DeepEqual(a, b) {
				t.Fatalf("%s: route %s differs between the two engines:\n%v\n%v", platform, id, a, b)
			}
		}
	}
}

// A server finds the private network's server and the servers of the routes
// by the machine's own DNS first; every other computer by the config's
// direct one alone.
func TestMeshOnlyAsksTheMachinesDNSOnAServer(t *testing.T) {
	if systemDNSType != systemdns.Type {
		t.Fatalf("the config names the DNS server type %q, the engine registers %q", systemDNSType, systemdns.Type)
	}
	for _, server := range []bool{true, false} {
		in := input(t, Linux)
		in.SystemDNS = server
		data, err := BuildMesh(in)
		if err != nil {
			t.Fatal(err)
		}
		singBoxAccepts(t, data)
		want := TagDNSDirect
		if server {
			want = TagDNSSystem
		}
		cfg := decode(t, data)
		if got := cfg["dns"].(map[string]any)["final"]; got != want {
			t.Errorf("server %v: names end at %v", server, got)
		}
		if got := cfg["route"].(map[string]any)["default_domain_resolver"]; got != want {
			t.Errorf("server %v: the default resolver is %v", server, got)
		}
		for _, list := range []string{"endpoints", "outbounds"} {
			for _, o := range cfg[list].([]any) {
				ob := o.(map[string]any)
				if got, ok := ob["domain_resolver"]; ok && got != want {
					t.Errorf("server %v: %v resolves through %v", server, ob["tag"], got)
				}
			}
		}
		if strings.Contains(string(data), systemDNSType) != server {
			t.Errorf("server %v: the config's DNS servers: %v", server, cfg["dns"])
		}
	}
}

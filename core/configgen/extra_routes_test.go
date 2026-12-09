package configgen

import (
	"strings"
	"testing"

	"github.com/ProAnima/nearspan/core/contract"
)

func TestUserRoutesOfEveryTypeAreAcceptedBySingBox(t *testing.T) {
	in := input(t, Windows)
	in.Local.ExtraRoutes = []contract.ExtraRoute{
		{ID: "u-0000000001", Label: "RU whitelist", Link: "vless://11111111-1111-4111-8111-111111111111@203.0.113.5:443?security=reality&type=tcp&sni=ya.ru&pbk=jNXHt1yRo0vDuchQlIP6Z0ZvjT3KtzVI-T4E7RoLJS0&sid=ab&fp=chrome"},
		{ID: "u-0000000002", Label: "CDN ws", Link: "vless://11111111-1111-4111-8111-111111111111@cdn.example.com:443?security=tls&type=ws&path=%2Fws&host=cdn.example.com"},
		{ID: "u-0000000003", Label: "Trojan", Link: "trojan://pass@example.com:443?sni=example.com"},
		{ID: "s-0000000004", Label: "Hy2", Link: "hy2://secret@example.com:8443?sni=example.com&obfs=salamander&obfs-password=xyz", Source: "https://sub.example.com/x"},
		{ID: "u-0000000005", Label: "SS", Link: "ss://YWVzLTI1Ni1nY206cGFzc3dvcmQ@example.com:8388"},
	}
	in.Local.PinnedRoute = "u-0000000001"
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	sel := decode(t, data)["outbounds"].([]any)[0].(map[string]any)
	ids := sel["outbounds"].([]any)
	if len(ids) != 10 || ids[4] != "u-0000000001" || ids[8] != "u-0000000005" || ids[9] != TagDirect {
		t.Fatalf("user routes must follow the server ladder: %v", ids)
	}
	if sel["default"] != "u-0000000001" {
		t.Fatalf("a user route can be pinned: %v", sel["default"])
	}
}

func TestBrokenUserRouteIsRejected(t *testing.T) {
	in := input(t, Windows)
	in.Local.ExtraRoutes = []contract.ExtraRoute{{ID: "u-0000000001", Label: "x", Link: "vmess://nope"}}
	if _, err := Build(in); err == nil {
		t.Fatal("an unsupported link must not reach sing-box")
	}
	in.Local.ExtraRoutes = []contract.ExtraRoute{{ID: "vless-main", Label: "x", Link: "trojan://p@h:443"}}
	if _, err := Build(in); err == nil {
		t.Fatal("a user route must not shadow a server route id")
	}
}

// The newer kinds of own route: AmneziaWG (and WireGuard) configs, VMess,
// TUIC, Hysteria v1, AnyTLS and SOCKS5 all reach a config sing-box accepts.
func TestNewRouteKindsAreAcceptedBySingBox(t *testing.T) {
	const priv, pub = "yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk=", "xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg="
	awgConf := "[Interface]\nPrivateKey = " + priv + "\nAddress = 10.8.1.2/32\nJc = 4\nJmin = 40\nJmax = 70\nS1 = 15\nS2 = 18\nH1 = 1234567\nH2 = 2345678\nH3 = 3456789\nH4 = 4567890\n" +
		"[Peer]\nPublicKey = " + pub + "\nEndpoint = vpn.example.com:51820\nAllowedIPs = 0.0.0.0/0\n"
	wgConf := "[Interface]\nPrivateKey = " + priv + "\nAddress = 10.9.0.2/32\n[Peer]\nPublicKey = " + pub + "\nEndpoint = 203.0.113.9:51820\n"
	in := input(t, Windows)
	in.Local.ExtraRoutes = []contract.ExtraRoute{
		{ID: "u-00000000a1", Label: "AWG", Link: awgConf},
		{ID: "u-00000000a2", Label: "WG", Link: wgConf},
		{ID: "u-00000000a3", Label: "VMess", Link: "vmess://eyJ2IjoiMiIsInBzIjoiVk0iLCJhZGQiOiJ2bS5leGFtcGxlLmNvbSIsInBvcnQiOiI0NDMiLCJpZCI6ImI4MzEzODFkLTYzMjQtNGQ1My1hZDRmLThjZGE0OGIzMDgxMSIsImFpZCI6IjAiLCJuZXQiOiJ3cyIsInBhdGgiOiIvdiIsInRscyI6InRscyJ9"},
		{ID: "u-00000000a4", Label: "TUIC", Link: "tuic://b831381d-6324-4d53-ad4f-8cda48b30811:pass@tu.example.com:8443?sni=tu.example.com"},
		{ID: "u-00000000a5", Label: "Hysteria", Link: "hysteria://hy.example.com:36712?auth=secret&peer=hy.example.com"},
		{ID: "u-00000000a6", Label: "AnyTLS", Link: "anytls://pw@at.example.com:443?sni=at.example.com"},
		{ID: "u-00000000a7", Label: "SOCKS", Link: "socks5://u:p@127.0.0.1:1080"},
		{ID: "u-00000000a8", Label: "Reality, fragmented", Link: "vless://11111111-1111-4111-8111-111111111111@203.0.113.5:443?encryption=none&flow=xtls-rprx-vision&security=reality&sni=ya.ru&tls_record_fragment=true&fp=chrome&pbk=jNXHt1yRo0vDuchQlIP6Z0ZvjT3KtzVI-T4E7RoLJS0&sid=ab&packetEncoding=xudp"},
	}
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
}

// The relay's AmneziaWG route (awg-ingress), exactly as the panel builds it,
// reaches a config sing-box accepts with the client's amneziawg outbound.
func TestRelayAmneziaWGRouteIsAccepted(t *testing.T) {
	in := input(t, Windows)
	in.Server.Routes = append(in.Server.Routes, contract.Route{
		ID: "awg-ingress", Label: "AmneziaWG · через вход",
		Outbound: []byte(`{"type":"amneziawg","server":"198.51.100.20","server_port":51820,
			"address":["10.66.0.7/32"],"private_key":"yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk=",
			"peer_public_key":"xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg=",
			"persistent_keepalive_interval":25,"mtu":1280,
			"amnezia":{"jc":4,"jmin":40,"jmax":70,"s1":15,"s2":18,"h1":"1234567","h2":"2345678","h3":"3456789","h4":"4567890"}}`),
	})
	if err := in.Server.Validate(); err != nil {
		t.Fatalf("the contract accepts the relay's AmneziaWG route: %v", err)
	}
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	if !strings.Contains(string(data), `"type": "amneziawg"`) {
		t.Fatalf("the route reaches the config:\n%s", data)
	}
}

package links

import (
	"bytes"
	"compress/zlib"
	"encoding/base64"
	"encoding/binary"
	"encoding/json"
	"reflect"
	"strings"
	"testing"
)

const (
	testPriv = "yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk="
	testPub  = "xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg="
	testPSK  = "FpCyhws9cxwWoV4xELtfJvjJN+zQVRPISllRWgeopVE="
)

const awgConf = `[Interface]
PrivateKey = ` + testPriv + `
Address = 10.8.1.2/32, fd00::2/128
DNS = 1.1.1.1
MTU = 1280
Jc = 4
Jmin = 40
Jmax = 70
S1 = 0
S2 = 18
H1 = 1234567
H2 = 2345678
H3 = 3456789
H4 = 4567890
I1 = <b 0xc0ff>

[Peer]
PublicKey = ` + testPub + `
PresharedKey = ` + testPSK + `
Endpoint = vpn.example.com:51820
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
`

func TestParseAmneziaWGConf(t *testing.T) {
	r, err := Parse(awgConf)
	if err != nil {
		t.Fatal(err)
	}
	ob := r.Outbound
	if r.Protocol() != "amneziawg" || r.Label != "AmneziaWG · vpn.example.com" {
		t.Fatalf("protocol and label: %s %q", r.Protocol(), r.Label)
	}
	if ob["server"] != "vpn.example.com" || ob["server_port"] != 51820 || ob["mtu"] != 1280 || ob["persistent_keepalive_interval"] != 25 {
		t.Fatalf("peer: %v", ob)
	}
	if !reflect.DeepEqual(ob["address"], []string{"10.8.1.2/32", "fd00::2/128"}) || ob["pre_shared_key"] != testPSK {
		t.Fatalf("interface: %v", ob)
	}
	want := map[string]any{"jc": 4, "jmin": 40, "jmax": 70, "s2": 18, "h1": "1234567", "h2": "2345678", "h3": "3456789", "h4": "4567890", "i1": "<b 0xc0ff>"}
	if !reflect.DeepEqual(ob["amnezia"], want) {
		t.Fatalf("obfuscation:\n got %v\nwant %v", ob["amnezia"], want)
	}
}

func TestPlainWireGuardConfIsAmneziaWGWithoutObfuscation(t *testing.T) {
	conf := "[Interface]\nPrivateKey = " + testPriv + "\nAddress = 10.0.0.2\n[Peer]\nPublicKey = " + testPub + "\nEndpoint = 203.0.113.7:51820\n"
	r, err := Parse(conf)
	if err != nil {
		t.Fatal(err)
	}
	if r.Protocol() != "amneziawg" || r.Outbound["amnezia"] != nil || !strings.HasPrefix(r.Label, "WireGuard") {
		t.Fatalf("plain WireGuard: %v %q", r.Outbound, r.Label)
	}
	if !reflect.DeepEqual(r.Outbound["address"], []string{"10.0.0.2/32"}) {
		t.Fatalf("a bare address becomes a /32: %v", r.Outbound["address"])
	}
}

func TestWireGuardConfErrors(t *testing.T) {
	bad := []string{
		"[Interface]\nPrivateKey = " + testPriv + "\nAddress = 10.0.0.2/32\n[Peer]\nPublicKey = nope\nEndpoint = h:1\n",
		"[Interface]\nPrivateKey = " + testPriv + "\n[Peer]\nPublicKey = " + testPub + "\nEndpoint = h:1\n",
		"[Interface]\nPrivateKey = " + testPriv + "\nAddress = 10.0.0.2/32\n[Peer]\nPublicKey = " + testPub + "\nEndpoint = nohost\n",
		"[Interface]\nPrivateKey = " + testPriv + "\nAddress = 10.0.0.2/32\nJc = many\n[Peer]\nPublicKey = " + testPub + "\nEndpoint = h:1\n",
	}
	for i, conf := range bad {
		if _, err := Parse(conf); err == nil {
			t.Errorf("case %d must be refused", i)
		}
	}
}

func TestParseWireGuardURI(t *testing.T) {
	link := "wireguard://" + strings.ReplaceAll(testPriv, "+", "%2B") + "@203.0.113.7:51820?publickey=" +
		strings.ReplaceAll(testPub, "+", "%2B") + "&address=10.0.0.2%2F32&mtu=1380&jc=3&h1=99#My%20WG"
	r, err := Parse(link)
	if err != nil {
		t.Fatal(err)
	}
	if r.Label != "My WG" || r.Outbound["server_port"] != 51820 || r.Outbound["mtu"] != 1380 {
		t.Fatalf("uri: %v %q", r.Outbound, r.Label)
	}
	if am, _ := r.Outbound["amnezia"].(map[string]any); am["jc"] != 3 || am["h1"] != "99" {
		t.Fatalf("obfuscation from the query: %v", r.Outbound["amnezia"])
	}
}

// amneziaKey builds a key the way the Amnezia apps do: qCompress of the
// server JSON (4-byte big-endian length + zlib), base64url.
func amneziaKey(t *testing.T, doc any) string {
	data, err := json.Marshal(doc)
	if err != nil {
		t.Fatal(err)
	}
	var z bytes.Buffer
	w := zlib.NewWriter(&z)
	_, _ = w.Write(data)
	_ = w.Close()
	out := make([]byte, 4, 4+z.Len())
	binary.BigEndian.PutUint32(out, uint32(len(data)))
	out = append(out, z.Bytes()...)
	return "vpn://" + base64.RawURLEncoding.EncodeToString(out)
}

func TestParseAmneziaKey(t *testing.T) {
	lastConfig, _ := json.Marshal(map[string]any{"config": awgConf, "mtu": "1280"})
	key := amneziaKey(t, map[string]any{
		"containers": []any{map[string]any{
			"container": "amnezia-awg",
			"awg":       map[string]any{"last_config": string(lastConfig), "port": "51820"},
		}},
		"defaultContainer": "amnezia-awg",
		"description":      "Home server",
		"hostName":         "vpn.example.com",
	})
	r, err := Parse(key)
	if err != nil {
		t.Fatal(err)
	}
	if r.Label != "Home server" || r.Protocol() != "amneziawg" || r.Outbound["amnezia"] == nil {
		t.Fatalf("Amnezia key: %q %v", r.Label, r.Outbound)
	}
	xray := amneziaKey(t, map[string]any{"containers": []any{map[string]any{"container": "amnezia-xray", "xray": map[string]any{"last_config": "{}"}}}})
	if _, err := Parse(xray); err == nil || !strings.Contains(err.Error(), "AmneziaWG") {
		t.Fatalf("an XRay-only key says what is supported: %v", err)
	}
}

func TestParseMoreProtocols(t *testing.T) {
	vmessJSON := `{"v":"2","ps":"VM","add":"vm.example.com","port":"443","id":"b831381d-6324-4d53-ad4f-8cda48b30811","aid":"0","scy":"auto","net":"ws","host":"cdn.example.com","path":"/v","tls":"tls","sni":"vm.example.com"}`
	cases := []struct {
		link, protocol, label string
		check                 func(map[string]any) bool
	}{
		{"vmess://" + base64.StdEncoding.EncodeToString([]byte(vmessJSON)), "vmess", "VM", func(ob map[string]any) bool {
			tr, _ := ob["transport"].(map[string]any)
			return tr["type"] == "ws" && tr["path"] == "/v" && ob["tls"] != nil
		}},
		{"tuic://b831381d-6324-4d53-ad4f-8cda48b30811:pass@tu.example.com:8443?congestion_control=cubic&sni=tu.example.com#TU", "tuic", "TU", func(ob map[string]any) bool {
			return ob["congestion_control"] == "cubic" && ob["password"] == "pass"
		}},
		{"hysteria://hy.example.com:36712?auth=secret&upmbps=20&downmbps=80&peer=hy.example.com#HY", "hysteria", "HY", func(ob map[string]any) bool {
			return ob["auth_str"] == "secret" && ob["up_mbps"] == 20 && ob["down_mbps"] == 80
		}},
		{"anytls://pw@at.example.com:443?sni=at.example.com#AT", "anytls", "AT", func(ob map[string]any) bool {
			return ob["password"] == "pw"
		}},
		{"socks5://u:p@127.0.0.1:1080#S5", "socks", "S5", func(ob map[string]any) bool {
			return ob["username"] == "u" && ob["password"] == "p"
		}},
	}
	for _, c := range cases {
		r, err := Parse(c.link)
		if err != nil {
			t.Errorf("%s: %v", c.protocol, err)
			continue
		}
		if r.Protocol() != c.protocol || r.Label != c.label || !c.check(r.Outbound) {
			t.Errorf("%s: %q %v", c.protocol, r.Label, r.Outbound)
		}
	}
}

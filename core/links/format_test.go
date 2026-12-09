package links

import (
	"encoding/json"
	"strings"
	"testing"
)

// normal is an outbound as JSON: what sing-box gets, whatever Go types the
// parser used.
func normal(t *testing.T, ob map[string]any) string {
	t.Helper()
	data, err := json.Marshal(ob)
	if err != nil {
		t.Fatal(err)
	}
	return string(data)
}

// Every kind of link survives being written back: sharing a route gives the
// other device the same route.
func TestFormatRoundTrip(t *testing.T) {
	wgConf := "[Interface]\nPrivateKey = " + wgPriv + "\nAddress = 10.8.1.2/32\nMTU = 1280\nJc = 4\nJmin = 40\nJmax = 70\nS1 = 15\nS2 = 18\n" +
		"H1 = 1234567\nH2 = 2345678\nH3 = 3456789\nH4 = 4567890\n[Peer]\nPublicKey = " + wgPub + "\nPresharedKey = " + wgPriv +
		"\nEndpoint = vpn.example.com:51820\nAllowedIPs = 0.0.0.0/0, ::/0\nPersistentKeepalive = 25\n"
	for name, link := range map[string]string{
		"vless reality":     "vless://" + testUUID + "@203.0.113.5:443?security=reality&type=tcp&sni=ya.ru&pbk=" + testPBK + "&sid=ab&fp=firefox&flow=xtls-rprx-vision#RU%20whitelist",
		"vless ws":          "vless://" + testUUID + "@cdn.example.com:443?security=tls&type=ws&path=%2Fws&host=cdn.example.com&alpn=h2,http/1.1&allowInsecure=1&packetEncoding=packetaddr#CDN",
		"vless grpc":        "vless://" + testUUID + "@example.com:443?security=tls&type=grpc&serviceName=tun&tls_record_fragment=true#g",
		"vless httpupgrade": "vless://" + testUUID + "@example.com:8080?type=httpupgrade&path=%2Fup&host=h.example.com#plain",
		"vless http":        "vless://" + testUUID + "@example.com:443?security=tls&type=http&path=%2Fh2&host=a.example.com,b.example.com#h2",
		"vless ipv6":        "vless://" + testUUID + "@[2001:db8::1]:443?security=tls&sni=example.com#v6",
		"trojan":            "trojan://pa%3Ass%2541%20x@example.com:443?sni=example.com&type=ws&path=%2Ft#Spare",
		"hysteria2":         "hy2://us%3Aer:se%40cret@example.com:8443?sni=example.com&obfs=salamander&obfs-password=xyz&insecure=1&mport=20000-30000,31000#Hy2",
		"hysteria":          "hysteria://hy.example.com:36712?auth=secret&peer=hy.example.com&upmbps=20&downmbps=80&obfsParam=x&insecure=1#Hy1",
		"tuic":              "tuic://" + testUUID + ":pa%3Ass@tu.example.com:8443?sni=tu.example.com&congestion_control=cubic&udp_relay_mode=quic#T",
		"anytls":            "anytls://p%25w@at.example.com:443?sni=at.example.com&insecure=1#A",
		"socks":             "socks5://u:p%40ss@127.0.0.1:1080#S",
		"socks, open":       "socks5://127.0.0.1:1080#S",
		"http proxy":        "http://u:p%40ss@gate.example.net:7000#H",
		"https proxy":       "https://u:p@gate.example.net:8443#HS",
		"ss":                "ss://YWVzLTI1Ni1nY206cGFzc3dvcmQ@example.com:8388#SS",
		"ss plugin":         "ss://YWVzLTI1Ni1nY206cGFzc3dvcmQ@example.com:8388/?plugin=obfs-local%3Bobfs%3Dhttp%3Bobfs-host%3Dexample.org#SS",
		"vmess":             "vmess://eyJ2IjoiMiIsInBzIjoiVk0iLCJhZGQiOiJ2bS5leGFtcGxlLmNvbSIsInBvcnQiOiI0NDMiLCJpZCI6ImI4MzEzODFkLTYzMjQtNGQ1My1hZDRmLThjZGE0OGIzMDgxMSIsImFpZCI6IjAiLCJuZXQiOiJ3cyIsInBhdGgiOiIvdiIsInRscyI6InRscyJ9",
		"wireguard":         wgConf,
	} {
		first, err := Parse(link)
		if err != nil {
			t.Fatalf("%s: %v", name, err)
		}
		written, err := Format(first)
		if err != nil {
			t.Fatalf("%s: %v", name, err)
		}
		second, err := Parse(written)
		if err != nil {
			t.Fatalf("%s: the written link %q does not parse: %v", name, written, err)
		}
		if a, b := normal(t, first.Outbound), normal(t, second.Outbound); a != b {
			t.Fatalf("%s changed through %q:\n%s\n%s", name, written, a, b)
		}
		// A .conf has no place for a name.
		if name != "wireguard" && first.Label != second.Label {
			t.Fatalf("%s: label %q became %q", name, first.Label, second.Label)
		}
		if name != "wireguard" && strings.ContainsAny(written, "\r\n ") {
			t.Fatalf("%s: a link is one line without spaces: %q", name, written)
		}
	}
}

// A route from a config gets a link too; it gives the same server, without
// what links have no words for.
func TestConfigRoutesGetALink(t *testing.T) {
	for _, config := range []string{singBoxConfig, xrayConfig, clashConfig} {
		entries, err := Import(config)
		if err != nil {
			t.Fatal(err)
		}
		for _, e := range entries {
			back, err := Parse(e.Link)
			if err != nil {
				t.Fatalf("%s: link %q: %v", e.Label, e.Link, err)
			}
			for _, key := range []string{"type", "server", "server_port", "uuid", "password", "method", "flow", "private_key", "peer_public_key", "auth_str"} {
				if normal(t, map[string]any{"v": e.Outbound[key]}) != normal(t, map[string]any{"v": back.Outbound[key]}) {
					t.Fatalf("%s: %s is %v in the outbound and %v in its link %q", e.Label, key, e.Outbound[key], back.Outbound[key], e.Link)
				}
			}
			for _, block := range []string{"tls", "transport"} {
				want, _ := e.Outbound[block].(map[string]any)
				got, _ := back.Outbound[block].(map[string]any)
				if (want == nil) != (got == nil) {
					t.Fatalf("%s: %s is %v in the outbound and %v in its link", e.Label, block, want, got)
				}
				for _, key := range []string{"type", "server_name", "path", "service_name"} {
					// Early data goes into a link the way Xray writes it, in the path.
					if p, _ := got[key].(string); key == "path" && want["max_early_data"] != nil {
						got[key], _, _ = strings.Cut(p, "?ed=")
					}
					if want[key] != got[key] {
						t.Fatalf("%s: %s.%s is %v in the outbound and %v in its link", e.Label, block, key, want[key], got[key])
					}
				}
				for _, sub := range []string{"reality", "utls"} {
					if normal(t, map[string]any{"v": want[sub]}) != normal(t, map[string]any{"v": got[sub]}) {
						t.Fatalf("%s: %s.%s is %v in the outbound and %v in its link", e.Label, block, sub, want[sub], got[sub])
					}
				}
			}
			if e.Protocol() != "amneziawg" && back.Label != e.Label {
				t.Fatalf("label %q became %q", e.Label, back.Label)
			}
		}
	}
}

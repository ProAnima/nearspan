package links

import (
	"encoding/base64"
	"encoding/json"
	"errors"
	"reflect"
	"strconv"
	"strings"
	"testing"
)

const (
	testUUID = "11111111-1111-4111-8111-111111111111"
	testPBK  = "jNXHt1yRo0vDuchQlIP6Z0ZvjT3KtzVI-T4E7RoLJS0"
	wgPriv   = "yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk="
	wgPub    = "xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg="
)

// A config as sing-box (and Hiddify) writes it: groups and service
// outbounds around the proxies, dial settings of the machine it came from.
const singBoxConfig = `{
  "log": {"level": "warn"},
  "dns": {"servers": [{"tag": "dns-remote", "address": "tls://1.1.1.1"}]},
  "inbounds": [{"type": "tun", "tag": "tun-in"}],
  "outbounds": [
    {"type": "selector", "tag": "select", "outbounds": ["auto", "Main reality § 0"], "default": "auto"},
    {"type": "urltest", "tag": "auto", "outbounds": ["Main reality § 0"]},
    {"type": "vless", "tag": "Main reality § 0", "server": "203.0.113.5", "server_port": 443,
     "uuid": "` + testUUID + `", "flow": "xtls-rprx-vision", "packet_encoding": "xudp",
     "domain_strategy": "prefer_ipv4", "tcp_fast_open": true, "connect_timeout": "5s",
     "tls": {"enabled": true, "server_name": "ya.ru", "utls": {"enabled": true, "fingerprint": "chrome"},
             "reality": {"enabled": true, "public_key": "` + testPBK + `", "short_id": "ab"}}},
    {"type": "vmess", "tag": "CDN ws", "server": "cdn.example.com", "server_port": 443, "uuid": "` + testUUID + `",
     "security": "auto", "alter_id": 0,
     "tls": {"enabled": true, "server_name": "cdn.example.com", "alpn": ["http/1.1"]},
     "transport": {"type": "ws", "path": "/ws", "headers": {"Host": "cdn.example.com"}, "max_early_data": 2048,
                   "early_data_header_name": "Sec-WebSocket-Protocol"},
     "multiplex": {"enabled": true, "protocol": "h2mux", "max_streams": 8, "padding": true}},
    {"type": "trojan", "tag": "Trojan grpc", "server": "example.com", "server_port": 443, "password": "pa:ss%41",
     "tls": {"enabled": true, "server_name": "example.com", "insecure": true},
     "transport": {"type": "grpc", "service_name": "tun"}},
    {"type": "hysteria2", "tag": "Hy2", "server": "hy.example.com", "server_port": 8443, "password": "secret",
     "server_ports": ["20000:30000"], "hop_interval": "30s", "up_mbps": 50, "down_mbps": 200,
     "obfs": {"type": "salamander", "password": "xyz"},
     "tls": {"enabled": true, "server_name": "hy.example.com", "alpn": ["h3"]}},
    {"type": "hysteria", "tag": "Hy1", "server": "hy1.example.com", "server_port": 36712, "auth_str": "secret",
     "up_mbps": 20, "down_mbps": 80, "obfs": "fuck-gfw",
     "tls": {"enabled": true, "server_name": "hy1.example.com", "alpn": ["hysteria"]}},
    {"type": "tuic", "tag": "TUIC", "server": "tu.example.com", "server_port": 8443, "uuid": "` + testUUID + `",
     "password": "pass", "congestion_control": "bbr", "udp_relay_mode": "native", "zero_rtt_handshake": true,
     "heartbeat": "10s", "tls": {"enabled": true, "server_name": "tu.example.com", "alpn": ["h3"]}},
    {"type": "shadowsocks", "tag": "SS", "server": "ss.example.com", "server_port": 8388,
     "method": "2022-blake3-aes-128-gcm", "password": "8JCsPssfgS8tiRwiMlhARg==", "udp_over_tcp": {"enabled": true, "version": 2}},
    {"type": "anytls", "tag": "AnyTLS", "server": "at.example.com", "server_port": 443, "password": "pw",
     "idle_session_timeout": "30s", "tls": {"enabled": true, "server_name": "at.example.com"}},
    {"type": "socks", "tag": "SOCKS", "server": "127.0.0.1", "server_port": 1080, "version": "5",
     "username": "u", "password": "p"},
    {"type": "wireguard", "tag": "WG old", "server": "203.0.113.9", "server_port": 51820,
     "local_address": ["10.9.0.2/32"], "private_key": "` + wgPriv + `", "peer_public_key": "` + wgPub + `", "mtu": 1280},
    {"type": "direct", "tag": "direct"},
    {"type": "block", "tag": "block"},
    {"type": "dns", "tag": "dns-out"}
  ],
  "endpoints": [
    {"type": "wireguard", "tag": "WG endpoint", "address": ["10.8.1.2/32"], "private_key": "` + wgPriv + `",
     "peers": [{"address": "vpn.example.com", "port": 51820, "public_key": "` + wgPub + `",
                "allowed_ips": ["0.0.0.0/0"], "persistent_keepalive_interval": 25}]}
  ],
  "route": {"final": "select"}
}`

func byLabel(t *testing.T, entries []Entry) map[string]Entry {
	t.Helper()
	out := map[string]Entry{}
	for _, e := range entries {
		if _, dup := out[e.Label]; dup {
			t.Fatalf("label %q twice", e.Label)
		}
		out[e.Label] = e
	}
	return out
}

func TestImportSingBoxConfig(t *testing.T) {
	entries, err := Import(singBoxConfig)
	if err != nil {
		t.Fatal(err)
	}
	got := byLabel(t, entries)
	want := map[string]string{
		"Main reality": "vless", "CDN ws": "vmess", "Trojan grpc": "trojan", "Hy2": "hysteria2", "Hy1": "hysteria",
		"TUIC": "tuic", "SS": "shadowsocks", "AnyTLS": "anytls", "SOCKS": "socks", "WG old": "amneziawg",
		"WG endpoint": "amneziawg",
	}
	if len(got) != len(want) {
		t.Fatalf("got %d routes, want %d: %v", len(got), len(want), entries)
	}
	for label, typ := range want {
		e, ok := got[label]
		if !ok || e.Protocol() != typ || !e.Config || e.Link == "" {
			t.Fatalf("%s: %+v", label, e)
		}
		if _, tagged := e.Outbound["tag"]; tagged {
			t.Fatalf("%s: the tag must not be kept (the app names its routes)", label)
		}
	}
	vless := got["Main reality"].Outbound
	for _, dropped := range []string{"domain_strategy", "tcp_fast_open", "connect_timeout"} {
		if _, ok := vless[dropped]; ok {
			t.Fatalf("%s is the other machine's dial setting and must not be kept", dropped)
		}
	}
	if vless["flow"] != "xtls-rprx-vision" || vless["packet_encoding"] != "xudp" ||
		vless["tls"].(map[string]any)["reality"].(map[string]any)["public_key"] != testPBK {
		t.Fatalf("vless: %v", vless)
	}
	ws := got["CDN ws"].Outbound
	if ws["transport"].(map[string]any)["max_early_data"] != 2048 || ws["multiplex"].(map[string]any)["protocol"] != "h2mux" {
		t.Fatalf("what a link cannot say must survive in the outbound: %v", ws)
	}
	if hy2 := got["Hy2"].Outbound; !reflect.DeepEqual(hy2["server_ports"], []string{"20000:30000"}) || hy2["up_mbps"] != 50 {
		t.Fatalf("hysteria2: %v", hy2)
	}
	if uot := got["SS"].Outbound["udp_over_tcp"]; !reflect.DeepEqual(uot, map[string]any{"enabled": true, "version": 2}) {
		t.Fatalf("udp_over_tcp: %v", uot)
	}
	wg := got["WG endpoint"].Outbound
	if wg["server"] != "vpn.example.com" || wg["server_port"] != 51820 || wg["peer_public_key"] != wgPub ||
		wg["persistent_keepalive_interval"] != 25 {
		t.Fatalf("wireguard endpoint: %v", wg)
	}
	if old := got["WG old"].Outbound; old["server"] != "203.0.113.9" || old["mtu"] != 1280 {
		t.Fatalf("wireguard outbound: %v", old)
	}
}

// What is stored is read back from JSON and checked again: that must give
// the same outbound, or a stored route would differ from the one added.
func TestSanitizeIsStableThroughStorage(t *testing.T) {
	entries, err := Import(singBoxConfig)
	if err != nil {
		t.Fatal(err)
	}
	for _, e := range entries {
		first, _ := json.Marshal(e.Outbound)
		var stored map[string]any
		if err := json.Unmarshal(first, &stored); err != nil {
			t.Fatal(err)
		}
		again, err := Sanitize(stored)
		if err != nil {
			t.Fatalf("%s: %v", e.Label, err)
		}
		if second, _ := json.Marshal(again); string(first) != string(second) {
			t.Fatalf("%s changed:\n%s\n%s", e.Label, first, second)
		}
	}
}

func TestImportRefusesUnsafeFields(t *testing.T) {
	base := `"server": "203.0.113.5", "server_port": 443, "uuid": "` + testUUID + `"`
	for name, outbound := range map[string]string{
		"detour":             `{"type": "vless", "tag": "x", ` + base + `, "detour": "warp"}`,
		"bind_interface":     `{"type": "vless", "tag": "x", ` + base + `, "bind_interface": "eth0"}`,
		"inet4_bind_address": `{"type": "vless", "tag": "x", ` + base + `, "inet4_bind_address": "10.0.0.2"}`,
		"inet6_bind_address": `{"type": "vless", "tag": "x", ` + base + `, "inet6_bind_address": "fd00::2"}`,
		"routing_mark":       `{"type": "vless", "tag": "x", ` + base + `, "routing_mark": 255}`,
		"netns":              `{"type": "vless", "tag": "x", ` + base + `, "netns": "vpn"}`,
		"protect_path":       `{"type": "vless", "tag": "x", ` + base + `, "protect_path": "/run/protect"}`,
		"certificate_path":   `{"type": "vless", "tag": "x", ` + base + `, "tls": {"enabled": true, "certificate_path": "C:\\ca.pem"}}`,
		"client_key_path":    `{"type": "vless", "tag": "x", ` + base + `, "tls": {"enabled": true, "client_key_path": "/etc/key.pem"}}`,
		"config_path":        `{"type": "vless", "tag": "x", ` + base + `, "tls": {"enabled": true, "ech": {"enabled": true, "config_path": "/etc/ech"}}}`,
		"wireguard detour": `{"type": "wireguard", "tag": "x", "address": ["10.8.1.2/32"], "private_key": "` + wgPriv + `", "detour": "warp",
			"peers": [{"address": "vpn.example.com", "port": 51820, "public_key": "` + wgPub + `"}]}`,
		"wireguard system": `{"type": "wireguard", "tag": "x", "system": true, "address": ["10.8.1.2/32"], "private_key": "` + wgPriv + `",
			"peers": [{"address": "vpn.example.com", "port": 51820, "public_key": "` + wgPub + `"}]}`,
	} {
		_, err := Import(`{"outbounds": [` + outbound + `]}`)
		var inv *InvalidError
		if !errors.As(err, &inv) {
			t.Fatalf("%s: a config must not set it, got %v", name, err)
		}
	}
	// An empty value sets nothing, and one bad outbound does not take the
	// rest of the config with it.
	entries, err := Import(`{"outbounds": [
		{"type": "vless", "tag": "ok", ` + base + `, "detour": "", "bind_interface": ""},
		{"type": "vless", "tag": "chained", ` + base + `, "detour": "ok"}]}`)
	if err != nil || len(entries) != 1 || entries[0].Label != "ok" {
		t.Fatalf("%v %v", entries, err)
	}
}

func TestImportRefusesBrokenOutbounds(t *testing.T) {
	for name, outbound := range map[string]string{
		"no server":        `{"type": "vless", "server_port": 443, "uuid": "` + testUUID + `"}`,
		"no port":          `{"type": "vless", "server": "example.com", "uuid": "` + testUUID + `"}`,
		"port range":       `{"type": "vless", "server": "example.com", "server_port": 70000, "uuid": "` + testUUID + `"}`,
		"no uuid":          `{"type": "vless", "server": "example.com", "server_port": 443}`,
		"wrong type":       `{"type": "vless", "server": "example.com", "server_port": "443", "uuid": 5}`,
		"bad transport":    `{"type": "vless", "server": "example.com", "server_port": 443, "uuid": "` + testUUID + `", "transport": {"type": "xhttp"}}`,
		"bad fingerprint":  `{"type": "vless", "server": "example.com", "server_port": 443, "uuid": "` + testUUID + `", "tls": {"enabled": true, "utls": {"enabled": true, "fingerprint": "netscape"}}}`,
		"trojan, no tls":   `{"type": "trojan", "server": "example.com", "server_port": 443, "password": "p"}`,
		"old ss cipher":    `{"type": "shadowsocks", "server": "example.com", "server_port": 443, "method": "rc4-md5", "password": "p"}`,
		"wireguard key":    `{"type": "wireguard", "server": "example.com", "server_port": 51820, "local_address": ["10.0.0.2/32"], "private_key": "nope", "peer_public_key": "` + wgPub + `"}`,
		"wireguard inject": `{"type": "wireguard", "server": "example.com", "server_port": 51820, "local_address": ["10.0.0.2/32"], "private_key": "` + wgPriv + `\nMTU = 9000", "peer_public_key": "` + wgPub + `"}`,
		"header injection": `{"type": "vless", "server": "example.com", "server_port": 443, "uuid": "` + testUUID + `", "transport": {"type": "ws", "headers": {"Host": "a\r\nX-Evil: 1"}}}`,
	} {
		_, err := Import(`{"outbounds": [` + outbound + `]}`)
		var inv *InvalidError
		if !errors.As(err, &inv) {
			t.Fatalf("%s: got %v", name, err)
		}
	}
}

// As v2rayN and Xray write them.
const xrayConfig = `{
  "remarks": "ignored: three proxies here",
  "outbounds": [
    {"tag": "reality", "protocol": "vless",
     "settings": {"vnext": [{"address": "203.0.113.5", "port": 443,
                             "users": [{"id": "` + testUUID + `", "encryption": "none", "flow": "xtls-rprx-vision"}]}]},
     "streamSettings": {"network": "tcp", "security": "reality",
                        "realitySettings": {"serverName": "ya.ru", "publicKey": "` + testPBK + `", "shortId": "ab", "fingerprint": "firefox"},
                        "sockopt": {"tcpFastOpen": true}},
     "mux": {"enabled": false}},
    {"tag": "ws", "protocol": "vmess",
     "settings": {"vnext": [{"address": "cdn.example.com", "port": 443,
                             "users": [{"id": "` + testUUID + `", "alterId": 0, "security": "auto"}]}]},
     "streamSettings": {"network": "ws", "security": "tls",
                        "tlsSettings": {"serverName": "cdn.example.com", "allowInsecure": false, "alpn": ["http/1.1"], "fingerprint": "chrome"},
                        "wsSettings": {"path": "/ws?ed=2048", "headers": {"Host": "cdn.example.com"}}}},
    {"tag": "grpc", "protocol": "trojan",
     "settings": {"servers": [{"address": "example.com", "port": 443, "password": "pass"}]},
     "streamSettings": {"network": "grpc", "security": "tls", "tlsSettings": {"serverName": "example.com"},
                        "grpcSettings": {"serviceName": "tun"}}},
    {"tag": "ss", "protocol": "shadowsocks",
     "settings": {"servers": [{"address": "ss.example.com", "port": 8388, "method": "aes-256-gcm", "password": "password"}]}},
    {"tag": "flat", "protocol": "vless",
     "settings": {"address": "flat.example.com", "port": "8443", "id": "` + testUUID + `", "encryption": "none"},
     "streamSettings": {"network": "httpupgrade", "security": "tls", "httpupgradeSettings": {"path": "/up", "host": "flat.example.com"}}},
    {"tag": "direct", "protocol": "freedom", "settings": {}},
    {"tag": "block", "protocol": "blackhole"},
    {"tag": "dns-out", "protocol": "dns"}
  ],
  "routing": {"rules": []}
}`

func TestImportXrayConfig(t *testing.T) {
	entries, err := Import(xrayConfig)
	if err != nil {
		t.Fatal(err)
	}
	got := byLabel(t, entries)
	if len(got) != 5 {
		t.Fatalf("got %d routes: %v", len(got), entries)
	}
	reality := got["reality"].Outbound
	tls := reality["tls"].(map[string]any)
	if reality["type"] != "vless" || reality["server"] != "203.0.113.5" || reality["server_port"] != 443 ||
		reality["uuid"] != testUUID || reality["flow"] != "xtls-rprx-vision" || tls["server_name"] != "ya.ru" ||
		tls["reality"].(map[string]any)["short_id"] != "ab" || tls["utls"].(map[string]any)["fingerprint"] != "firefox" {
		t.Fatalf("vless reality: %v", reality)
	}
	ws := got["ws"].Outbound
	tr := ws["transport"].(map[string]any)
	if ws["type"] != "vmess" || ws["security"] != "auto" || tr["type"] != "ws" || tr["path"] != "/ws" ||
		tr["max_early_data"] != 2048 || tr["early_data_header_name"] != "Sec-WebSocket-Protocol" ||
		!reflect.DeepEqual(tr["headers"], map[string]any{"Host": []string{"cdn.example.com"}}) ||
		!reflect.DeepEqual(ws["tls"].(map[string]any)["alpn"], []string{"http/1.1"}) {
		t.Fatalf("vmess ws: %v", ws)
	}
	grpc := got["grpc"].Outbound
	if grpc["type"] != "trojan" || grpc["password"] != "pass" || grpc["transport"].(map[string]any)["service_name"] != "tun" {
		t.Fatalf("trojan grpc: %v", grpc)
	}
	if ss := got["ss"].Outbound; ss["type"] != "shadowsocks" || ss["method"] != "aes-256-gcm" || ss["server_port"] != 8388 {
		t.Fatalf("shadowsocks: %v", ss)
	}
	flat := got["flat"].Outbound
	if flat["server"] != "flat.example.com" || flat["server_port"] != 8443 || flat["transport"].(map[string]any)["host"] != "flat.example.com" {
		t.Fatalf("flat settings: %v", flat)
	}

	// v2rayN: one config per server, named in "remarks"; several come as a list.
	one := func(remarks, address string) string {
		return `{"remarks": "` + remarks + `", "outbounds": [
			{"tag": "proxy", "protocol": "trojan", "settings": {"servers": [{"address": "` + address + `", "port": 443, "password": "p"}]},
			 "streamSettings": {"network": "tcp", "security": "tls"}},
			{"tag": "direct", "protocol": "freedom"}]}`
	}
	entries, err = Import("[" + one("Amsterdam", "ams.example.com") + "," + one("Berlin", "ber.example.com") + "]")
	if err != nil || len(entries) != 2 || entries[0].Label != "Amsterdam" || entries[1].Label != "Berlin" ||
		entries[1].Outbound["tls"].(map[string]any)["server_name"] != "ber.example.com" {
		t.Fatalf("%v %v", entries, err)
	}
}

func TestImportXrayRefusals(t *testing.T) {
	vless := func(extra, stream string) string {
		return `{"outbounds": [{"tag": "x", "protocol": "vless"` + extra + `,
			"settings": {"vnext": [{"address": "example.com", "port": 443, "users": [{"id": "` + testUUID + `", "encryption": "none"}]}]},
			"streamSettings": {"network": "tcp", "security": "tls"` + stream + `}}]}`
	}
	for name, config := range map[string]string{
		"proxySettings": vless(`, "proxySettings": {"tag": "warp"}`, ""),
		"sendThrough":   vless(`, "sendThrough": "192.168.1.5"`, ""),
		"dialerProxy":   vless("", `, "sockopt": {"dialerProxy": "warp"}`),
		"interface":     vless("", `, "sockopt": {"interface": "eth0"}`),
		"mark":          vless("", `, "sockopt": {"mark": 255}`),
		"xhttp": `{"outbounds": [{"protocol": "vless",
			"settings": {"vnext": [{"address": "example.com", "port": 443, "users": [{"id": "` + testUUID + `"}]}]},
			"streamSettings": {"network": "xhttp", "security": "tls"}}]}`,
		"encryption": `{"outbounds": [{"protocol": "vless",
			"settings": {"vnext": [{"address": "example.com", "port": 443, "users": [{"id": "` + testUUID + `", "encryption": "mlkem768x25519plus.native.0rtt.x"}]}]}}]}`,
		"reality, no key": `{"outbounds": [{"protocol": "vless",
			"settings": {"vnext": [{"address": "example.com", "port": 443, "users": [{"id": "` + testUUID + `"}]}]},
			"streamSettings": {"network": "tcp", "security": "reality", "realitySettings": {"serverName": "ya.ru"}}}]}`,
	} {
		_, err := Import(config)
		var inv *InvalidError
		if !errors.As(err, &inv) {
			t.Fatalf("%s: got %v", name, err)
		}
	}
	// A config with nothing but service outbounds, or an unknown protocol.
	for _, config := range []string{
		`{"outbounds": [{"protocol": "freedom"}, {"protocol": "blackhole"}]}`,
		`{"outbounds": [{"protocol": "http", "settings": {"servers": [{"address": "example.com", "port": 3128}]}}]}`,
	} {
		if _, err := Import(config); !errors.Is(err, ErrUnsupported) {
			t.Fatalf("%s: got %v", config, err)
		}
	}
}

const clashConfig = `
mixed-port: 7890
mode: rule
proxies:
  - name: "SS"
    type: ss
    server: ss.example.com
    port: 8388
    cipher: aes-256-gcm
    password: "password"
    udp: true
  - {name: VMess ws, type: vmess, server: cdn.example.com, port: 443, uuid: ` + testUUID + `, alterId: 0, cipher: auto, tls: true, servername: cdn.example.com, network: ws, ws-opts: {path: /ws, headers: {Host: cdn.example.com}, max-early-data: 2048, early-data-header-name: Sec-WebSocket-Protocol}}
  - name: Reality
    type: vless
    server: 203.0.113.5
    port: 443
    uuid: ` + testUUID + `
    network: tcp
    tls: true
    udp: true
    flow: xtls-rprx-vision
    servername: ya.ru
    reality-opts:
      public-key: ` + testPBK + `
      short-id: ab
    client-fingerprint: chrome
  - name: Trojan grpc
    type: trojan
    server: example.com
    port: 443
    password: 12345678
    sni: example.com
    skip-cert-verify: true
    network: grpc
    grpc-opts:
      grpc-service-name: tun
  - name: Hy2
    type: hysteria2
    server: hy.example.com
    port: 8443
    ports: 20000-30000
    password: secret
    up: "30 Mbps"
    down: 200
    obfs: salamander
    obfs-password: xyz
    sni: hy.example.com
  - name: TUIC
    type: tuic
    server: tu.example.com
    port: 8443
    uuid: ` + testUUID + `
    password: pass
    alpn: [h3]
    reduce-rtt: true
    udp-relay-mode: native
    congestion-controller: bbr
  - name: WG
    type: wireguard
    server: vpn.example.com
    port: 51820
    ip: 10.8.1.2
    private-key: ` + wgPriv + `
    public-key: ` + wgPub + `
    mtu: 1280
    amnezia-wg-option: {jc: 4, jmin: 40, jmax: 70, s1: 15, s2: 18, h1: 1234567, h2: 2345678, h3: 3456789, h4: 4567890}
  - {name: SOCKS, type: socks5, server: 127.0.0.1, port: 1080, username: u, password: p}
  - {name: AnyTLS, type: anytls, server: at.example.com, port: 443, password: pw, client-fingerprint: chrome}
  - {name: Plain HTTP, type: http, server: 127.0.0.1, port: 3128}
  - {name: Chained, type: trojan, server: example.org, port: 443, password: p, dialer-proxy: SS}
proxy-groups:
  - {name: PROXY, type: select, proxies: [SS, Reality]}
rules:
  - MATCH,PROXY
`

func TestImportClashConfig(t *testing.T) {
	entries, err := Import(clashConfig)
	if err != nil {
		t.Fatal(err)
	}
	got := byLabel(t, entries)
	if len(got) != 9 {
		t.Fatalf("got %d routes (the http proxy and the chained one must be left out): %v", len(got), entries)
	}
	if ss := got["SS"].Outbound; ss["type"] != "shadowsocks" || ss["method"] != "aes-256-gcm" || ss["password"] != "password" {
		t.Fatalf("ss: %v", ss)
	}
	vmess := got["VMess ws"].Outbound
	if tr := vmess["transport"].(map[string]any); vmess["uuid"] != testUUID || tr["path"] != "/ws" || tr["max_early_data"] != 2048 ||
		vmess["tls"].(map[string]any)["server_name"] != "cdn.example.com" {
		t.Fatalf("vmess: %v", vmess)
	}
	reality := got["Reality"].Outbound
	if tls := reality["tls"].(map[string]any); reality["flow"] != "xtls-rprx-vision" || tls["server_name"] != "ya.ru" ||
		tls["reality"].(map[string]any)["public_key"] != testPBK || tls["utls"].(map[string]any)["fingerprint"] != "chrome" {
		t.Fatalf("vless reality: %v", reality)
	}
	trojan := got["Trojan grpc"].Outbound
	if trojan["password"] != "12345678" || trojan["tls"].(map[string]any)["insecure"] != true ||
		trojan["transport"].(map[string]any)["service_name"] != "tun" {
		t.Fatalf("trojan (a numeric password is still a password): %v", trojan)
	}
	hy2 := got["Hy2"].Outbound
	if !reflect.DeepEqual(hy2["server_ports"], []string{"20000:30000"}) || hy2["up_mbps"] != 30 || hy2["down_mbps"] != 200 ||
		hy2["obfs"].(map[string]any)["password"] != "xyz" {
		t.Fatalf("hysteria2: %v", hy2)
	}
	if tuic := got["TUIC"].Outbound; tuic["zero_rtt_handshake"] != true || tuic["congestion_control"] != "bbr" {
		t.Fatalf("tuic: %v", tuic)
	}
	wg := got["WG"].Outbound
	if a := wg["amnezia"].(map[string]any); wg["type"] != "amneziawg" || wg["server_port"] != 51820 || a["jc"] != 4 || a["h1"] != "1234567" ||
		!reflect.DeepEqual(wg["address"], []string{"10.8.1.2/32"}) {
		t.Fatalf("wireguard: %v", wg)
	}
	if socks := got["SOCKS"].Outbound; socks["username"] != "u" || socks["version"] != "5" {
		t.Fatalf("socks: %v", socks)
	}

	_, err = Import("proxies:\n  - {name: Chained, type: trojan, server: example.org, port: 443, password: p, dialer-proxy: SS}\n")
	var inv *InvalidError
	if !errors.As(err, &inv) || !strings.Contains(err.Error(), "dialer-proxy") {
		t.Fatalf("a chained proxy must be refused by name: %v", err)
	}
	for _, key := range []string{"interface-name: eth0", "routing-mark: 255"} {
		if _, err := Import("proxies:\n  - {name: X, type: trojan, server: example.org, port: 443, password: p, " + key + "}\n"); !errors.As(err, &inv) {
			t.Fatalf("%s: %v", key, err)
		}
	}
	if _, err := Import("proxies:\n  - {name: X, type: snell, server: example.org, port: 443}\n"); !errors.Is(err, ErrUnsupported) {
		t.Fatalf("an unknown proxy type: %v", err)
	}
}

// A subscription returns any of the formats, as is or in base64.
func TestSubscriptionBodyInEveryFormat(t *testing.T) {
	b64 := func(s string) string { return base64.StdEncoding.EncodeToString([]byte(s)) }
	linksBody := "vless://" + testUUID + "@203.0.113.5:443?security=reality&sni=ya.ru&pbk=" + testPBK + "#One\n" +
		"trojan://pass@example.com:443?sni=example.com#Two\n# a comment\n"
	for name, c := range map[string]struct {
		body string
		want int
	}{
		"links":           {linksBody, 2},
		"links, base64":   {b64(linksBody), 2},
		"sing-box":        {singBoxConfig, 11},
		"sing-box base64": {b64(singBoxConfig), 11},
		"xray":            {xrayConfig, 5},
		"xray, with BOM":  {string(rune(0xFEFF)) + xrayConfig, 5},
		"clash":           {clashConfig, 9},
		"clash, base64":   {base64.RawURLEncoding.EncodeToString([]byte(clashConfig)), 9},
	} {
		routes, err := ParseSubscription([]byte(c.body))
		if err != nil || len(routes) != c.want {
			t.Fatalf("%s: %d routes, %v", name, len(routes), err)
		}
	}
	var many strings.Builder
	many.WriteString("proxies:\n")
	for i := 0; i < 40; i++ {
		many.WriteString("  - {name: n" + strconv.Itoa(i) + ", type: trojan, server: example.org, port: 443, password: p}\n")
	}
	if routes, err := ParseSubscription([]byte(many.String())); err != nil || len(routes) != 32 {
		t.Fatalf("a subscription gives at most 32 routes: %d, %v", len(routes), err)
	}
}

func TestImportEmptyAndGarbage(t *testing.T) {
	// Nothing here is a route at all.
	for _, input := range []string{
		"", "   \n\t ", "hello", "just some text\nover two lines", "foo://bar", "{}", "[]", `{"outbounds": []}`,
		`{"outbounds": [{"type": "direct", "tag": "direct"}]}`, `{"outbounds": [{"type": "ssh", "server": "example.com"}]}`,
		`[1, 2, "three"]`, `{"inbounds": [{"type": "tun"}]}`, "proxies: []", "proxies:\n", "aGVsbG8gd29ybGQ=",
		string([]byte{0xff, 0xfe, 0x00, 0x01}),
	} {
		if entries, err := Import(input); !errors.Is(err, ErrUnsupported) || len(entries) != 0 {
			t.Fatalf("%q: %v %v", input, entries, err)
		}
	}
	// These look like a config or a link, but are broken.
	for _, input := range []string{
		`{"outbounds": [`, `{oops}`, "proxies:\n  - {name: [unclosed\n", "vmess://not-base64!", "vless://203.0.113.5:443",
	} {
		_, err := Import(input)
		if err == nil || errors.Is(err, ErrUnsupported) {
			t.Fatalf("%q: %v", input, err)
		}
	}
	// A line that is not a link does not hide the routes next to it.
	entries, err := Import("garbage\ntrojan://pass@example.com:443#Ok\nvmess://broken")
	if err != nil || len(entries) != 1 || entries[0].Label != "Ok" || entries[0].Config {
		t.Fatalf("%v %v", entries, err)
	}
}

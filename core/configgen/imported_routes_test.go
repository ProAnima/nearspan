package configgen

import (
	"encoding/json"
	"fmt"
	"strings"
	"testing"

	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/internal/publicdns"
	"github.com/ProAnima/nearspan/core/links"
)

// Every field the import whitelist lets through, on every kind of route:
// sing-box must build a config from what links.Sanitize leaves, or a route
// taken from another app's config could stop the VPN from starting.
const importedConfig = `{"outbounds": [
  {"type": "vless", "tag": "vless reality", "server": "203.0.113.5", "server_port": 443,
   "uuid": "11111111-1111-4111-8111-111111111111", "flow": "xtls-rprx-vision", "network": "tcp", "packet_encoding": "xudp",
   "tls": {"enabled": true, "server_name": "ya.ru", "alpn": ["h2"], "min_version": "1.2", "max_version": "1.3",
           "record_fragment": true, "fragment": true, "fragment_fallback_delay": "500ms",
           "utls": {"enabled": true, "fingerprint": "chrome"},
           "reality": {"enabled": true, "public_key": "jNXHt1yRo0vDuchQlIP6Z0ZvjT3KtzVI-T4E7RoLJS0", "short_id": "ab"}}},
  {"type": "vless", "tag": "vless ws", "server": "cdn.example.com", "server_port": 443,
   "uuid": "11111111-1111-4111-8111-111111111111",
   "tls": {"enabled": true, "server_name": "cdn.example.com", "insecure": true, "disable_sni": false,
           "cipher_suites": ["TLS_ECDHE_RSA_WITH_AES_128_GCM_SHA256"]},
   "transport": {"type": "ws", "path": "/ws", "headers": {"Host": "cdn.example.com", "User-Agent": ["a", "b"]},
                 "max_early_data": 2048, "early_data_header_name": "Sec-WebSocket-Protocol"},
   "multiplex": {"enabled": true, "protocol": "h2mux", "max_connections": 4, "min_streams": 2, "padding": true,
                 "brutal": {"enabled": true, "up_mbps": 50, "down_mbps": 100}}},
  {"type": "vmess", "tag": "vmess grpc", "server": "vm.example.com", "server_port": 443,
   "uuid": "11111111-1111-4111-8111-111111111111", "security": "aes-128-gcm", "alter_id": 0, "global_padding": true,
   "authenticated_length": true, "packet_encoding": "packetaddr", "tls": {"enabled": true},
   "transport": {"type": "grpc", "service_name": "tun", "idle_timeout": "15s", "ping_timeout": "15s", "permit_without_stream": true}},
  {"type": "vmess", "tag": "vmess http", "server": "vm.example.com", "server_port": 80,
   "uuid": "11111111-1111-4111-8111-111111111111",
   "transport": {"type": "http", "host": ["a.example.com", "b.example.com"], "path": "/h", "method": "PUT",
                 "headers": {"Accept-Language": "en-US"}, "idle_timeout": "15s", "ping_timeout": "15s"}},
  {"type": "trojan", "tag": "trojan httpupgrade", "server": "example.com", "server_port": 443, "password": "pass",
   "tls": {"enabled": true, "server_name": "example.com"},
   "transport": {"type": "httpupgrade", "host": "example.com", "path": "/up", "headers": {"Accept-Language": "en-US"}}},
  {"type": "shadowsocks", "tag": "ss", "server": "ss.example.com", "server_port": 8388, "method": "2022-blake3-aes-128-gcm",
   "password": "8JCsPssfgS8tiRwiMlhARg==", "network": "tcp", "udp_over_tcp": {"enabled": true, "version": 2}},
  {"type": "shadowsocks", "tag": "ss plugin", "server": "ss.example.com", "server_port": 8389, "method": "aes-256-gcm",
   "password": "password", "plugin": "obfs-local", "plugin_opts": "obfs=http;obfs-host=example.org",
   "multiplex": {"enabled": true, "protocol": "smux", "max_streams": 8}},
  {"type": "hysteria2", "tag": "hy2", "server": "hy.example.com", "server_port": 8443, "password": "secret",
   "server_ports": ["20000:30000"], "hop_interval": "30s", "hop_interval_max": "60s", "up_mbps": 50, "down_mbps": 200,
   "bbr_profile": "standard", "obfs": {"type": "salamander", "password": "xyz"}, "network": "udp",
   "tls": {"enabled": true, "server_name": "hy.example.com", "alpn": ["h3"]}},
  {"type": "hysteria", "tag": "hy1", "server": "hy1.example.com", "server_port": 36712, "auth_str": "secret",
   "obfs": "x", "recv_window_conn": 15728640, "recv_window": 67108864, "disable_mtu_discovery": true,
   "tls": {"enabled": true, "server_name": "hy1.example.com", "alpn": ["hysteria"]}},
  {"type": "tuic", "tag": "tuic", "server": "tu.example.com", "server_port": 8443,
   "uuid": "11111111-1111-4111-8111-111111111111", "password": "pass", "congestion_control": "cubic",
   "udp_relay_mode": "quic", "zero_rtt_handshake": true, "heartbeat": "10s",
   "tls": {"enabled": true, "server_name": "tu.example.com", "alpn": ["h3"]}},
  {"type": "anytls", "tag": "anytls", "server": "at.example.com", "server_port": 443, "password": "pw",
   "idle_session_check_interval": "30s", "idle_session_timeout": "30s", "min_idle_session": 2,
   "tls": {"enabled": true, "server_name": "at.example.com", "utls": {"enabled": true, "fingerprint": "firefox"}}},
  {"type": "socks", "tag": "socks", "server": "127.0.0.1", "server_port": 1080, "version": "5", "username": "u",
   "password": "p", "udp_over_tcp": true},
  {"type": "wireguard", "tag": "wg", "server": "203.0.113.9", "server_port": 51820, "local_address": ["10.9.0.2/32"],
   "private_key": "yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk=", "peer_public_key": "xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg=",
   "pre_shared_key": "yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk=", "mtu": 1280}
 ],
 "endpoints": [
  {"type": "wireguard", "tag": "wg endpoint", "address": ["10.8.1.2/32", "fd00::2/128"],
   "private_key": "yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk=",
   "peers": [{"address": "vpn.example.com", "port": 51820, "public_key": "xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg=",
              "allowed_ips": ["0.0.0.0/0", "::/0"], "persistent_keepalive_interval": 25}]}
 ]}`

func TestImportedRoutesAreAcceptedBySingBox(t *testing.T) {
	entries, err := links.Import(importedConfig)
	if err != nil {
		t.Fatal(err)
	}
	if len(entries) != 14 {
		t.Fatalf("got %d routes", len(entries))
	}
	in := input(t, Windows)
	for i, e := range entries {
		data, err := json.Marshal(e.Outbound)
		if err != nil {
			t.Fatal(err)
		}
		in.Local.ExtraRoutes = append(in.Local.ExtraRoutes, contract.ExtraRoute{
			ID: fmt.Sprintf("u-%010x", i+1), Label: e.Label, Link: e.Link, Outbound: data,
		})
	}
	if err := in.Local.Validate(in.Server); err != nil {
		t.Fatal(err)
	}
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	for _, want := range []string{`"multiplex"`, `"max_early_data": 2048`, `"hop_interval": "30s"`, `"plugin": "obfs-local"`} {
		if !strings.Contains(string(data), want) {
			t.Fatalf("%s must reach the config (the outbound is used, not its link)", want)
		}
	}

	// Own routes that open with an HTTP request resolve their server through
	// the server that refuses local answers; the others, and the relay's,
	// through the plain one.
	if publicDNSType != publicdns.Type {
		t.Fatalf("the config names the DNS server type %q, the engine registers %q", publicDNSType, publicdns.Type)
	}
	cfg := decode(t, data)
	guarded := map[string]bool{}
	for _, o := range cfg["outbounds"].([]any) {
		ob := o.(map[string]any)
		tag, _ := ob["tag"].(string)
		if ob["domain_resolver"] == TagDNSOwn {
			guarded[tag] = true
		}
	}
	for i, e := range entries {
		id := fmt.Sprintf("u-%010x", i+1)
		if want := links.HTTPLike(e.Outbound) != ""; guarded[id] != want {
			t.Fatalf("%s (%s): resolves through %s = %v, want %v", e.Label, id, TagDNSOwn, guarded[id], want)
		}
	}
	if len(guarded) != 5 || guarded["vless-main"] {
		t.Fatalf("guarded routes: %v", guarded)
	}
	if !strings.Contains(string(data), `"type": "`+publicdns.Type+`"`) {
		t.Fatal("the config must have the server the guarded routes name")
	}

	// The links written for them are routes sing-box accepts too: that is
	// what a version before the outbound field reads, and what is shared.
	for i := range in.Local.ExtraRoutes {
		in.Local.ExtraRoutes[i].Outbound = nil
	}
	data, err = Build(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
}

// A stored outbound is not trusted: whatever wrote the settings file, a
// forbidden field in it never reaches sing-box.
func TestStoredOutboundIsCheckedAgain(t *testing.T) {
	in := input(t, Windows)
	in.Local.ExtraRoutes = []contract.ExtraRoute{{
		ID: "u-0000000001", Label: "x", Link: "trojan://p@example.com:443",
		Outbound: []byte(`{"type": "trojan", "server": "example.com", "server_port": 443, "password": "p",
			"tls": {"enabled": true}, "detour": "direct"}`),
	}}
	if err := in.Local.Validate(in.Server); err == nil {
		t.Fatal("settings with a detour in a stored outbound must not validate")
	}
	if _, err := Build(in); err == nil {
		t.Fatal("a detour in a stored outbound must not reach sing-box")
	}
	in.Local.ExtraRoutes[0].Outbound = []byte(`{"type": "trojan", "server": "example.com", "server_port": 443,
		"password": "p", "tls": {"enabled": true}, "domain_resolver": "evil", "tag": "proxy"}`)
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	cfg := string(data)
	if strings.Contains(cfg, "evil") || strings.Count(cfg, `"tag": "proxy"`) != 1 {
		t.Fatalf("fields outside the whitelist must be left out:\n%s", cfg)
	}
}

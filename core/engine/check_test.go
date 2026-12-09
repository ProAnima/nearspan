package engine

import (
	"testing"
	"time"
)

const (
	checkUUID = "11111111-1111-4111-8111-111111111111"
	checkPBK  = "jNXHt1yRo0vDuchQlIP6Z0ZvjT3KtzVI-T4E7RoLJS0"
	checkKey  = "yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk="
)

func tls(extra map[string]any) map[string]any {
	t := map[string]any{"enabled": true, "server_name": "example.com"}
	for k, v := range extra {
		t[k] = v
	}
	return t
}

// Outbounds whose JSON sing-box reads without a word and then cannot build:
// each used to stop the whole VPN at its next start.
func TestCheckOutboundBuildsTheRoute(t *testing.T) {
	good := map[string]map[string]any{
		"vless reality": {"type": "vless", "server": "203.0.113.5", "server_port": 443, "uuid": checkUUID,
			"tls": tls(map[string]any{"utls": map[string]any{"enabled": true, "fingerprint": "chrome"},
				"reality": map[string]any{"enabled": true, "public_key": checkPBK, "short_id": "ab"}})},
		"tuic": {"type": "tuic", "server": "example.com", "server_port": 443, "uuid": checkUUID, "password": "p",
			"tls": tls(nil)},
		"hysteria2": {"type": "hysteria2", "server": "example.com", "server_port": 443, "password": "p",
			"obfs": map[string]any{"type": "salamander", "password": "x"}, "tls": tls(nil)},
		"shadowsocks 2022": {"type": "shadowsocks", "server": "example.com", "server_port": 8388,
			"method": "2022-blake3-aes-128-gcm", "password": "8JCsPssfgS8tiRwiMlhARg=="},
		"amneziawg": {"type": "amneziawg", "server": "203.0.113.9", "server_port": 51820, "address": []string{"10.0.0.2/32"},
			"private_key": checkKey, "peer_public_key": checkKey, "amnezia": map[string]any{"jc": 4, "jmin": 40, "jmax": 70}},
	}
	for name, ob := range good {
		if err := CheckOutbound(ob); err != nil {
			t.Fatalf("%s: %v", name, err)
		}
	}
	bad := map[string]map[string]any{
		"tuic, not a uuid": {"type": "tuic", "server": "example.com", "server_port": 443, "uuid": "not-a-uuid",
			"password": "p", "tls": tls(nil)},
		"reality, junk key": {"type": "vless", "server": "example.com", "server_port": 443, "uuid": checkUUID,
			"tls": tls(map[string]any{"utls": map[string]any{"enabled": true, "fingerprint": "chrome"},
				"reality": map[string]any{"enabled": true, "public_key": "junk", "short_id": "ab"}})},
		"reality, short id not hex": {"type": "vless", "server": "example.com", "server_port": 443, "uuid": checkUUID,
			"tls": tls(map[string]any{"utls": map[string]any{"enabled": true, "fingerprint": "chrome"},
				"reality": map[string]any{"enabled": true, "public_key": checkPBK, "short_id": "zz"}})},
		"reality without utls": {"type": "vless", "server": "example.com", "server_port": 443, "uuid": checkUUID,
			"tls": tls(map[string]any{"reality": map[string]any{"enabled": true, "public_key": checkPBK}})},
		"unknown cipher suite": {"type": "trojan", "server": "example.com", "server_port": 443, "password": "p",
			"tls": tls(map[string]any{"cipher_suites": []string{"x"}})},
		"certificate, not PEM": {"type": "trojan", "server": "example.com", "server_port": 443, "password": "p",
			"tls": tls(map[string]any{"certificate": []string{"not pem"}})},
		"hysteria2, obfs without a password": {"type": "hysteria2", "server": "example.com", "server_port": 443,
			"password": "p", "obfs": map[string]any{"type": "salamander"}, "tls": tls(nil)},
		"hysteria2, bad ports": {"type": "hysteria2", "server": "example.com", "password": "p",
			"server_ports": []string{"x:y"}, "tls": tls(nil)},
		"shadowsocks 2022, key not base64": {"type": "shadowsocks", "server": "example.com", "server_port": 8388,
			"method": "2022-blake3-aes-128-gcm", "password": "not a key"},
		"shadowsocks, unknown plugin": {"type": "shadowsocks", "server": "example.com", "server_port": 8388,
			"method": "aes-256-gcm", "password": "p", "plugin": "calc.exe"},
		"brutal without speeds": {"type": "vless", "server": "example.com", "server_port": 443, "uuid": checkUUID,
			"tls": tls(nil), "multiplex": map[string]any{"enabled": true, "brutal": map[string]any{"enabled": true}}},
		"amneziawg, short pre-shared key": {"type": "amneziawg", "server": "203.0.113.9", "server_port": 51820,
			"address": []string{"10.0.0.2/32"}, "private_key": checkKey, "peer_public_key": checkKey, "pre_shared_key": "c2hvcnQ="},
		"amneziawg, four billion junk packets": {"type": "amneziawg", "server": "203.0.113.9", "server_port": 51820,
			"address": []string{"10.0.0.2/32"}, "private_key": checkKey, "peer_public_key": checkKey,
			"amnezia": map[string]any{"jc": 4000000000}},
		"amneziawg, a line break in h1": {"type": "amneziawg", "server": "203.0.113.9", "server_port": 51820,
			"address": []string{"10.0.0.2/32"}, "private_key": checkKey, "peer_public_key": checkKey,
			"amnezia": map[string]any{"h1": "1\npublic_key=00"}},
		"an unknown field": {"type": "vless", "server": "example.com", "server_port": 443, "uuid": checkUUID, "no_such_field": true},
	}
	for name, ob := range bad {
		err := CheckOutbound(ob)
		if limited := CheckLimited(); limited != "" {
			t.Fatalf("routes are not built for the check on this system: %s", limited)
		}
		if err == nil {
			t.Errorf("%s: sing-box would not build it, the check must say so", name)
			continue
		}
		t.Logf("%s: %v", name, err)
	}
}

// The check runs for every route of a subscription and before a start: it
// has to be cheap.
func TestCheckOutboundIsCheap(t *testing.T) {
	ob := map[string]any{"type": "trojan", "server": "example.com", "server_port": 443, "password": "p", "tls": tls(nil)}
	if err := CheckOutbound(ob); err != nil {
		t.Fatal(err)
	}
	const rounds = 32
	start := time.Now()
	for i := 0; i < rounds; i++ {
		if err := CheckOutbound(ob); err != nil {
			t.Fatal(err)
		}
	}
	each := time.Since(start) / rounds
	t.Logf("one check: %s", each)
	if each > 250*time.Millisecond {
		t.Fatalf("one check takes %s", each)
	}
}

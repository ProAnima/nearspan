package links

import (
	"encoding/base64"
	"strings"
	"testing"
)

const (
	vlessReality = "vless://11111111-1111-4111-8111-111111111111@203.0.113.5:443?security=reality&type=tcp&sni=ya.ru&pbk=jNXHt1yRo0vDuchQlIP6Z0ZvjT3KtzVI-T4E7RoLJS0&sid=ab&fp=chrome&flow=xtls-rprx-vision#Whitelist%20RU"
	vlessWS      = "vless://11111111-1111-4111-8111-111111111111@cdn.example.com:443?security=tls&type=ws&path=%2Fws&host=cdn.example.com&sni=cdn.example.com#CDN"
	vlessGRPC    = "vless://11111111-1111-4111-8111-111111111111@example.com:443?security=tls&type=grpc&serviceName=svc#gRPC"
	trojanTLS    = "trojan://p%40ss@example.com:443?sni=example.com#Trojan"
	hy2          = "hy2://secret@example.com:8443?sni=example.com&obfs=salamander&obfs-password=xyz&insecure=1#Hy2"
	ssPlain      = "ss://YWVzLTI1Ni1nY206cGFzc3dvcmQ@example.com:8388#SS"
)

func TestParseSupportedLinks(t *testing.T) {
	cases := []struct {
		link, typ, label string
		check            func(map[string]any) bool
	}{
		{vlessReality, "vless", "Whitelist RU", func(o map[string]any) bool {
			tls := o["tls"].(map[string]any)
			return tls["server_name"] == "ya.ru" && tls["reality"] != nil && o["flow"] == "xtls-rprx-vision" && tls["record_fragment"] == nil
		}},
		{strings.Replace(vlessReality, "#", "&tls_record_fragment=true&packetEncoding=xudp#", 1), "vless", "Whitelist RU", func(o map[string]any) bool {
			return o["tls"].(map[string]any)["record_fragment"] == true
		}},
		{vlessWS, "vless", "CDN", func(o map[string]any) bool {
			tr := o["transport"].(map[string]any)
			return tr["type"] == "ws" && tr["path"] == "/ws"
		}},
		{vlessGRPC, "vless", "gRPC", func(o map[string]any) bool { return o["transport"].(map[string]any)["service_name"] == "svc" }},
		{trojanTLS, "trojan", "Trojan", func(o map[string]any) bool { return o["password"] == "p@ss" }},
		{hy2, "hysteria2", "Hy2", func(o map[string]any) bool {
			return o["obfs"].(map[string]any)["password"] == "xyz" && o["tls"].(map[string]any)["insecure"] == true
		}},
		{ssPlain, "shadowsocks", "SS", func(o map[string]any) bool { return o["method"] == "aes-256-gcm" && o["password"] == "password" }},
	}
	for _, c := range cases {
		r, err := Parse(c.link)
		if err != nil {
			t.Fatalf("%s: %v", c.label, err)
		}
		if r.Outbound["type"] != c.typ || r.Label != c.label || !c.check(r.Outbound) {
			t.Fatalf("%s: unexpected %+v", c.label, r)
		}
	}
}

func TestParseRejectsBrokenLinks(t *testing.T) {
	for _, bad := range []string{
		"vmess://abc", "vless://@host:443", "vless://id@host", "trojan://@host:443",
		"vless://id@host:443?security=reality", "ss://bm9wZQ@host:1", "https://example.com", "hello",
	} {
		if _, err := Parse(bad); err == nil {
			t.Errorf("%q must be rejected", bad)
		}
	}
}

func TestParseSubscriptionBase64AndPlain(t *testing.T) {
	plain := strings.Join([]string{vlessReality, "vmess://unsupported", trojanTLS, ""}, "\n")
	for name, body := range map[string]string{
		"plain":         plain,
		"base64":        base64.StdEncoding.EncodeToString([]byte(plain)),
		"urlsafe-nopad": strings.TrimRight(base64.URLEncoding.EncodeToString([]byte(plain)), "="),
	} {
		routes, err := ParseSubscription([]byte(body))
		if err != nil || len(routes) != 2 {
			t.Fatalf("%s: %d routes, %v", name, len(routes), err)
		}
	}
	if _, err := ParseSubscription([]byte("nothing here")); err == nil {
		t.Fatal("empty subscription must fail")
	}
}

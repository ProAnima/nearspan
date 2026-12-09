package links

import (
	"encoding/base64"
	"encoding/json"
	"errors"
	"strings"
	"testing"
)

// The options of a Shadowsocks plugin: sing-box reads the file named by
// v2ray-plugin's "cert" while it builds the outbound (and puts what it read
// into the error), trusts "certRaw", and obfs-local crashes on a host that
// is not one. Only the options a route has a use for get through, by every
// way in.
func TestShadowsocksPluginOptions(t *testing.T) {
	const userinfo = "YWVzLTI1Ni1nY206cGFzc3dvcmQ" // aes-256-gcm:password
	link := func(plugin string) string {
		return "ss://" + userinfo + "@203.0.113.5:443/?plugin=" + plugin
	}
	jsonRoute := func(plugin, opts string) string {
		return outbounds(`{"type": "shadowsocks", "tag": "x", "server": "203.0.113.5", "server_port": 443,
			"method": "aes-256-gcm", "password": "password", "plugin": "` + plugin + `", "plugin_opts": "` + opts + `"}`)
	}
	clash := func(plugin, opts string) string {
		return "proxies:\n  - {name: X, type: ss, server: 203.0.113.5, port: 443, cipher: aes-256-gcm, password: password, plugin: " +
			plugin + ", plugin-opts: {" + opts + "}}\n"
	}
	for name, input := range map[string]string{
		"link, cert is a device":       link("v2ray-plugin%3Btls%3Bcert%3D%2Fdev%2Fzero"),
		"link, cert is a share":        link("v2ray-plugin%3Btls%3Bcert%3D%2F%2Fattacker.example%2Fs%2Fa"),
		"link, certRaw":                link("v2ray-plugin%3Btls%3BcertRaw%3DAAAA"),
		"link, obfs-host with a port":  link("obfs-local%3Bobfs%3Dhttp%3Bobfs-host%3Da%3Ax"),
		"link, obfs-host with a space": link("obfs-local%3Bobfs%3Dhttp%3Bobfs-host%3Da%20b"),
		"link, an obfs of its own":     link("obfs-local%3Bobfs%3Dsmtp"),
		"link, a mode of its own":      link("v2ray-plugin%3Bmode%3Dgrpc"),
		"link, an option twice":        link("v2ray-plugin%3Bhost%3Da.example.com%3Bhost%3Db.example.com"),
		"json, cert is a share":        jsonRoute("v2ray-plugin", "tls;cert=//attacker.example/s/a"),
		"json, cert is a file":         jsonRoute("v2ray-plugin", `tls;cert=C:\\Windows\\win.ini`),
		"json, cert is a pipe":         jsonRoute("v2ray-plugin", `tls;cert=\\\\.\\pipe\\x`),
		"json, obfs-host is not one":   jsonRoute("obfs-local", "obfs=http;obfs-host=a:x"),
		"json, loglevel":               jsonRoute("v2ray-plugin", "loglevel=debug"),
		"json, a plugin of choice":     jsonRoute("calc.exe", ""),
		"clash, an option in a host":   clash("v2ray-plugin", `mode: websocket, host: "x;cert=/etc/shadow", tls: true`),
		"clash, an option in a path":   clash("v2ray-plugin", `mode: websocket, host: a.example.com, path: "/;cert=/etc/shadow"`),
		"clash, obfs-host is not one":  clash("obfs", `mode: http, host: "a:x"`),
		"clash, an option in a mode":   clash("obfs", `mode: "http;obfs-host=a b", host: a.example.com`),
	} {
		entries, err := Import(input)
		var inv *InvalidError
		if len(entries) != 0 || !errors.As(err, &inv) {
			t.Errorf("%s: must be refused, got %v %v", name, entries, err)
			continue
		}
		for _, secret := range []string{"/etc/", "win.ini", "attacker.example", "/dev/zero"} {
			if strings.Contains(err.Error(), secret) {
				t.Errorf("%s: the refusal repeats the value: %v", name, err)
			}
		}
	}
	// A stored link is read by Parse: the same refusal there, so no option
	// gets to sing-box at a start either.
	if _, err := Parse(link("v2ray-plugin%3Btls%3Bcert%3D%2Fdev%2Fzero")); err == nil {
		t.Error("Parse must refuse the option too")
	}
	// What the plugins are used with goes through, in one form.
	for name, c := range map[string]struct{ input, want string }{
		"link obfs":  {link("obfs-local%3Bobfs-host%3Dexample.org%3Bobfs%3Dhttp"), "obfs=http;obfs-host=example.org"},
		"link v2ray": {link("v2ray-plugin%3Btls%3Bhost%3Dcdn.example.com%3Bpath%3D%2Fws%3Bmux%3D0"), "host=cdn.example.com;path=/ws;tls;mux=0"},
		"json":       {jsonRoute("v2ray-plugin", "mode=websocket;host=cdn.example.com;path=/ws;tls"), "mode=websocket;host=cdn.example.com;path=/ws;tls"},
		"clash":      {clash("v2ray-plugin", "mode: websocket, host: cdn.example.com, path: /ws, tls: true"), "mode=websocket;host=cdn.example.com;path=/ws;tls"},
		"clash obfs": {clash("obfs", "mode: tls, host: example.org"), "obfs=tls;obfs-host=example.org"},
		"no options": {link("v2ray-plugin"), ""},
	} {
		entries, err := Import(c.input)
		if err != nil || len(entries) != 1 {
			t.Errorf("%s: %v %v", name, entries, err)
			continue
		}
		if got, _ := entries[0].Outbound["plugin_opts"].(string); got != c.want {
			t.Errorf("%s: options %q, want %q", name, got, c.want)
		}
	}
}

// amneziawg-go's parser of I1..I5 panics on a tag it does not expect, in
// a goroutine nobody recovers, at every start of the VPN: only the grammar
// of the templates gets to it - by every way in, and from the settings.
func TestAmneziaWGTemplates(t *testing.T) {
	conf := func(i1 string) string {
		return "[Interface]\nPrivateKey = " + wgPriv + "\nAddress = 10.8.1.2/32\nJc = 4\nI1 = " + i1 +
			"\n[Peer]\nPublicKey = " + wgPub + "\nEndpoint = vpn.example.com:51820\n"
	}
	bad := []string{
		"<1>", "<r -1>", "<r 1001>", "<r>", "<wt 5001>", "<wt -5>", "<b 0x>", "<b 0xzz>", "<b c2>", "<x 1>", "<>", "<c><c>", "<t><t>",
		"plain text", "<b 0x01", "b 0x01>", "<b 0x01>trailing", "<b 0x01> <r 5>", "<wr>", "<c 1>", "<r 5><1>",
	}
	for _, template := range bad {
		if isTemplate(template) {
			t.Errorf("%q is not a template", template)
		}
		for name, input := range map[string]string{
			"a .conf": conf(template),
			"a link": "wireguard://" + strings.ReplaceAll(wgPriv, "+", "%2B") + "@vpn.example.com:51820?publickey=" +
				strings.ReplaceAll(wgPub, "+", "%2B") + "&address=10.8.1.2/32&i1=" + strings.NewReplacer("<", "%3C", ">", "%3E", " ", "%20").Replace(template),
		} {
			// From the settings (Parse) and when added (Import) alike.
			if _, err := Parse(input); err == nil {
				t.Errorf("%s with I1 = %q is read from the settings", name, template)
			}
			if entries, err := Import(input); len(entries) != 0 || err == nil {
				t.Errorf("%s with I1 = %q is imported", name, template)
			}
		}
		js, _ := jsonString(template)
		refused(t, "amneziawg "+template, outbounds(`{"type": "amneziawg", "tag": "x", "server": "vpn.example.com", "server_port": 51820,
			"address": ["10.8.1.2/32"], "private_key": "`+wgPriv+`", "peer_public_key": "`+wgPub+`", "amnezia": {"i1": `+js+`}}`))
		refused(t, "wireguard "+template, outbounds(`{"type": "wireguard", "tag": "x", "address": ["10.8.1.2/32"], "private_key": "`+wgPriv+`",
			"amnezia": {"i2": `+js+`}, "peers": [{"address": "vpn.example.com", "port": 51820, "public_key": "`+wgPub+`"}]}`))
		refused(t, "clash "+template, "proxies:\n  - {name: X, type: wireguard, server: vpn.example.com, port: 51820, ip: 10.8.1.2, private-key: "+wgPriv+
			", public-key: "+wgPub+", amnezia-wg-option: {jc: 4, i1: "+js+"}}\n")
	}
	for _, template := range []string{
		"<b 0xc2000000011419fa>", "<b 0XC2><r 16>", "<r 1000>", "<r 0>", "<c>", "<t>", "<wt 5000>", "<b 0x01><c><t><r 32><wt 10><b 0xff>",
	} {
		if !isTemplate(template) {
			t.Errorf("%q is a template", template)
		}
		if _, err := ParseStrict(conf(template)); err != nil {
			t.Errorf("I1 = %q: %v", template, err)
		}
	}
}

// A link's outbound goes through the whitelist when it is added, like one
// from a config: a host from a link becomes a Host header.
func TestLinksAreSanitizedWhenAdded(t *testing.T) {
	for name, link := range map[string]string{
		"a request of its own in ws host": "vless://" + testUUID + "@192-168-1-1.nip.io:80?security=none&type=ws&host=x%0d%0a%0d%0aPOST%20/apply.cgi%20HTTP/1.1%0d%0aHost:%20192.168.1.1",
		"a line break in http host":       "vless://" + testUUID + "@example.com:80?security=none&type=http&host=x%0d%0aX-Evil:%201",
		"a space in ws host":              "vless://" + testUUID + "@example.com:443?security=tls&type=ws&host=a%20b",
		"a line break in the path":        "vless://" + testUUID + "@example.com:443?security=tls&type=ws&path=%2Fx%0d%0aX-Evil:%201",
		"a line break in grpc service":    "trojan://p@example.com:443?type=grpc&serviceName=a%0d%0ab",
		"a line break in sni":             "trojan://p@example.com:443?sni=a%0ab",
		"a line break in alpn":            "vless://" + testUUID + "@example.com:443?security=tls&alpn=h2%0d%0a",
		"vmess, a line break in host":     "vmess://" + b64(`{"v":"2","add":"example.com","port":"80","id":"`+testUUID+`","net":"ws","host":"x\r\nX-Evil: 1","path":"/"}`),
		"vmess, a space in host":          "vmess://" + b64(`{"v":"2","add":"example.com","port":"80","id":"`+testUUID+`","net":"ws","host":"a b","path":"/"}`),
		"an unknown fingerprint":          "vless://" + testUUID + "@example.com:443?security=tls&fp=netscape",
		"an unknown flow":                 "vless://" + testUUID + "@example.com:443?security=tls&flow=xtls-rprx-direct",
		"tuic, a congestion of its own":   "tuic://" + testUUID + ":p@example.com:443?congestion_control=x",
		"httpupgrade, a line break":       "vless://" + testUUID + "@example.com:80?type=httpupgrade&host=a%0d%0ab",
	} {
		entries, err := Import(link)
		if len(entries) != 0 || err == nil || errors.Is(err, ErrUnsupported) {
			t.Errorf("%s: must be refused, got %v %v", name, entries, err)
		}
	}
	// Control characters are refused from the settings too: such a route
	// may have been saved by a version that let it in.
	for _, link := range []string{
		"vless://" + testUUID + "@example.com:80?security=none&type=ws&host=x%0d%0aX-Evil:%201",
		"vmess://" + b64(`{"v":"2","add":"example.com","port":"80","id":"`+testUUID+`","net":"ws","host":"x\r\nX-Evil: 1","path":"/"}`),
		"trojan://p@example.com:443?sni=a%0ab",
	} {
		if _, err := Parse(link); err == nil {
			t.Errorf("%q is read from the settings", link)
		}
	}
	// What a stored route says beyond today's bounds is still read (it is
	// left to work as it did), and refused only as a new route.
	manyIPs := strings.TrimSuffix(strings.Repeat("10.0.0.0/8, ", 100), ", ")
	old := "[Interface]\nPrivateKey = " + wgPriv + "\nAddress = 10.8.1.2/32\nMTU = 500\nJc = 200\n[Peer]\nPublicKey = " + wgPub +
		"\nEndpoint = vpn.example.com:51820\nAllowedIPs = " + manyIPs + "\n"
	if r, err := Parse(old); err != nil || len(r.Outbound["allowed_ips"].([]string)) != 100 {
		t.Fatalf("a stored .conf beyond the bounds must still read: %v", err)
	}
	if _, err := ParseStrict(old); err == nil {
		t.Fatal("the same .conf is not accepted as a new route")
	}
	// Ordinary links are what they were.
	entries, err := Import("vless://" + testUUID + "@cdn.example.com:443?security=tls&type=ws&path=%2Fws&host=cdn.example.com&flow=xtls-rprx-vision-udp443#CDN\n" +
		"trojan://p@[2001:db8::1]:443#v6")
	if err != nil || len(entries) != 2 || entries[0].Outbound["flow"] != "xtls-rprx-vision" {
		t.Fatalf("%v %v", entries, err)
	}
}

func b64(s string) string { return base64.StdEncoding.EncodeToString([]byte(s)) }

func jsonString(s string) (string, error) {
	data, err := json.Marshal(s)
	return string(data), err
}

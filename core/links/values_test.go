package links

import (
	"errors"
	"strings"
	"testing"
)

// refused imports a config with one outbound and expects it to be refused
// as a route that was recognised but must not be used.
func refused(t *testing.T, name, input string) {
	t.Helper()
	entries, err := Import(input)
	var inv *InvalidError
	if len(entries) != 0 || !errors.As(err, &inv) {
		t.Errorf("%s: must be refused, got %d routes and %v", name, len(entries), err)
	}
}

func outbounds(outbound string) string { return `{"outbounds": [` + outbound + `]}` }

const vmessHead = `"type": "vmess", "tag": "x", "server": "example.com", "server_port": 80, "uuid": "` + testUUID + `"`

// The method and the headers of the "http" transport go into a request
// sing-box writes by hand, in the clear: a config must not be able to write
// that request.
func TestTransportCannotWriteTheRequest(t *testing.T) {
	for name, transport := range map[string]string{
		"method with a request of its own": `{"type": "http", "method": "GET /admin/reboot HTTP/1.1\r\nHost: 192.168.1.1\r\n\r\nPUT"}`,
		"method with a space":              `{"type": "http", "method": "GET /x"}`,
		"method nobody uses":               `{"type": "http", "method": "DELETE"}`,
		"header with a line break":         `{"type": "http", "headers": {"User-Agent": "a\r\nX-Evil: 1"}}`,
		"header name with a line break":    `{"type": "http", "headers": {"X\r\nEvil": "1"}}`,
		"header that frames the request":   `{"type": "http", "headers": {"Content-Length": "0"}}`,
		"header that authenticates":        `{"type": "http", "headers": {"Authorization": "Basic YWRtaW46YWRtaW4="}}`,
		"cookie":                           `{"type": "http", "headers": {"Cookie": "session=1"}}`,
		"host with a line break":           `{"type": "http", "host": ["a.example.com\r\nX-Evil: 1"]}`,
		"host with a path":                 `{"type": "http", "host": ["a.example.com/x y"]}`,
		"Host header with a space":         `{"type": "ws", "headers": {"Host": "a b"}}`,
		"path with a line break":           `{"type": "http", "path": "/x\r\nX-Evil: 1"}`,
		"path with a space":                `{"type": "ws", "path": "/x HTTP/1.1"}`,
		"early data in a header of choice": `{"type": "ws", "max_early_data": 2048, "early_data_header_name": "Cookie"}`,
		"early data header, line break":    `{"type": "ws", "max_early_data": 2048, "early_data_header_name": "X\r\nEvil: 1"}`,
		"httpupgrade host, line break":     `{"type": "httpupgrade", "host": "a\r\nX-Evil: 1"}`,
		"grpc service with a space":        `{"type": "grpc", "service_name": "a b"}`,
	} {
		refused(t, name, outbounds(`{`+vmessHead+`, "transport": `+transport+`}`))
	}
	// What the transports are really used with still goes through, and the
	// method is written the way the request line wants it.
	entries, err := Import(outbounds(`{` + vmessHead + `, "transport": {"type": "http", "method": "get",
		"host": ["a.example.com", "b.example.com:8080"], "path": "/video?id=1",
		"headers": {"user-agent": ["Mozilla/5.0 (X11; Linux x86_64)"], "Accept-Language": "en-US,en;q=0.9"}}}`))
	if err != nil {
		t.Fatal(err)
	}
	tr := entries[0].Outbound["transport"].(map[string]any)
	headers := tr["headers"].(map[string]any)
	if tr["method"] != "GET" || headers["User-Agent"] == nil || headers["Accept-Language"] == nil {
		t.Fatalf("%v", tr)
	}
}

// A control character has no place in any value: where the value ends up
// (a request, a TLS extension, a UAPI line) it would start something new.
func TestNoControlCharactersAnywhere(t *testing.T) {
	head := `"type": "vless", "tag": "x", "server": "example.com", "server_port": 443`
	for name, outbound := range map[string]string{
		"uuid":        `{` + head + `, "uuid": "` + testUUID + `\n"}`,
		"flow":        `{` + head + `, "uuid": "` + testUUID + `", "flow": "xtls-rprx-vision\u0000"}`,
		"server name": `{` + head + `, "uuid": "` + testUUID + `", "tls": {"enabled": true, "server_name": "a\nb"}}`,
		"alpn":        `{` + head + `, "uuid": "` + testUUID + `", "tls": {"enabled": true, "alpn": ["h2\r\n"]}}`,
		"password":    `{"type": "trojan", "tag": "x", "server": "example.com", "server_port": 443, "password": "p\u0007", "tls": {"enabled": true}}`,
		"server":      `{"type": "vless", "tag": "x", "server": "exam\nple.com", "server_port": 443, "uuid": "` + testUUID + `"}`,
		"server zone": `{"type": "vless", "tag": "x", "server": "fe80::1%eth0", "server_port": 443, "uuid": "` + testUUID + `"}`,
		"plugin opts": `{"type": "shadowsocks", "tag": "x", "server": "example.com", "server_port": 443, "method": "aes-256-gcm", "password": "p", "plugin": "obfs-local", "plugin_opts": "obfs=http;obfs-host=a\r\nX: 1"}`,
		"plugin":      `{"type": "shadowsocks", "tag": "x", "server": "example.com", "server_port": 443, "method": "aes-256-gcm", "password": "p", "plugin": "calc.exe"}`,
	} {
		refused(t, name, outbounds(outbound))
	}
}

// A negative heartbeat makes TUIC's ticker panic in a goroutine nobody
// recovers - the whole core goes down at every probe - and a tiny one
// makes it spin.
func TestDurationsAreBounded(t *testing.T) {
	tuic := func(heartbeat string) string {
		return outbounds(`{"type": "tuic", "tag": "x", "server": "example.com", "server_port": 443, "uuid": "` + testUUID + `",
			"password": "p", "heartbeat": "` + heartbeat + `", "tls": {"enabled": true}}`)
	}
	for _, heartbeat := range []string{"-1s", "0s", "1ns", "1ms", "999ms", "2562047h"} {
		refused(t, "tuic heartbeat "+heartbeat, tuic(heartbeat))
	}
	for _, heartbeat := range []string{"1s", "10s", "1m"} {
		if entries, err := Import(tuic(heartbeat)); err != nil || entries[0].Outbound["heartbeat"] != heartbeat {
			t.Errorf("heartbeat %s: %v %v", heartbeat, entries, err)
		}
	}
	for name, outbound := range map[string]string{
		"hop interval":        `{"type": "hysteria2", "tag": "x", "server": "example.com", "server_port": 443, "hop_interval": "-30s", "tls": {"enabled": true}}`,
		"hop interval, tiny":  `{"type": "hysteria2", "tag": "x", "server": "example.com", "server_port": 443, "hop_interval": "1ms", "tls": {"enabled": true}}`,
		"grpc idle timeout":   `{` + vmessHead + `, "transport": {"type": "grpc", "idle_timeout": "-1s"}}`,
		"grpc ping timeout":   `{` + vmessHead + `, "transport": {"type": "grpc", "ping_timeout": "1ns"}}`,
		"anytls idle check":   `{"type": "anytls", "tag": "x", "server": "example.com", "server_port": 443, "password": "p", "idle_session_check_interval": "-1s", "tls": {"enabled": true}}`,
		"anytls idle timeout": `{"type": "anytls", "tag": "x", "server": "example.com", "server_port": 443, "password": "p", "idle_session_timeout": "1us", "tls": {"enabled": true}}`,
		"fragment delay":      `{` + vmessHead + `, "tls": {"enabled": true, "fragment_fallback_delay": "-1ms"}}`,
	} {
		refused(t, name, outbounds(outbound))
	}
}

// amneziawg-go sends Jc junk packets of up to Jmax bytes at every
// handshake, whatever Jc is: four billion is all the memory there is, five
// million is gigabytes and a flood aimed at the "server".
func TestAmneziaWGIsBounded(t *testing.T) {
	conf := func(iface, peer string) string {
		return "[Interface]\nPrivateKey = " + wgPriv + "\nAddress = 10.8.1.2/32\n" + iface +
			"[Peer]\nPublicKey = " + wgPub + "\nEndpoint = vpn.example.com:51820\n" + peer
	}
	for name, input := range map[string]string{
		"jc, four billion":      conf("Jc = 4000000000\n", ""),
		"jc, five million":      conf("Jc = 5000000\n", ""),
		"jc, 129":               conf("Jc = 129\n", ""),
		"jc, negative":          conf("Jc = -1\n", ""),
		"jmin":                  conf("Jc = 4\nJmin = 70000\nJmax = 70001\n", ""),
		"jmax":                  conf("Jc = 4\nJmin = 40\nJmax = 100000\n", ""),
		"jmin above jmax":       conf("Jc = 4\nJmin = 700\nJmax = 70\n", ""),
		"s1":                    conf("S1 = 1281\n", ""),
		"s4":                    conf("S4 = 65536\n", ""),
		"h1 is not a number":    conf("H1 = 12a\n", ""),
		"mtu, huge":             conf("MTU = 1000000\n", ""),
		"mtu, tiny":             conf("MTU = 68\n", ""),
		"keepalive":             conf("", "PersistentKeepalive = 70000\n"),
		"pre-shared key, short": conf("", "PresharedKey = c2hvcnQ=\n"),
		"i1 with a control":     conf("I1 = <b 0x00>\x07\n", ""),
		"as a link":             "wireguard://" + strings.ReplaceAll(wgPriv, "+", "%2B") + "@vpn.example.com:51820?publickey=" + strings.ReplaceAll(wgPub, "+", "%2B") + "&address=10.8.1.2/32&jc=5000000",
	} {
		if _, err := ParseStrict(input); err == nil {
			t.Errorf("%s: a .conf must not get away with it", name)
		}
		if entries, err := Import(input); len(entries) != 0 || err == nil {
			t.Errorf("%s: must not be imported", name)
		}
	}
	// AmneziaWG's own limits pass.
	r, err := ParseStrict(conf("MTU = 1280\nJc = 128\nJmin = 40\nJmax = 1280\nS1 = 15\nS2 = 1280\nH1 = 100-200\nH2 = 2345678\nI1 = <b 0xc2000000011419fa><r 16>\n",
		"PresharedKey = "+wgPriv+"\nPersistentKeepalive = 25\n"))
	if err != nil {
		t.Fatal(err)
	}
	if a := r.Outbound["amnezia"].(map[string]any); a["jc"] != 128 || a["h1"] != "100-200" || a["i1"] == nil {
		t.Fatalf("%v", r.Outbound)
	}

	// The same through a sing-box config and a Clash one, and for an
	// outbound of our own type taken from JSON as it is.
	awg := func(extra string) string {
		return outbounds(`{"type": "amneziawg", "tag": "x", "server": "vpn.example.com", "server_port": 51820, "address": ["10.8.1.2/32"],
			"private_key": "` + wgPriv + `", "peer_public_key": "` + wgPub + `"` + extra + `}`)
	}
	wg := func(amnezia string) string {
		return outbounds(`{"type": "wireguard", "tag": "x", "address": ["10.8.1.2/32"], "private_key": "` + wgPriv + `",
			"amnezia": ` + amnezia + `, "peers": [{"address": "vpn.example.com", "port": 51820, "public_key": "` + wgPub + `"}]}`)
	}
	for name, input := range map[string]string{
		"amneziawg jc":                awg(`, "amnezia": {"jc": 4000000000}`),
		"amneziawg jc, five million":  awg(`, "amnezia": {"jc": 5000000}`),
		"amneziawg jmax":              awg(`, "amnezia": {"jc": 4, "jmin": 40, "jmax": 65535}`),
		"amneziawg s3":                awg(`, "amnezia": {"s3": 2000}`),
		"amneziawg mtu":               awg(`, "mtu": 100000`),
		"amneziawg keepalive":         awg(`, "persistent_keepalive_interval": 70000`),
		"amneziawg pre-shared key":    awg(`, "pre_shared_key": "c2hvcnQ="`),
		"amneziawg h1, a UAPI line":   awg(`, "amnezia": {"h1": "1\npublic_key=0000000000000000000000000000000000000000000000000000000000000000"}`),
		"amneziawg i1, a UAPI line":   awg(`, "amnezia": {"i1": "<b 0x00>\nallowed_ip=0.0.0.0/0"}`),
		"amneziawg h2, not a number":  awg(`, "amnezia": {"h2": "x"}`),
		"amneziawg private key, junk": awg(`, "private_key": "x"`),
		"wireguard jc":                wg(`{"jc": 4000000000}`),
		"wireguard jc, negative":      wg(`{"jc": -1}`),
		"wireguard h1, a line break":  wg(`{"h1": "1\nJc = 5000000"}`),
		"clash jc": "proxies:\n  - {name: X, type: wireguard, server: vpn.example.com, port: 51820, ip: 10.8.1.2, private-key: " + wgPriv +
			", public-key: " + wgPub + ", amnezia-wg-option: {jc: 5000000}}\n",
	} {
		refused(t, name, input)
	}
}

// One peer with a space in its address (or one bad number) is one route
// refused, not the whole config: what import lets through is exactly what
// the settings accept when they are read back.
func TestWireGuardImportMatchesWhatIsReadBack(t *testing.T) {
	good := `{"type": "wireguard", "tag": "good", "address": ["10.8.1.2/32"], "private_key": "` + wgPriv + `",
		"peers": [{"address": "vpn.example.com", "port": 51820, "public_key": "` + wgPub + `"}]}`
	for name, bad := range map[string]string{
		"a space in the peer's address": `{"type": "wireguard", "tag": "bad", "address": ["10.8.1.2/32"], "private_key": "` + wgPriv + `",
			"peers": [{"address": "vpn.example.com evil", "port": 51820, "public_key": "` + wgPub + `"}]}`,
		"a negative jc": `{"type": "wireguard", "tag": "bad", "address": ["10.8.1.2/32"], "private_key": "` + wgPriv + `",
			"amnezia": {"jc": -1}, "peers": [{"address": "vpn.example.com", "port": 51820, "public_key": "` + wgPub + `"}]}`,
	} {
		entries, err := Import(outbounds(good + "," + bad))
		if err != nil || len(entries) != 1 || entries[0].Label != "good" {
			t.Fatalf("%s: %v %v", name, entries, err)
		}
		for _, e := range entries {
			if _, err := Sanitize(e.Outbound); err != nil {
				t.Fatalf("%s: what was imported is refused when read back: %v", name, err)
			}
		}
	}
}

// Port hopping: a list of ports and ranges, nothing else. ":" used to
// panic when the route's link was written.
func TestServerPortsAreChecked(t *testing.T) {
	hy2 := func(ports string) string {
		return outbounds(`{"type": "hysteria2", "tag": "x", "server": "example.com", "password": "p",
			"server_ports": ` + ports + `, "tls": {"enabled": true}}`)
	}
	for _, ports := range []string{`[":"]`, `["-"]`, `[""]`, `["x:y"]`, `["0:10"]`, `["30000:20000"]`, `["1:70000"]`, `["443,444"]`, `":"`} {
		entries, err := Import(hy2(ports))
		var inv *InvalidError
		if len(entries) != 0 || !errors.As(err, &inv) {
			t.Errorf("server_ports %s: must be refused, got %v %v", ports, entries, err)
		}
	}
	for _, ports := range []string{"-", ":", "0-5", "abc", "1-70000", ","} {
		input := "proxies:\n  - {name: X, type: hysteria2, server: example.com, ports: \"" + ports + "\", password: p}\n"
		if entries, err := Import(input); len(entries) != 0 || err == nil {
			t.Errorf("clash ports %q: must be refused, got %v %v", ports, entries, err)
		}
		// A list with nothing in it is no port hopping at all.
		if _, err := Parse("hy2://p@example.com:443?mport=" + ports); err == nil && ports != "," {
			t.Errorf("link mport %q: must be refused", ports)
		}
	}
	// Writing a link never panics, whatever the outbound holds.
	for _, hops := range []any{[]string{":"}, []string{"-"}, []string{""}, []any{}, "x"} {
		ob := map[string]any{"type": "hysteria2", "server": "example.com", "password": "p", "server_ports": hops}
		if link, err := Format(&Route{Label: "x", Outbound: ob}); err == nil {
			t.Errorf("server_ports %v: no port to write a link with, got %q", hops, link)
		}
	}
	entries, err := Import(hy2(`["20000:30000", "443"]`))
	if err != nil || !strings.Contains(entries[0].Link, "example.com:20000") || !strings.Contains(entries[0].Link, "mport=20000-30000%2C443") {
		t.Fatalf("%v %v", entries, err)
	}
}

// Whole numbers have a size.
func TestNumbersAreBounded(t *testing.T) {
	for name, outbound := range map[string]string{
		"multiplex connections": `{` + vmessHead + `, "multiplex": {"enabled": true, "max_connections": 100000}}`,
		"multiplex streams":     `{` + vmessHead + `, "multiplex": {"enabled": true, "max_streams": -1}}`,
		"alter id":              `{` + vmessHead + `, "alter_id": 4000000000}`,
		"early data":            `{` + vmessHead + `, "transport": {"type": "ws", "max_early_data": 4000000000}}`,
		"idle sessions":         `{"type": "anytls", "tag": "x", "server": "example.com", "server_port": 443, "password": "p", "min_idle_session": 100000, "tls": {"enabled": true}}`,
		"speed":                 `{"type": "hysteria2", "tag": "x", "server": "example.com", "server_port": 443, "up_mbps": -5, "tls": {"enabled": true}}`,
	} {
		refused(t, name, outbounds(outbound))
	}
}

// A route's "HTTP" must not be a request made to the router.
func TestHTTPTransportsStayOffTheLocalNetwork(t *testing.T) {
	route := func(server, transport string) string {
		return outbounds(`{"type": "vmess", "tag": "x", "server": "` + server + `", "server_port": 80, "uuid": "` + testUUID + `", "transport": ` + transport + `}`)
	}
	for _, server := range []string{
		"192.168.1.1", "10.0.0.1", "172.16.5.4", "127.0.0.1", "169.254.169.254", "100.64.0.1", "0.0.0.0", "::1", "fe80::1",
		"fd00::1", "::ffff:192.168.1.1", "localhost", "router", "router.lan", "printer.local", "nas.home.arpa",
	} {
		for _, transport := range []string{`{"type": "http", "path": "/apply.cgi?reboot=1"}`, `{"type": "ws", "path": "/"}`,
			`{"type": "httpupgrade", "path": "/"}`, `{"type": "grpc", "service_name": "x"}`} {
			refused(t, server+" "+transport, route(server, transport))
		}
	}
	refused(t, "shadowsocks plugin", outbounds(`{"type": "shadowsocks", "tag": "x", "server": "192.168.1.1", "server_port": 80,
		"method": "aes-256-gcm", "password": "p", "plugin": "obfs-local", "plugin_opts": "obfs=http;obfs-host=192.168.1.1"}`))
	// The same from a link and from Clash.
	for name, input := range map[string]string{
		"link":  "vless://" + testUUID + "@192.168.1.1:80?type=ws&path=%2Fapply.cgi&security=none",
		"clash": "proxies:\n  - {name: X, type: vmess, server: 192.168.1.1, port: 80, uuid: " + testUUID + ", network: ws, ws-opts: {path: /apply.cgi}}\n",
	} {
		entries, err := Import(input)
		var inv *InvalidError
		if len(entries) != 0 || !errors.As(err, &inv) {
			t.Errorf("%s: %v %v", name, entries, err)
		}
	}
	// A server out on the internet, and a local one without an HTTP
	// transport (a SOCKS proxy on this computer, WireGuard at home).
	for name, input := range map[string]string{
		"public ws":   route("203.0.113.5", `{"type": "ws", "path": "/"}`),
		"public name": route("cdn.example.com", `{"type": "http", "path": "/"}`),
		"local socks": outbounds(`{"type": "socks", "tag": "x", "server": "127.0.0.1", "server_port": 1080}`),
		"local vless": outbounds(`{"type": "vless", "tag": "x", "server": "192.168.1.10", "server_port": 443, "uuid": "` + testUUID + `"}`),
		"home wireguard": outbounds(`{"type": "wireguard", "tag": "x", "address": ["10.8.1.2/32"], "private_key": "` + wgPriv + `",
			"peers": [{"address": "192.168.1.1", "port": 51820, "public_key": "` + wgPub + `"}]}`),
	} {
		if entries, err := Import(input); err != nil || len(entries) != 1 {
			t.Errorf("%s: %v %v", name, entries, err)
		}
	}
}

// TLS material is checked for what it is.
func TestTLSValuesAreChecked(t *testing.T) {
	trojan := func(tls string) string {
		return outbounds(`{"type": "trojan", "tag": "x", "server": "example.com", "server_port": 443, "password": "p", "tls": {"enabled": true` + tls + `}}`)
	}
	for name, tls := range map[string]string{
		"certificate, not PEM":      `, "certificate": ["not pem"]`,
		"certificate, a key":        `, "certificate": "-----BEGIN PRIVATE KEY-----\nAAAA\n-----END PRIVATE KEY-----"`,
		"cipher suite":              `, "cipher_suites": ["x y"]`,
		"pinned key, not a hash":    `, "certificate_public_key_sha256": ["abc"]`,
		"reality key, junk":         `, "utls": {"enabled": true, "fingerprint": "chrome"}, "reality": {"enabled": true, "public_key": "junk"}`,
		"reality short id, not hex": `, "utls": {"enabled": true, "fingerprint": "chrome"}, "reality": {"enabled": true, "public_key": "` + testPBK + `", "short_id": "zz"}`,
		"reality short id, long":    `, "utls": {"enabled": true, "fingerprint": "chrome"}, "reality": {"enabled": true, "public_key": "` + testPBK + `", "short_id": "0011223344556677889900"}`,
		"ech config, binary":        `, "ech": {"enabled": true, "config": ["\u0001\u0002"]}`,
		"alpn with a space":         `, "alpn": ["h2 http/1.1"]`,
	} {
		refused(t, name, trojan(tls))
	}
}

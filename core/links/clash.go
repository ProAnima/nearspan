package links

import (
	"fmt"
	"strconv"
	"strings"

	"gopkg.in/yaml.v3"
)

// importClash reads the "proxies" of a Clash / Mihomo config.
func importClash(data []byte) ([]Entry, error) {
	var doc struct {
		Proxies []map[string]any `yaml:"proxies"`
	}
	if err := yaml.Unmarshal(data, &doc); err != nil {
		return nil, invalid("the config is not valid YAML")
	}
	var (
		entries []Entry
		first   error
	)
	for _, proxy := range doc.Proxies {
		name := asText(proxy["name"])
		raw, err := clashOutbound(proxy)
		if err == nil {
			var e Entry
			if e, err = configEntry(name, raw); err == nil {
				entries = append(entries, e)
				continue
			}
		}
		first = better(first, named(name, err))
	}
	return entries, first
}

// clashOutbound rewrites a Clash proxy in sing-box's format; Sanitize
// checks the result.
func clashOutbound(p map[string]any) (map[string]any, error) {
	for _, k := range []string{"dialer-proxy", "interface-name", "routing-mark"} {
		if !empty(p[k]) {
			return nil, invalid("%q is not allowed in an imported route", k)
		}
	}
	typ := strings.ToLower(asText(p["type"]))
	ob := map[string]any{"server": asText(p["server"])}
	if port, err := strconv.Atoi(asText(p["port"])); err == nil {
		ob["server_port"] = port
	}
	flag := func(key string) bool { b, _ := p[key].(bool); return b }
	// tls builds the TLS block; on is whether the proxy uses TLS at all.
	tls := func(on bool, alpn string) map[string]any {
		reality := obj(p, "reality-opts")
		if !on && len(reality) == 0 {
			return nil
		}
		t := map[string]any{"enabled": true, "server_name": orDefault(asText(pickValue(p, "servername", "sni")), asText(p["server"]))}
		if flag("skip-cert-verify") {
			t["insecure"] = true
		}
		if list, ok := toStrings(p["alpn"]); ok && len(list) > 0 {
			t["alpn"] = list
		} else if alpn != "" {
			t["alpn"] = []string{alpn}
		}
		if flag("disable-sni") {
			t["disable_sni"] = true
		}
		fp := asText(p["client-fingerprint"])
		if len(reality) > 0 {
			r := map[string]any{"enabled": true, "public_key": asText(reality["public-key"])}
			if sid := asText(reality["short-id"]); sid != "" {
				r["short_id"] = sid
			}
			t["reality"] = r
			fp = orDefault(fp, "chrome")
		}
		if fp != "" && alpn == "" {
			t["utls"] = map[string]any{"enabled": true, "fingerprint": fp}
		}
		return t
	}
	transport := func() (map[string]any, error) {
		switch network := strings.ToLower(asText(p["network"])); network {
		case "", "tcp":
			return nil, nil
		case "ws":
			o := obj(p, "ws-opts")
			t := map[string]any{"type": "ws"}
			wsPath(t, orDefault(asText(o["path"]), "/"))
			if host := asText(obj(o, "headers")["Host"]); host != "" {
				t["headers"] = map[string]any{"Host": host}
			}
			if n, ok := toInt(o["max-early-data"]); ok && n > 0 {
				t["max_early_data"] = n
				t["early_data_header_name"] = orDefault(asText(o["early-data-header-name"]), "Sec-WebSocket-Protocol")
			}
			if up, _ := o["v2ray-http-upgrade"].(bool); up {
				t = map[string]any{"type": "httpupgrade", "path": t["path"]}
				if host := asText(obj(o, "headers")["Host"]); host != "" {
					t["host"] = host
				}
			}
			return t, nil
		case "grpc":
			return map[string]any{"type": "grpc", "service_name": asText(obj(p, "grpc-opts")["grpc-service-name"])}, nil
		case "h2", "http":
			o := obj(p, network+"-opts")
			t := map[string]any{"type": "http"}
			hosts, _ := toStrings(o["host"])
			if network == "http" {
				hosts, _ = toStrings(obj(o, "headers")["Host"])
			}
			if len(hosts) > 0 {
				t["host"] = hosts
			}
			if paths, ok := toStrings(o["path"]); ok && len(paths) > 0 {
				t["path"] = paths[0]
			}
			return t, nil
		default:
			return nil, invalid("transport %q is not supported", network)
		}
	}
	withTransport := func(tlsOn bool) (map[string]any, error) {
		if t := tls(tlsOn, ""); t != nil {
			ob["tls"] = t
		}
		tr, err := transport()
		if tr != nil {
			ob["transport"] = tr
		}
		return ob, err
	}
	hops := func() {
		if ports := asText(p["ports"]); ports != "" {
			var list []string
			for _, r := range strings.FieldsFunc(ports, func(r rune) bool { return r == ',' || r == '/' }) {
				list = append(list, strings.Replace(strings.TrimSpace(r), "-", ":", 1))
			}
			ob["server_ports"] = list
		}
	}
	switch typ {
	case "vless":
		if enc := asText(p["encryption"]); enc != "" && enc != "none" {
			return nil, invalid("VLESS encryption %q is not supported", enc)
		}
		ob["type"], ob["uuid"] = "vless", asText(p["uuid"])
		if flow := asText(p["flow"]); flow != "" {
			ob["flow"] = flow
		}
		if enc := asText(p["packet-encoding"]); enc != "" {
			ob["packet_encoding"] = enc
		}
		return withTransport(flag("tls"))
	case "vmess":
		ob["type"], ob["uuid"] = "vmess", asText(p["uuid"])
		ob["security"] = orDefault(asText(p["cipher"]), "auto")
		if aid, ok := toInt(p["alterId"]); ok && aid > 0 {
			ob["alter_id"] = aid
		}
		return withTransport(flag("tls"))
	case "trojan":
		if len(obj(p, "ss-opts")) > 0 {
			return nil, invalid("Trojan over Shadowsocks is not supported")
		}
		ob["type"], ob["password"] = "trojan", asText(p["password"])
		return withTransport(true)
	case "ss", "shadowsocks":
		ob["type"], ob["method"], ob["password"] = "shadowsocks", strings.ToLower(asText(p["cipher"])), asText(p["password"])
		if flag("udp-over-tcp") {
			ob["udp_over_tcp"] = true
		}
		if plugin := asText(p["plugin"]); plugin != "" {
			o := obj(p, "plugin-opts")
			switch plugin {
			case "obfs":
				ob["plugin"] = "obfs-local"
				ob["plugin_opts"] = "obfs=" + asText(o["mode"]) + ";obfs-host=" + asText(o["host"])
			case "v2ray-plugin":
				opts := "mode=" + orDefault(asText(o["mode"]), "websocket")
				if host := asText(o["host"]); host != "" {
					opts += ";host=" + host
				}
				if path := asText(o["path"]); path != "" {
					opts += ";path=" + path
				}
				if on, _ := o["tls"].(bool); on {
					opts += ";tls"
				}
				ob["plugin"], ob["plugin_opts"] = "v2ray-plugin", opts
			default:
				return nil, invalid("Shadowsocks plugin %q is not supported", plugin)
			}
		}
		return ob, nil
	case "hysteria2", "hy2":
		ob["type"], ob["password"] = "hysteria2", asText(pickValue(p, "password", "auth"))
		ob["tls"] = tls(true, "h3")
		if obfs := asText(p["obfs"]); obfs != "" {
			ob["obfs"] = map[string]any{"type": obfs, "password": asText(p["obfs-password"])}
		}
		for key, field := range map[string]string{"up": "up_mbps", "down": "down_mbps"} {
			if n := mbps(p[key]); n > 0 {
				ob[field] = n
			}
		}
		hops()
		return ob, nil
	case "hysteria":
		if proto := asText(p["protocol"]); proto != "" && proto != "udp" {
			return nil, invalid("Hysteria protocol %q is not supported", proto)
		}
		ob["type"] = "hysteria"
		ob["tls"] = tls(true, "hysteria")
		if auth := asText(pickValue(p, "auth-str", "auth_str")); auth != "" {
			ob["auth_str"] = auth
		}
		if obfs := asText(p["obfs"]); obfs != "" {
			ob["obfs"] = obfs
		}
		for key, field := range map[string]string{"up": "up_mbps", "down": "down_mbps"} {
			if n := mbps(p[key]); n > 0 {
				ob[field] = n
			}
		}
		hops()
		return ob, nil
	case "tuic":
		if !empty(p["token"]) {
			return nil, invalid("TUIC v4 (a token) is not supported")
		}
		ob["type"], ob["uuid"], ob["password"] = "tuic", asText(p["uuid"]), asText(p["password"])
		ob["congestion_control"] = orDefault(asText(p["congestion-controller"]), "bbr")
		if mode := asText(p["udp-relay-mode"]); mode != "" {
			ob["udp_relay_mode"] = mode
		}
		if flag("reduce-rtt") {
			ob["zero_rtt_handshake"] = true
		}
		ob["tls"] = tls(true, "h3")
		return ob, nil
	case "anytls":
		ob["type"], ob["password"] = "anytls", asText(p["password"])
		ob["tls"] = tls(true, "")
		return ob, nil
	case "socks5":
		if flag("tls") {
			return nil, invalid("SOCKS5 over TLS is not supported")
		}
		ob["type"], ob["version"] = "socks", "5"
		if user := asText(p["username"]); user != "" {
			ob["username"], ob["password"] = user, asText(p["password"])
		}
		return ob, nil
	case "wireguard":
		return clashWireGuard(p)
	}
	return nil, fmt.Errorf("%w: Clash proxy type %q", ErrUnsupported, typ)
}

func clashWireGuard(p map[string]any) (map[string]any, error) {
	peer := p
	if peers, _ := p["peers"].([]any); len(peers) > 0 {
		if len(peers) != 1 {
			return nil, invalid("a WireGuard config with %d peers is not supported (one is)", len(peers))
		}
		peer, _ = peers[0].(map[string]any)
	}
	port, _ := strconv.Atoi(asText(peer["port"]))
	var address []string
	for _, k := range []string{"ip", "ipv6"} {
		if a := asText(p[k]); a != "" {
			address = append(address, a)
		}
	}
	raw := map[string]any{
		"type": "wireguard", "private_key": asText(p["private-key"]), "address": address, "mtu": p["mtu"],
		"peers": []any{map[string]any{
			"address": asText(peer["server"]), "port": port, "public_key": asText(peer["public-key"]),
			"pre_shared_key": asText(pickValue(peer, "pre-shared-key", "preshared-key")), "allowed_ips": peer["allowed-ips"],
			"persistent_keepalive_interval": p["persistent-keepalive"],
		}},
	}
	if a := obj(p, "amnezia-wg-option"); len(a) > 0 {
		raw["amnezia"] = a
	}
	return raw, nil
}

// pickValue is the first non-empty of m's keys.
func pickValue(m map[string]any, keys ...string) any {
	for _, k := range keys {
		if !empty(m[k]) {
			return m[k]
		}
	}
	return nil
}

// mbps reads Clash's speed: a number, or "30 Mbps".
func mbps(v any) int {
	if n, ok := toInt(v); ok {
		return n
	}
	s, _ := v.(string)
	n, _ := strconv.Atoi(strings.TrimSpace(strings.TrimSuffix(strings.ToLower(strings.TrimSpace(s)), "mbps")))
	return n
}

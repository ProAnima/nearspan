package links

import (
	"encoding/base64"
	"encoding/json"
	"fmt"
	"net"
	"net/url"
	"strconv"
	"strings"
)

// Format writes a route as the share link other apps (and Parse) read; for
// WireGuard and AmneziaWG that is the .conf text. A link says less than an
// outbound can: what links have no words for (multiplexing, speed limits) is
// left out.
func Format(r *Route) (string, error) {
	ob := r.Outbound
	host, _ := ob["server"].(string)
	port, _ := toInt(ob["server_port"])
	if port == 0 {
		// Port hopping without a main port: the first of the range.
		if hops, _ := toStrings(ob["server_ports"]); len(hops) > 0 {
			first, _, _ := strings.Cut(hops[0], ":")
			port, _ = strconv.Atoi(first)
		}
	}
	if host == "" || port < 1 || port > 65535 {
		return "", invalid("the route has no server")
	}
	str := func(k string) string { s, _ := ob[k].(string); return s }
	q := url.Values{}
	set := func(k, v string) {
		if v != "" {
			q.Set(k, v)
		}
	}
	link := func(scheme string, user *url.Userinfo) string {
		u := url.URL{Scheme: scheme, User: user, Host: net.JoinHostPort(host, strconv.Itoa(port)), RawQuery: q.Encode(),
			Fragment: strings.Join(strings.Fields(r.Label), " ")}
		return u.String()
	}
	tlsBlock, _ := ob["tls"].(map[string]any)
	switch r.Protocol() {
	case "vless":
		q.Set("encryption", "none")
		set("flow", str("flow"))
		set("packetEncoding", str("packet_encoding"))
		tlsQuery(q, tlsBlock, true)
		transportQuery(q, ob)
		return link("vless", url.User(str("uuid"))), nil
	case "trojan":
		tlsQuery(q, tlsBlock, true)
		transportQuery(q, ob)
		return link("trojan", url.User(str("password"))), nil
	case "vmess":
		return formatVMess(r, host, port), nil
	case "hysteria2":
		simpleTLSQuery(q, tlsBlock, "h3")
		if obfs, _ := ob["obfs"].(map[string]any); obfs != nil {
			set("obfs", asText(obfs["type"]))
			set("obfs-password", asText(obfs["password"]))
		}
		if hops, _ := toStrings(ob["server_ports"]); len(hops) > 0 {
			q.Set("mport", strings.ReplaceAll(strings.Join(hops, ","), ":", "-"))
		}
		var user *url.Userinfo
		if pw := str("password"); pw != "" {
			user = url.User(pw)
		}
		return link("hysteria2", user), nil
	case "hysteria":
		simpleTLSQuery(q, tlsBlock, "hysteria")
		if t, ok := tlsBlock["server_name"].(string); ok {
			q.Del("sni")
			set("peer", t)
		}
		set("auth", str("auth_str"))
		if n, _ := toInt(ob["up_mbps"]); n > 0 {
			q.Set("upmbps", strconv.Itoa(n))
		}
		if n, _ := toInt(ob["down_mbps"]); n > 0 {
			q.Set("downmbps", strconv.Itoa(n))
		}
		if obfs := str("obfs"); obfs != "" {
			q.Set("obfs", "xplus")
			q.Set("obfsParam", obfs)
		}
		return link("hysteria", nil), nil
	case "tuic":
		simpleTLSQuery(q, tlsBlock, "h3")
		set("congestion_control", str("congestion_control"))
		set("udp_relay_mode", str("udp_relay_mode"))
		return link("tuic", url.UserPassword(str("uuid"), str("password"))), nil
	case "anytls":
		simpleTLSQuery(q, tlsBlock, "")
		if utls, _ := tlsBlock["utls"].(map[string]any); flagOn(utls, "enabled") {
			set("fp", asText(utls["fingerprint"]))
		}
		return link("anytls", url.User(str("password"))), nil
	case "socks":
		var user *url.Userinfo
		if name := str("username"); name != "" {
			user = url.UserPassword(name, str("password"))
		}
		return link("socks5", user), nil
	case "http":
		var user *url.Userinfo
		if name := str("username"); name != "" {
			user = url.UserPassword(name, str("password"))
		}
		if flagOn(tlsBlock, "enabled") {
			return link("https", user), nil
		}
		return link("http", user), nil
	case "shadowsocks":
		userinfo := base64.RawURLEncoding.EncodeToString([]byte(str("method") + ":" + str("password")))
		s := "ss://" + userinfo + "@" + net.JoinHostPort(host, strconv.Itoa(port))
		if plugin := str("plugin"); plugin != "" {
			if opts := str("plugin_opts"); opts != "" {
				plugin += ";" + opts
			}
			s += "/?plugin=" + url.QueryEscape(plugin)
		}
		if label := strings.Join(strings.Fields(r.Label), " "); label != "" {
			s += "#" + url.PathEscape(label)
		}
		return s, nil
	case "amneziawg":
		return formatWireGuard(ob, host, port), nil
	}
	return "", fmt.Errorf("%w: %s", ErrUnsupported, r.Protocol())
}

func flagOn(m map[string]any, key string) bool { b, _ := m[key].(bool); return b }

// tlsQuery writes the TLS block as vless / trojan query keys.
func tlsQuery(q url.Values, t map[string]any, sayNone bool) {
	if !flagOn(t, "enabled") {
		if sayNone {
			q.Set("security", "none")
		}
		return
	}
	q.Set("security", "tls")
	if sni, _ := t["server_name"].(string); sni != "" {
		q.Set("sni", sni)
	}
	if flagOn(t, "insecure") {
		q.Set("allowInsecure", "1")
	}
	if alpn, _ := toStrings(t["alpn"]); len(alpn) > 0 {
		q.Set("alpn", strings.Join(alpn, ","))
	}
	if flagOn(t, "record_fragment") {
		q.Set("tls_record_fragment", "true")
	}
	if utls, _ := t["utls"].(map[string]any); flagOn(utls, "enabled") {
		if fp, _ := utls["fingerprint"].(string); fp != "" {
			q.Set("fp", fp)
		}
	}
	if reality, _ := t["reality"].(map[string]any); flagOn(reality, "enabled") {
		q.Set("security", "reality")
		if pbk, _ := reality["public_key"].(string); pbk != "" {
			q.Set("pbk", pbk)
		}
		if sid, _ := reality["short_id"].(string); sid != "" {
			q.Set("sid", sid)
		}
	}
}

// simpleTLSQuery writes the TLS of the QUIC protocols (and AnyTLS);
// defaultALPN is the one the parser assumes anyway.
func simpleTLSQuery(q url.Values, t map[string]any, defaultALPN string) {
	if sni, _ := t["server_name"].(string); sni != "" {
		q.Set("sni", sni)
	}
	if flagOn(t, "insecure") {
		q.Set("insecure", "1")
	}
	if alpn, _ := toStrings(t["alpn"]); len(alpn) > 0 && strings.Join(alpn, ",") != defaultALPN {
		q.Set("alpn", strings.Join(alpn, ","))
	}
}

// transportQuery writes the v2ray transport as query keys.
func transportQuery(q url.Values, ob map[string]any) {
	for k, v := range transportKeys(ob) {
		q.Set(k, v)
	}
}

func transportKeys(ob map[string]any) map[string]string {
	t, _ := ob["transport"].(map[string]any)
	typ, _ := t["type"].(string)
	out := map[string]string{"type": orDefault(typ, "tcp")}
	put := func(k, v string) {
		if v != "" {
			out[k] = v
		}
	}
	first := func(v any) string {
		list, _ := toStrings(v)
		if len(list) == 0 {
			return ""
		}
		return list[0]
	}
	path, _ := t["path"].(string)
	switch typ {
	case "ws":
		if n, _ := toInt(t["max_early_data"]); n > 0 && t["early_data_header_name"] == "Sec-WebSocket-Protocol" {
			path += "?ed=" + strconv.Itoa(n)
		}
		put("path", path)
		headers, _ := t["headers"].(map[string]any)
		put("host", first(headers["Host"]))
	case "grpc":
		put("serviceName", asText(t["service_name"]))
	case "httpupgrade":
		put("path", path)
		put("host", first(t["host"]))
	case "http":
		put("path", path)
		hosts, _ := toStrings(t["host"])
		put("host", strings.Join(hosts, ","))
	}
	return out
}

// formatVMess writes v2rayN's vmess://<base64 JSON>.
func formatVMess(r *Route, host string, port int) string {
	ob := r.Outbound
	v := map[string]string{
		"v": "2", "ps": r.Label, "add": host, "port": strconv.Itoa(port), "id": asText(ob["uuid"]),
		"aid": "0", "scy": orDefault(asText(ob["security"]), "auto"), "type": "none",
	}
	if aid, _ := toInt(ob["alter_id"]); aid > 0 {
		v["aid"] = strconv.Itoa(aid)
	}
	tr := transportKeys(ob)
	v["net"] = tr["type"]
	if v["net"] == "http" {
		v["net"] = "h2"
	}
	v["host"], v["path"] = tr["host"], tr["path"]
	if tr["type"] == "grpc" {
		v["path"] = tr["serviceName"]
	}
	q := url.Values{}
	tlsBlock, _ := ob["tls"].(map[string]any)
	tlsQuery(q, tlsBlock, false)
	v["tls"] = q.Get("security")
	for _, k := range []string{"sni", "alpn", "fp", "pbk", "sid", "allowInsecure"} {
		if s := q.Get(k); s != "" {
			v[k] = s
		}
	}
	data, _ := json.Marshal(v)
	return "vmess://" + base64.StdEncoding.EncodeToString(data)
}

// amneziaOrder is how AmneziaWG's own configs list the obfuscation.
var amneziaOrder = []string{"Jc", "Jmin", "Jmax", "S1", "S2", "S3", "S4", "H1", "H2", "H3", "H4", "I1", "I2", "I3", "I4", "I5"}

// formatWireGuard writes the .conf the WireGuard and AmneziaWG apps read
// (also from a QR code).
func formatWireGuard(ob map[string]any, host string, port int) string {
	var b strings.Builder
	line := func(k, v string) {
		if v != "" {
			b.WriteString(k + " = " + v + "\n")
		}
	}
	list := func(k string) string {
		l, _ := toStrings(ob[k])
		return strings.Join(l, ", ")
	}
	number := func(v any) string {
		if n, ok := toInt(v); ok && n > 0 {
			return strconv.Itoa(n)
		}
		return ""
	}
	b.WriteString("[Interface]\n")
	line("PrivateKey", asText(ob["private_key"]))
	line("Address", list("address"))
	line("MTU", number(ob["mtu"]))
	amnezia, _ := ob["amnezia"].(map[string]any)
	for _, k := range amneziaOrder {
		v := amnezia[strings.ToLower(k)]
		if s, ok := v.(string); ok {
			line(k, s)
		} else {
			line(k, number(v))
		}
	}
	b.WriteString("\n[Peer]\n")
	line("PublicKey", asText(ob["peer_public_key"]))
	line("PresharedKey", asText(ob["pre_shared_key"]))
	line("Endpoint", net.JoinHostPort(host, strconv.Itoa(port)))
	line("AllowedIPs", orDefault(list("allowed_ips"), "0.0.0.0/0, ::/0"))
	line("PersistentKeepalive", number(ob["persistent_keepalive_interval"]))
	return b.String()
}

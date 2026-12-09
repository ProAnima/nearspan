package links

import (
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"regexp"
	"strconv"
	"strings"
	"unicode/utf8"
)

// Entry is one route found in what the user pasted or a subscription
// returned.
type Entry struct {
	Route
	// Link is the route as a share link: the line it was read from, or, for
	// a route found in a config, one written from its outbound (it may say
	// less than the outbound does).
	Link string
	// Config marks a route found in a config (sing-box or Xray JSON, Clash
	// YAML): its checked Outbound is what to keep, not the link.
	Config bool
}

const (
	maxImportSize = 4 << 20
	maxEntries    = 256
)

var clashProxies = regexp.MustCompile(`(?m)^proxies\s*:`)

// Import reads everything routes come in: share links one per line, a
// WireGuard / AmneziaWG .conf, a sing-box (Hiddify) or Xray JSON config, a
// Clash / Mihomo YAML config, or base64 of any of them (a subscription).
// Lines and outbounds it cannot use are skipped; it fails only when nothing
// usable is found - with ErrUnsupported when nothing was even recognised,
// with what was wrong otherwise.
func Import(text string) ([]Entry, error) {
	return importText(text, true)
}

func importText(text string, mayDecode bool) ([]Entry, error) {
	text = strings.TrimSpace(strings.TrimPrefix(text, string(rune(0xFEFF))))
	switch {
	case text == "":
		return nil, ErrUnsupported
	case len(text) > maxImportSize:
		return nil, invalid("the input is too long")
	case !utf8.ValidString(text):
		return nil, ErrUnsupported
	}
	var (
		entries []Entry
		err     error
	)
	switch {
	case text[0] == '{', text[0] == '[' && json.Valid([]byte(text)):
		entries, err = importJSON([]byte(text))
	case IsWireGuardConf(text):
		var r *Route
		if r, err = ParseStrict(text); err == nil {
			entries = []Entry{{Route: *r, Link: text}}
		}
	case clashProxies.MatchString(text):
		entries, err = importClash([]byte(text))
	default:
		if mayDecode && !strings.Contains(text, "://") {
			if decoded, derr := DecodeBase64(text); derr == nil {
				return importText(string(decoded), false)
			}
		}
		entries, err = importLines(text)
	}
	if len(entries) == 0 {
		if err == nil {
			err = ErrUnsupported
		}
		return nil, err
	}
	if len(entries) > maxEntries {
		entries = entries[:maxEntries]
	}
	return entries, nil
}

// better keeps the more telling of two errors: what was wrong with a route
// says more than "this is not a route".
func better(have, next error) error {
	if have == nil || (errors.Is(have, ErrUnsupported) && !errors.Is(next, ErrUnsupported)) {
		return next
	}
	return have
}

func importLines(text string) ([]Entry, error) {
	var (
		entries []Entry
		first   error
	)
	for _, line := range strings.FieldsFunc(text, func(r rune) bool { return r == '\n' || r == '\r' }) {
		line = strings.TrimSpace(line)
		if line == "" {
			continue
		}
		r, err := ParseStrict(line)
		if err != nil {
			first = better(first, err)
			continue
		}
		entries = append(entries, Entry{Route: *r, Link: line})
	}
	return entries, first
}

// configEntry checks an outbound in sing-box's format and makes it a route.
func configEntry(label string, raw map[string]any) (Entry, error) {
	ob, err := Sanitize(raw)
	if err != nil {
		return Entry{}, err
	}
	label = cleanLabel(label)
	if label == "" {
		server, _ := ob["server"].(string)
		port, _ := ob["server_port"].(int)
		label = net.JoinHostPort(server, strconv.Itoa(port))
	}
	e := Entry{Route: Route{Label: label, Outbound: ob}, Config: true}
	e.Link, _ = Format(&e.Route)
	return e, nil
}

// hiddifyIndex is the " § 2" Hiddify appends to the tags of a profile.
var hiddifyIndex = regexp.MustCompile(`\s*§\s*\d+\s*$`)

func cleanLabel(label string) string {
	label = hiddifyIndex.ReplaceAllString(label, "")
	label = strings.Join(strings.Fields(label), " ")
	if r := []rune(label); len(r) > 80 {
		label = string(r[:80])
	}
	return label
}

// importJSON reads a sing-box or an Xray / V2Ray config (or a list of
// configs or of outbounds): every proxy outbound becomes a route.
func importJSON(data []byte) ([]Entry, error) {
	var doc any
	if err := json.Unmarshal(data, &doc); err != nil {
		return nil, invalid("the config is not valid JSON")
	}
	var (
		entries []Entry
		first   error
	)
	add := func(label string, raw map[string]any, convert func(map[string]any) (map[string]any, error)) {
		if convert != nil {
			converted, err := convert(raw)
			if err != nil {
				first = better(first, named(label, err))
				return
			}
			raw = converted
		}
		e, err := configEntry(label, raw)
		if err != nil {
			first = better(first, named(label, err))
			return
		}
		entries = append(entries, e)
	}
	var walk func(v any, depth int)
	walk = func(v any, depth int) {
		switch x := v.(type) {
		case []any:
			if depth > 1 {
				return
			}
			for _, item := range x {
				walk(item, depth+1)
			}
		case map[string]any:
			outbounds, _ := x["outbounds"].([]any)
			endpoints, _ := x["endpoints"].([]any)
			if _, isConfig := x["outbounds"]; !isConfig && len(endpoints) == 0 {
				// A bare outbound, pasted on its own or in a list.
				outbounds = []any{x}
			}
			remarks, _ := x["remarks"].(string)
			proxies := 0
			for _, o := range outbounds {
				if m, ok := o.(map[string]any); ok && xrayProxy(m) {
					proxies++
				}
			}
			for _, o := range append(outbounds, endpoints...) {
				m, ok := o.(map[string]any)
				if !ok {
					continue
				}
				tag, _ := m["tag"].(string)
				if _, xray := m["protocol"]; xray {
					if !xrayProxy(m) {
						continue
					}
					// v2rayN names the config, not its "proxy" outbound.
					if remarks != "" && proxies == 1 {
						tag = remarks
					}
					add(tag, m, xrayOutbound)
					continue
				}
				switch typ, _ := m["type"].(string); typ {
				case "direct", "block", "dns", "selector", "urltest", "tailscale":
				case "":
					first = better(first, ErrUnsupported)
				default:
					add(tag, m, nil)
				}
			}
		}
	}
	walk(doc, 0)
	return entries, first
}

func named(label string, err error) error {
	var inv *InvalidError
	if label == "" || !errors.As(err, &inv) {
		return err
	}
	return invalid("%q: %s", label, inv.msg)
}

// xrayProxy reports whether an Xray outbound is a proxy (not freedom,
// blackhole, dns or loopback).
func xrayProxy(o map[string]any) bool {
	switch p, _ := o["protocol"].(string); strings.ToLower(p) {
	case "", "freedom", "blackhole", "dns", "loopback":
		return false
	}
	return true
}

// xrayOutbound rewrites an Xray / V2Ray outbound ("protocol", "settings",
// "streamSettings") in sing-box's format; Sanitize checks the result.
func xrayOutbound(o map[string]any) (map[string]any, error) {
	protocol, _ := o["protocol"].(string)
	protocol = strings.ToLower(protocol)
	if len(obj(o, "proxySettings")) > 0 {
		return nil, invalid("%q is not allowed in an imported route", "proxySettings")
	}
	if s, _ := o["sendThrough"].(string); s != "" && s != "0.0.0.0" && s != "::" {
		return nil, invalid("%q is not allowed in an imported route", "sendThrough")
	}
	stream := obj(o, "streamSettings")
	for _, k := range []string{"dialerProxy", "interface", "mark"} {
		if !empty(obj(stream, "sockopt")[k]) {
			return nil, invalid("%q is not allowed in an imported route", "sockopt."+k)
		}
	}
	settings := obj(o, "settings")
	// The server is in vnext[0] / servers[0], or (newer Xray) in settings.
	server, user := settings, settings
	for _, key := range []string{"vnext", "servers"} {
		if list, _ := settings[key].([]any); len(list) > 0 {
			if m, ok := list[0].(map[string]any); ok {
				server, user = m, m
			}
		}
	}
	if list, _ := server["users"].([]any); len(list) > 0 {
		if m, ok := list[0].(map[string]any); ok {
			user = m
		}
	}
	ob := map[string]any{"server": asText(server["address"]), "server_port": server["port"]}
	if s, ok := server["port"].(string); ok {
		ob["server_port"], _ = strconv.Atoi(s)
	}
	switch protocol {
	case "vless":
		if enc := asText(user["encryption"]); enc != "" && enc != "none" {
			return nil, invalid("VLESS encryption %q is not supported", enc)
		}
		ob["type"], ob["uuid"] = "vless", asText(user["id"])
		if flow := strings.TrimSuffix(asText(user["flow"]), "-udp443"); flow != "" {
			ob["flow"] = flow
		}
	case "vmess":
		ob["type"], ob["uuid"] = "vmess", asText(user["id"])
		ob["security"] = orDefault(asText(user["security"]), "auto")
		if aid, ok := toInt(user["alterId"]); ok && aid > 0 {
			ob["alter_id"] = aid
		}
	case "trojan":
		ob["type"], ob["password"] = "trojan", asText(server["password"])
	case "shadowsocks":
		ob["type"], ob["method"], ob["password"] = "shadowsocks", strings.ToLower(asText(server["method"])), asText(server["password"])
		if uot, _ := server["uot"].(bool); uot {
			ob["udp_over_tcp"] = true
		}
	case "socks":
		ob["type"], ob["version"] = "socks", "5"
		if u := asText(user["user"]); u != "" {
			ob["username"], ob["password"] = u, asText(user["pass"])
		}
	case "wireguard":
		return xrayWireGuard(settings)
	default:
		return nil, fmt.Errorf("%w: Xray protocol %q", ErrUnsupported, protocol)
	}
	if protocol == "shadowsocks" || protocol == "socks" {
		if n := asText(stream["network"]); (n != "" && n != "tcp" && n != "raw") || !plainSecurity(stream) {
			return nil, invalid("%s over a transport or TLS is not supported", protocol)
		}
		return ob, nil
	}
	host := asText(ob["server"])
	if t, err := xrayTLS(stream, host); err != nil {
		return nil, err
	} else if t != nil {
		ob["tls"] = t
	}
	if tr, err := xrayTransport(stream); err != nil {
		return nil, err
	} else if tr != nil {
		ob["transport"] = tr
	}
	return ob, nil
}

func plainSecurity(stream map[string]any) bool {
	s := strings.ToLower(asText(stream["security"]))
	return s == "" || s == "none"
}

func xrayTLS(stream map[string]any, host string) (map[string]any, error) {
	security := strings.ToLower(asText(stream["security"]))
	switch security {
	case "", "none":
		return nil, nil
	case "tls":
		s := obj(stream, "tlsSettings")
		t := map[string]any{"enabled": true, "server_name": orDefault(asText(s["serverName"]), host)}
		if insecure, _ := s["allowInsecure"].(bool); insecure {
			t["insecure"] = true
		}
		if alpn, ok := toStrings(s["alpn"]); ok && len(alpn) > 0 {
			t["alpn"] = alpn
		}
		if fp := asText(s["fingerprint"]); fp != "" {
			t["utls"] = map[string]any{"enabled": true, "fingerprint": fp}
		}
		return t, nil
	case "reality":
		s := obj(stream, "realitySettings")
		pbk := orDefault(asText(s["publicKey"]), asText(s["password"]))
		if pbk == "" {
			return nil, invalid("REALITY has no public key")
		}
		reality := map[string]any{"enabled": true, "public_key": pbk}
		if sid := asText(s["shortId"]); sid != "" {
			reality["short_id"] = sid
		}
		return map[string]any{
			"enabled": true, "server_name": orDefault(asText(s["serverName"]), host), "reality": reality,
			"utls": map[string]any{"enabled": true, "fingerprint": orDefault(asText(s["fingerprint"]), "chrome")},
		}, nil
	}
	return nil, invalid("security %q is not supported", security)
}

func xrayTransport(stream map[string]any) (map[string]any, error) {
	network := strings.ToLower(asText(stream["network"]))
	switch network {
	case "", "tcp", "raw":
		header := obj(obj(stream, orDefault(pick(stream, "rawSettings", "tcpSettings"), "tcpSettings")), "header")
		if asText(header["type"]) != "http" {
			return nil, nil
		}
		// TCP dressed as HTTP/1.1 is sing-box's "http" transport without TLS.
		req := obj(header, "request")
		t := map[string]any{"type": "http"}
		if hosts, ok := toStrings(obj(req, "headers")["Host"]); ok && len(hosts) > 0 {
			t["host"] = hosts
		}
		if paths, ok := toStrings(req["path"]); ok && len(paths) > 0 {
			t["path"] = paths[0]
		}
		return t, nil
	case "ws", "websocket":
		s := obj(stream, "wsSettings")
		t := map[string]any{"type": "ws"}
		wsPath(t, orDefault(asText(s["path"]), "/"))
		host := asText(s["host"])
		if host == "" {
			if hosts, ok := toStrings(obj(s, "headers")["Host"]); ok && len(hosts) > 0 {
				host = hosts[0]
			}
		}
		if host != "" {
			t["headers"] = map[string]any{"Host": host}
		}
		return t, nil
	case "grpc", "gun":
		return map[string]any{"type": "grpc", "service_name": asText(obj(stream, "grpcSettings")["serviceName"])}, nil
	case "httpupgrade":
		s := obj(stream, "httpupgradeSettings")
		t := map[string]any{"type": "httpupgrade", "path": orDefault(asText(s["path"]), "/")}
		if host := asText(s["host"]); host != "" {
			t["host"] = host
		}
		return t, nil
	case "http", "h2":
		s := obj(stream, "httpSettings")
		t := map[string]any{"type": "http", "path": orDefault(asText(s["path"]), "/")}
		if hosts, ok := toStrings(s["host"]); ok && len(hosts) > 0 {
			t["host"] = hosts
		}
		return t, nil
	}
	return nil, invalid("transport %q is not supported", network)
}

// wsPath sets a WebSocket path; Xray's "?ed=2048" in it is early data sent
// in the Sec-WebSocket-Protocol header.
func wsPath(t map[string]any, path string) {
	if i := strings.Index(path, "?ed="); i >= 0 {
		if n, err := strconv.Atoi(path[i+len("?ed="):]); err == nil && n > 0 {
			t["max_early_data"], t["early_data_header_name"] = n, "Sec-WebSocket-Protocol"
			path = path[:i]
		}
	}
	t["path"] = orDefault(path, "/")
}

func xrayWireGuard(settings map[string]any) (map[string]any, error) {
	peers, _ := settings["peers"].([]any)
	if len(peers) != 1 {
		return nil, invalid("a WireGuard config with %d peers is not supported (one is)", len(peers))
	}
	p, _ := peers[0].(map[string]any)
	host, portText, err := net.SplitHostPort(asText(p["endpoint"]))
	port, perr := strconv.Atoi(portText)
	if err != nil || perr != nil {
		return nil, invalid("WireGuard config: bad Endpoint %q", asText(p["endpoint"]))
	}
	peer := map[string]any{"address": host, "port": port, "public_key": asText(p["publicKey"]),
		"pre_shared_key": asText(p["preSharedKey"]), "allowed_ips": p["allowedIPs"], "persistent_keepalive_interval": p["keepAlive"]}
	return map[string]any{"type": "wireguard", "private_key": asText(settings["secretKey"]), "address": settings["address"],
		"mtu": settings["mtu"], "peers": []any{peer}}, nil
}

func obj(m map[string]any, key string) map[string]any {
	sub, _ := m[key].(map[string]any)
	return sub
}

// pick is the first of keys that m has.
func pick(m map[string]any, keys ...string) string {
	for _, k := range keys {
		if _, ok := m[k]; ok {
			return k
		}
	}
	return ""
}

// asText reads a string that some writers give as a number.
func asText(v any) string {
	switch x := v.(type) {
	case string:
		return strings.TrimSpace(x)
	case int:
		return strconv.Itoa(x)
	case float64:
		return strconv.FormatFloat(x, 'f', -1, 64)
	}
	return ""
}

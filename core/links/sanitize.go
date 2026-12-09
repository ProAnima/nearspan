package links

import (
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"net/netip"
	"sort"
	"strconv"
	"strings"
	"time"
)

// InvalidError is a route that was recognised but cannot be used: a field
// that an imported config must not set, a missing key, a bad value.
type InvalidError struct{ msg string }

func (e *InvalidError) Error() string { return e.msg }

func invalid(format string, args ...any) error {
	return &InvalidError{msg: fmt.Sprintf(format, args...)}
}

// Field kinds of the whitelist. A map value in a schema is either one of
// these or a nested schema.
type kind int

const (
	kStr       kind = iota // a string
	kInt                   // a whole number
	kBool                  // true / false
	kList                  // a string or a list of strings
	kDur                   // a duration ("30s"); dropped when it is not one
	kHeaders               // HTTP headers: name -> value(s)
	kNetwork               // "tcp", "udp" or both
	kUoT                   // udp_over_tcp: a bool or {enabled, version}
	kTransport             // a v2ray transport: its fields depend on its type
	kPEM                   // certificates in PEM, as one string or line by line
	kLines                 // printable text over several lines (an ECH config)
)

type schema map[string]any

var (
	tlsSchema = schema{
		"enabled": kBool, "disable_sni": kBool, "server_name": kStr, "insecure": kBool, "alpn": kList,
		"min_version": kStr, "max_version": kStr, "cipher_suites": kList,
		"certificate": kPEM, "certificate_public_key_sha256": kList,
		"fragment": kBool, "fragment_fallback_delay": kDur, "record_fragment": kBool,
		"ech":     schema{"enabled": kBool, "config": kLines},
		"utls":    schema{"enabled": kBool, "fingerprint": kStr},
		"reality": schema{"enabled": kBool, "public_key": kStr, "short_id": kStr},
	}
	multiplexSchema = schema{
		"enabled": kBool, "protocol": kStr, "max_connections": kInt, "min_streams": kInt, "max_streams": kInt,
		"padding": kBool, "brutal": schema{"enabled": kBool, "up_mbps": kInt, "down_mbps": kInt},
	}
	// A transport's fields depend on its type: sing-box refuses the ones of
	// another type.
	transportSchemas = map[string]schema{
		"http": {"host": kList, "path": kStr, "method": kStr, "headers": kHeaders, "idle_timeout": kDur,
			"ping_timeout": kDur},
		"ws":          {"path": kStr, "headers": kHeaders, "max_early_data": kInt, "early_data_header_name": kStr},
		"quic":        {},
		"grpc":        {"service_name": kStr, "idle_timeout": kDur, "ping_timeout": kDur, "permit_without_stream": kBool},
		"httpupgrade": {"host": kStr, "path": kStr, "headers": kHeaders},
	}
	amneziaSchema = schema{
		"jc": kInt, "jmin": kInt, "jmax": kInt, "s1": kInt, "s2": kInt, "s3": kInt, "s4": kInt,
		"h1": kStr, "h2": kStr, "h3": kStr, "h4": kStr,
		"i1": kStr, "i2": kStr, "i3": kStr, "i4": kStr, "i5": kStr,
	}
)

// outboundSchemas is the whitelist: for every kind of route, the sing-box
// outbound fields an imported config may set. Everything about how the
// connection leaves this machine (detour, bind_interface, routing_mark, the
// resolver) is ours to decide and is not here.
var outboundSchemas = map[string]schema{
	"vless": {
		"uuid": kStr, "flow": kStr, "network": kNetwork, "tls": tlsSchema, "multiplex": multiplexSchema,
		"transport": kTransport, "packet_encoding": kStr,
	},
	"vmess": {
		"uuid": kStr, "security": kStr, "alter_id": kInt, "global_padding": kBool, "authenticated_length": kBool,
		"network": kNetwork, "tls": tlsSchema, "packet_encoding": kStr, "multiplex": multiplexSchema,
		"transport": kTransport,
	},
	"trojan": {
		"password": kStr, "network": kNetwork, "tls": tlsSchema, "multiplex": multiplexSchema,
		"transport": kTransport,
	},
	"shadowsocks": {
		"method": kStr, "password": kStr, "plugin": kStr, "plugin_opts": kStr, "network": kNetwork,
		"udp_over_tcp": kUoT, "multiplex": multiplexSchema,
	},
	"hysteria2": {
		"server_ports": kList, "hop_interval": kDur, "hop_interval_max": kDur, "up_mbps": kInt, "down_mbps": kInt,
		"obfs":     schema{"type": kStr, "password": kStr, "min_packet_size": kInt, "max_packet_size": kInt},
		"password": kStr, "network": kNetwork, "tls": tlsSchema, "bbr_profile": kStr,
	},
	"hysteria": {
		"server_ports": kList, "hop_interval": kDur, "up": kStr, "up_mbps": kInt, "down": kStr, "down_mbps": kInt,
		"obfs": kStr, "auth": kStr, "auth_str": kStr, "recv_window_conn": kInt, "recv_window": kInt,
		"disable_mtu_discovery": kBool, "network": kNetwork, "tls": tlsSchema,
	},
	"tuic": {
		"uuid": kStr, "password": kStr, "congestion_control": kStr, "udp_relay_mode": kStr, "udp_over_stream": kBool,
		"zero_rtt_handshake": kBool, "heartbeat": kDur, "network": kNetwork, "tls": tlsSchema,
	},
	"anytls": {
		"password": kStr, "idle_session_check_interval": kDur, "idle_session_timeout": kDur, "min_idle_session": kInt,
		"tls": tlsSchema,
	},
	"socks": {
		"version": kStr, "username": kStr, "password": kStr, "network": kNetwork, "udp_over_tcp": kUoT,
	},
	// An HTTP proxy (CONNECT). No path and no headers: those would be a
	// request of the config's choosing.
	"http": {
		"username": kStr, "password": kStr, "tls": tlsSchema,
	},
	"amneziawg": {
		"address": kList, "private_key": kStr, "peer_public_key": kStr, "pre_shared_key": kStr, "allowed_ips": kList,
		"persistent_keepalive_interval": kInt, "mtu": kInt, "amnezia": amneziaSchema,
	},
}

// forbiddenFields make a route leave this machine some other way than the
// app decided, or make sing-box read a file: an imported config naming one
// is refused rather than quietly changed (without its detour a chained
// route would go somewhere else than its author meant).
var forbiddenFields = map[string]bool{
	"detour": true, "bind_interface": true, "inet4_bind_address": true, "inet6_bind_address": true,
	"routing_mark": true, "netns": true,
}

func forbidden(key string) bool {
	return forbiddenFields[key] || strings.HasSuffix(key, "_path")
}

// enums are the values sing-box accepts for the fields it checks only when
// it starts: a wrong one here would stop the whole VPN, not just the route.
var enums = map[string][]string{
	// The method goes into the request line as it is, and the header's name
	// into the request: only the values the transports are used with.
	"transport.method":                 {"GET", "PUT", "POST"},
	"transport.early_data_header_name": {"Sec-WebSocket-Protocol"},
	// The two plugins sing-box has built in (it starts no programs).
	"shadowsocks.plugin":      {"obfs-local", "v2ray-plugin"},
	"multiplex.protocol":      {"h2mux", "smux", "yamux"},
	"vmess.security":          {"auto", "none", "zero", "aes-128-cfb", "aes-128-gcm", "chacha20-poly1305"},
	"vless.packet_encoding":   {"", "packetaddr", "xudp"},
	"vmess.packet_encoding":   {"", "packetaddr", "xudp"},
	"vless.flow":              {"", "xtls-rprx-vision"},
	"tuic.congestion_control": {"cubic", "new_reno", "bbr"},
	"tuic.udp_relay_mode":     {"native", "quic"},
	"socks.version":           {"4", "4a", "5"},
	"hysteria2.bbr_profile":   {"standard", "conservative", "aggressive"},
	"obfs.type":               {"salamander", "gecko"},
	"tls.min_version":         {"1.0", "1.1", "1.2", "1.3"},
	"tls.max_version":         {"1.0", "1.1", "1.2", "1.3"},
	"utls.fingerprint": {"chrome", "firefox", "edge", "safari", "360", "qq", "ios", "android", "random", "randomized",
		"chrome_psk", "chrome_psk_shuffle", "chrome_padding_psk_shuffle", "chrome_pq", "chrome_pq_psk"},
}

// Sanitize checks an outbound that came from somebody else's config (in
// sing-box's format) and returns a clean copy to hand to sing-box: only the
// whitelisted fields of a supported proxy type, with the types sing-box
// expects. A field of forbiddenFields fails it; other unknown fields are
// left out. The result has no tag. Sanitizing a result again changes nothing.
func Sanitize(raw map[string]any) (map[string]any, error) {
	typ, _ := raw["type"].(string)
	if typ == "wireguard" {
		return wireGuardOutbound(raw)
	}
	sch, ok := outboundSchemas[typ]
	if !ok {
		return nil, fmt.Errorf("%w: outbound type %q", ErrUnsupported, typ)
	}
	out, err := clean(raw, sch, typ)
	if err != nil {
		return nil, err
	}
	out["type"] = typ
	server, _ := raw["server"].(string)
	server = strings.TrimSpace(server)
	// A host name or an address; an IPv6 zone ("%eth0") would pick the
	// interface, which is not a config's to pick.
	if _, err := netip.ParseAddr(server); !hostPattern.MatchString(server) && (err != nil || strings.Contains(server, "%")) {
		return nil, invalid("%s: the server address is missing or malformed", typ)
	}
	out["server"] = server
	port, portOK := toInt(raw["server_port"])
	_, hops := out["server_ports"]
	switch {
	case portOK && port >= 1 && port <= 65535:
		out["server_port"] = port
	case portOK && port != 0, !hops:
		return nil, invalid("%s: the server port is missing or out of range", typ)
	}
	if err := checkOutbound(typ, out); err != nil {
		return nil, err
	}
	if typ == "shadowsocks" {
		plugin, _ := out["plugin"].(string)
		opts, _ := out["plugin_opts"].(string)
		delete(out, "plugin_opts")
		if plugin != "" {
			if opts, err = pluginOptions(plugin, opts); err != nil {
				return nil, err
			}
			if opts != "" {
				out["plugin_opts"] = opts
			}
		}
	}
	if err := Vet(out); err != nil {
		return nil, err
	}
	return out, nil
}

// checkOutbound is what the whitelist cannot say: the keys a route cannot
// work without.
func checkOutbound(typ string, ob map[string]any) error {
	need := func(keys ...string) error {
		for _, k := range keys {
			if s, _ := ob[k].(string); s == "" {
				return invalid("%s: %s is missing", typ, k)
			}
		}
		return nil
	}
	tlsOn := func() bool {
		t, _ := ob["tls"].(map[string]any)
		on, _ := t["enabled"].(bool)
		return on
	}
	switch typ {
	case "vless", "vmess":
		return need("uuid")
	case "trojan":
		if !tlsOn() {
			return invalid("trojan: TLS is required")
		}
		return need("password")
	case "shadowsocks":
		if err := need("method", "password"); err != nil {
			return err
		}
		if !ssMethods[ob["method"].(string)] {
			return invalid("shadowsocks: method %q is not supported", ob["method"])
		}
	case "hysteria2", "anytls":
		if !tlsOn() {
			return invalid("%s: TLS is required", typ)
		}
	case "hysteria":
		if !tlsOn() {
			return invalid("hysteria: TLS is required")
		}
		// sing-box refuses Hysteria without both speeds.
		for k, d := range map[string]int{"up": 50, "down": 100} {
			_, text := ob[k]
			if n, _ := ob[k+"_mbps"].(int); n <= 0 && !text {
				ob[k+"_mbps"] = d
			}
		}
	case "tuic":
		if !tlsOn() {
			return invalid("tuic: TLS is required")
		}
		return need("uuid")
	case "amneziawg":
		return checkWireGuard(ob)
	}
	return nil
}

func clean(raw map[string]any, sch schema, where string) (map[string]any, error) {
	out := map[string]any{}
	keys := make([]string, 0, len(raw))
	for k := range raw {
		keys = append(keys, k)
	}
	sort.Strings(keys)
	for _, key := range keys {
		value := raw[key]
		if forbidden(key) {
			if empty(value) {
				continue
			}
			return nil, invalid("%s: %q is not allowed in an imported route", where, key)
		}
		spec, ok := sch[key]
		if !ok || value == nil {
			continue
		}
		path := where + "." + key
		if spec == kTransport {
			m, ok := value.(map[string]any)
			if !ok {
				return nil, invalid("%s must be an object", path)
			}
			typ, _ := m["type"].(string)
			sub, ok := transportSchemas[typ]
			if !ok {
				return nil, invalid("transport %q is not supported", typ)
			}
			c, err := clean(m, sub, key)
			if err != nil {
				return nil, err
			}
			c["type"] = typ
			out[key] = c
			continue
		}
		if sub, ok := spec.(schema); ok {
			m, ok := value.(map[string]any)
			if !ok {
				return nil, invalid("%s must be an object", path)
			}
			c, err := clean(m, sub, key)
			if err != nil {
				return nil, err
			}
			if key == "obfs" && c["type"] != "gecko" {
				delete(c, "min_packet_size")
				delete(c, "max_packet_size")
			}
			if len(c) > 0 {
				out[key] = c
			}
			continue
		}
		rule := where + "." + key
		v, keep, err := coerce(spec.(kind), value, rule, path)
		if err != nil {
			return nil, err
		}
		if !keep {
			continue
		}
		allowed, listed := enums[rule]
		if s, isString := v.(string); isString {
			if rule == "transport.method" {
				s = strings.ToUpper(s)
				v = s
			}
			// An empty string says nothing, except where "" is a choice.
			if s == "" && !(listed && contains(allowed, "")) {
				continue
			}
			if listed && !contains(allowed, s) {
				return nil, invalid("%s: %q is not supported", path, short(s))
			}
			if err := checkFormat(s, rule, path); err != nil {
				return nil, err
			}
		}
		if list, isList := v.([]string); isList {
			for _, item := range list {
				if err := checkFormat(item, rule, path); err != nil {
					return nil, err
				}
			}
		}
		out[key] = v
	}
	return out, nil
}

func contains(list []string, s string) bool {
	for _, x := range list {
		if x == s {
			return true
		}
	}
	return false
}

func empty(v any) bool {
	switch x := v.(type) {
	case nil:
		return true
	case string:
		return x == ""
	case bool:
		return !x
	case float64:
		return x == 0
	case int:
		return x == 0
	}
	return false
}

// coerce checks one value and gives it the type sing-box expects. rule is
// the field's name in the tables of values.go ("tls.alpn"), path is where it
// is, for the error.
func coerce(k kind, v any, rule, path string) (any, bool, error) {
	switch k {
	case kStr:
		s, ok := v.(string)
		if !ok {
			return nil, false, invalid("%s must be a string", path)
		}
		if err := checkString(s, path); err != nil {
			return nil, false, err
		}
		return s, true, nil
	case kInt:
		n, ok := toInt(v)
		if !ok {
			return nil, false, invalid("%s must be a whole number", path)
		}
		if err := checkNumber(n, rule, path); err != nil {
			return nil, false, err
		}
		return n, true, nil
	case kBool:
		b, ok := v.(bool)
		if !ok {
			return nil, false, invalid("%s must be true or false", path)
		}
		return b, true, nil
	case kList:
		list, ok := toStrings(v)
		if !ok || len(list) > maxListLen {
			return nil, false, invalid("%s must be a string or a short list of strings", path)
		}
		for _, item := range list {
			if err := checkString(item, path); err != nil {
				return nil, false, err
			}
		}
		return list, len(list) > 0, nil
	case kPEM, kLines:
		list, ok := toStrings(v)
		if !ok || len(list) > 4096 || len(strings.Join(list, "\n")) > 256<<10 {
			return nil, false, invalid("%s must be a string or a list of strings", path)
		}
		if len(list) == 0 {
			return nil, false, nil
		}
		if (k == kPEM && !isCertificates(list)) || (k == kLines && !isPEMText(list)) {
			return nil, false, invalid("%s is not valid PEM", path)
		}
		return list, true, nil
	case kDur:
		// What is not a duration at all is left out (sing-box has its own
		// default); one out of bounds is somebody trying something.
		s, ok := v.(string)
		if !ok {
			return nil, false, nil
		}
		d, err := time.ParseDuration(s)
		if err != nil {
			return nil, false, nil
		}
		if err := checkDuration(d, rule, path); err != nil {
			return nil, false, err
		}
		return s, true, nil
	case kHeaders:
		m, ok := v.(map[string]any)
		if !ok {
			return nil, false, invalid("%s must be an object", path)
		}
		headers := map[string]any{}
		for name, hv := range m {
			canonical, known := headerNames[strings.ToLower(name)]
			if !known {
				return nil, false, invalid("%s: the header %q is not one a route may set", path, short(name))
			}
			list, ok := toStrings(hv)
			if !ok || len(list) > maxListLen {
				return nil, false, invalid("%s: bad header %q", path, canonical)
			}
			for _, item := range list {
				if err := checkString(item, path+"."+canonical); err != nil {
					return nil, false, err
				}
				if canonical == "Host" && !hostPortPattern.MatchString(item) {
					return nil, false, invalid("%s: bad header %q", path, canonical)
				}
			}
			if len(list) > 0 {
				headers[canonical] = list
			}
		}
		return headers, len(headers) > 0, nil
	case kNetwork:
		list, ok := toStrings(v)
		if !ok {
			return nil, false, invalid("%s must be tcp or udp", path)
		}
		for _, n := range list {
			if n != "tcp" && n != "udp" {
				return nil, false, invalid("%s: %q is not tcp or udp", path, n)
			}
		}
		// Both (or none) is sing-box's default.
		if len(list) != 1 {
			return nil, false, nil
		}
		return list[0], true, nil
	case kUoT:
		switch x := v.(type) {
		case bool:
			return x, x, nil
		case map[string]any:
			on, _ := x["enabled"].(bool)
			if !on {
				return nil, false, nil
			}
			if n, ok := toInt(x["version"]); ok && (n == 1 || n == 2) {
				return map[string]any{"enabled": true, "version": n}, true, nil
			}
			return true, true, nil
		}
		return nil, false, invalid("%s must be true, false or an object", path)
	}
	return nil, false, nil
}

func toInt(v any) (int, bool) {
	switch x := v.(type) {
	case int:
		return x, true
	case int64:
		return int(x), true
	case uint64:
		return int(x), x < 1<<31
	case float64:
		if x != float64(int(x)) {
			return 0, false
		}
		return int(x), true
	case json.Number:
		n, err := strconv.Atoi(x.String())
		return n, err == nil
	}
	return 0, false
}

func toStrings(v any) ([]string, bool) {
	switch x := v.(type) {
	case string:
		if x == "" {
			return nil, true
		}
		return []string{x}, true
	case []string:
		return x, true
	case []any:
		out := make([]string, 0, len(x))
		for _, item := range x {
			s, ok := item.(string)
			if !ok {
				return nil, false
			}
			out = append(out, s)
		}
		return out, true
	}
	return nil, false
}

// wireGuardOutbound turns sing-box's WireGuard (the endpoint with peers, or
// the older outbound with the peer's fields beside it) into our "amneziawg"
// outbound, through the same checks as a .conf.
func wireGuardOutbound(raw map[string]any) (map[string]any, error) {
	for k, v := range raw {
		if forbidden(k) && !empty(v) {
			return nil, invalid("wireguard: %q is not allowed in an imported route", k)
		}
	}
	if sys, _ := raw["system"].(bool); sys {
		return nil, invalid("wireguard: a system interface is not allowed in an imported route")
	}
	peer := raw
	if peers, _ := raw["peers"].([]any); len(peers) > 0 {
		if len(peers) != 1 {
			return nil, invalid("a WireGuard config with %d peers is not supported (one is)", len(peers))
		}
		p, ok := peers[0].(map[string]any)
		if !ok {
			return nil, invalid("wireguard: peers must be objects")
		}
		peer = p
	}
	str := func(m map[string]any, keys ...string) string {
		for _, k := range keys {
			if s, _ := m[k].(string); s != "" {
				return s
			}
		}
		return ""
	}
	num := func(m map[string]any, keys ...string) int {
		for _, k := range keys {
			if n, ok := toInt(m[k]); ok && n > 0 {
				return n
			}
		}
		return 0
	}
	list := func(m map[string]any, keys ...string) string {
		for _, k := range keys {
			if l, ok := toStrings(m[k]); ok && len(l) > 0 {
				return strings.Join(l, ", ")
			}
		}
		return ""
	}
	host, port := str(peer, "address", "server"), num(peer, "port", "server_port")
	if host == "" || port == 0 {
		return nil, invalid("wireguard: the peer's address and port are missing")
	}
	var b strings.Builder
	broken := false
	line := func(key, value string) {
		// A value with a line break would write config lines of its own.
		broken = broken || strings.ContainsAny(value, "\r\n")
		b.WriteString(key + " = " + value + "\n")
	}
	b.WriteString("[Interface]\n")
	line("PrivateKey", str(raw, "private_key"))
	line("Address", list(raw, "address", "local_address"))
	if n := num(raw, "mtu"); n > 0 {
		line("MTU", strconv.Itoa(n))
	}
	if a, ok := raw["amnezia"].(map[string]any); ok {
		for k := range amneziaKeys {
			if s, ok := a[k].(string); ok {
				line(k, s)
			} else if n, ok := toInt(a[k]); ok {
				line(k, strconv.Itoa(n))
			}
		}
	}
	b.WriteString("[Peer]\n")
	line("PublicKey", str(peer, "public_key", "peer_public_key"))
	if v := str(peer, "pre_shared_key"); v != "" {
		line("PresharedKey", v)
	}
	line("Endpoint", net.JoinHostPort(host, strconv.Itoa(port)))
	if v := list(peer, "allowed_ips"); v != "" {
		line("AllowedIPs", v)
	}
	if n := num(peer, "persistent_keepalive_interval"); n > 0 {
		line("PersistentKeepalive", strconv.Itoa(n))
	}
	if broken {
		return nil, invalid("wireguard: malformed config")
	}
	// Through the .conf parser and then the whitelist as "amneziawg": an
	// outbound taken here is one that is accepted again when the settings
	// are read back.
	r, err := parseWireGuardConf(b.String(), "")
	if err != nil {
		var inv *InvalidError
		if errors.As(err, &inv) {
			return nil, err
		}
		return nil, &InvalidError{msg: err.Error()}
	}
	return Sanitize(r.Outbound)
}

// checkWireGuard is what every "amneziawg" outbound must hold, wherever it
// came from: a .conf, a link, a config, the settings file.
func checkWireGuard(ob map[string]any) error {
	if a, _ := ob["amnezia"].(map[string]any); a != nil {
		jmin, _ := a["jmin"].(int)
		jmax, _ := a["jmax"].(int)
		if jmin > jmax {
			return invalid("AmneziaWG config: Jmin is above Jmax")
		}
	}
	for _, k := range []string{"private_key", "peer_public_key"} {
		s, _ := ob[k].(string)
		if b, err := base64.StdEncoding.DecodeString(s); err != nil || len(b) != 32 {
			return invalid("WireGuard config: %s is missing or not a key", k)
		}
	}
	addrs, _ := ob["address"].([]string)
	if len(addrs) == 0 {
		return invalid("WireGuard config: bad or missing Address")
	}
	for _, key := range []string{"address", "allowed_ips"} {
		list, _ := ob[key].([]string)
		if _, err := prefixes(strings.Join(list, ",")); err != nil {
			return invalid("WireGuard config: bad %s", key)
		}
	}
	return nil
}

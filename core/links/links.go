// Package links turns share links and configs into sing-box outbounds, so a
// user can add their own routes — for example servers that pass mobile
// operators' "white lists" — to the failover ladder: vless://, vmess://,
// trojan://, hysteria2:// / hy2://, hysteria://, tuic://, anytls://, ss://,
// socks5://, http:// and https:// proxies (also the way sellers write them:
// host:port:user:pass), WireGuard and AmneziaWG (.conf text, wireguard://, the Amnezia
// apps' vpn:// keys), whole configs of other apps (sing-box and Hiddify
// JSON, Xray / V2Ray JSON, Clash / Mihomo YAML) and subscriptions of any of
// them (Import). Format writes a route back as a share link.
package links

import (
	"encoding/base64"
	"errors"
	"fmt"
	"net"
	"net/url"
	"strconv"
	"strings"
)

// Route is a parsed share link.
type Route struct {
	Label    string
	Outbound map[string]any
}

// Protocol is the outbound's type ("vless", "hysteria2", ...).
func (r *Route) Protocol() string {
	t, _ := r.Outbound["type"].(string)
	return t
}

var ErrUnsupported = errors.New("unsupported link")

// Parse converts one share link into a sing-box outbound (without a tag).
// It is how a route already in the settings is read, so it goes on reading
// what it read before, bar what would crash the core or write into a request
// (safe). A route that is being added has more to satisfy: ParseStrict.
func Parse(link string) (*Route, error) {
	r, err := parse(link)
	if err != nil {
		return nil, err
	}
	if err := safe(r.Outbound, "route"); err != nil {
		return nil, err
	}
	return r, nil
}

// ParseStrict is Parse for a route that is being added: its outbound goes
// through Sanitize, like one found in a config - the same fields, bounds and
// shapes of values, whatever a link was able to say.
func ParseStrict(link string) (*Route, error) {
	r, err := Parse(link)
	if err != nil {
		return nil, err
	}
	if r.Outbound, err = Sanitize(r.Outbound); err != nil {
		return nil, err
	}
	return r, nil
}

func parse(link string) (*Route, error) {
	link = strings.TrimSpace(link)
	if len(link) > 65536 {
		return nil, errors.New("link is too long")
	}
	if IsWireGuardConf(link) {
		return parseWireGuardConf(link, "")
	}
	if !strings.Contains(link, "://") {
		if proxy, ok := bareProxy(link); ok {
			link = proxy
		}
	}
	scheme, _, ok := strings.Cut(link, "://")
	if !ok {
		return nil, ErrUnsupported
	}
	switch strings.ToLower(scheme) {
	case "vless":
		return parseVLESS(link)
	case "trojan":
		return parseTrojan(link)
	case "hysteria2", "hy2":
		return parseHysteria2(link)
	case "ss":
		return parseShadowsocks(link)
	case "vmess":
		return parseVMess(link)
	case "tuic":
		return parseTUIC(link)
	case "hysteria", "hy":
		return parseHysteria(link)
	case "anytls":
		return parseAnyTLS(link)
	case "socks", "socks5", "socks5h":
		return parseSOCKS(link)
	case "http", "https":
		return parseHTTPProxy(link)
	case "wireguard", "wg", "awg":
		return parseWireGuardURI(link)
	case "vpn":
		return parseAmneziaKey(link)
	}
	return nil, fmt.Errorf("%w: %s", ErrUnsupported, scheme)
}

// ParseSubscription extracts every supported route from a subscription
// body, in any form Import reads. What it cannot use is skipped; it fails
// only when nothing usable is found.
func ParseSubscription(body []byte) ([]*Route, error) {
	entries, err := Import(string(body))
	if err != nil {
		return nil, err
	}
	if len(entries) > 32 {
		entries = entries[:32]
	}
	routes := make([]*Route, len(entries))
	for i := range entries {
		routes[i] = &entries[i].Route
	}
	return routes, nil
}

// DecodeBase64 accepts standard and URL-safe base64, padded or not.
func DecodeBase64(s string) ([]byte, error) {
	s = strings.Map(func(r rune) rune {
		if r == '\n' || r == '\r' || r == ' ' {
			return -1
		}
		return r
	}, s)
	for _, enc := range []*base64.Encoding{base64.StdEncoding, base64.RawStdEncoding, base64.URLEncoding, base64.RawURLEncoding} {
		if b, err := enc.DecodeString(s); err == nil {
			return b, nil
		}
	}
	return nil, errors.New("not base64")
}

type parsed struct {
	u     *url.URL
	q     url.Values
	host  string
	port  int
	label string
}

// parseURL is url.Parse with an error that does not repeat the link, nor a
// piece of it: the link holds the server's key, and the error goes into the
// status and the log.
func parseURL(link string) (*url.URL, error) {
	u, err := url.Parse(link)
	if err == nil {
		return u, nil
	}
	var escape url.EscapeError
	if errors.As(err, &escape) {
		return nil, errors.New("invalid link: a % in it is not followed by two hex digits")
	}
	return nil, errors.New("invalid link: its address is malformed")
}

func split(link string) (*parsed, error) {
	u, err := parseURL(link)
	if err != nil {
		return nil, err
	}
	host := u.Hostname()
	port, err := strconv.Atoi(u.Port())
	if host == "" || err != nil || port < 1 || port > 65535 {
		return nil, errors.New("link needs a host and a port")
	}
	// Some apps escape the name twice; a name with a bare "%" is kept as is.
	label, err := url.PathUnescape(u.Fragment)
	if err != nil {
		label = u.Fragment
	}
	if label == "" {
		label = net.JoinHostPort(host, strconv.Itoa(port))
	}
	return &parsed{u: u, q: u.Query(), host: host, port: port, label: label}, nil
}

func (p *parsed) get(keys ...string) string {
	for _, k := range keys {
		if v := p.q.Get(k); v != "" {
			return v
		}
	}
	return ""
}

func truthy(v string) bool { return v == "1" || strings.EqualFold(v, "true") }

// tls builds the tls block for vless/trojan from the common query keys.
func (p *parsed) tls(defaultOn bool) (map[string]any, error) {
	security := strings.ToLower(p.get("security"))
	if security == "" && defaultOn {
		security = "tls"
	}
	switch security {
	case "", "none":
		return nil, nil
	case "tls", "reality":
	default:
		return nil, fmt.Errorf("security %q is not supported", security)
	}
	sni := p.get("sni", "peer", "host")
	if sni == "" {
		sni = p.host
	}
	t := map[string]any{"enabled": true, "server_name": sni}
	if truthy(p.get("allowInsecure", "insecure")) {
		t["insecure"] = true
	}
	if alpn := p.get("alpn"); alpn != "" {
		t["alpn"] = strings.Split(alpn, ",")
	}
	// Splits the TLS handshake into several records, which gets it past
	// DPI that reads the SNI from a single one (sing-box's links write it).
	if truthy(p.get("tls_record_fragment")) {
		t["record_fragment"] = true
	}
	if fp := utlsFingerprint(p.get("fp"), security == "reality"); fp != "" {
		t["utls"] = map[string]any{"enabled": true, "fingerprint": fp}
	}
	if security == "reality" {
		pbk := p.get("pbk")
		if pbk == "" {
			return nil, errors.New("REALITY link has no public key (pbk)")
		}
		reality := map[string]any{"enabled": true, "public_key": pbk}
		if sid := p.get("sid"); sid != "" {
			reality["short_id"] = sid
		}
		t["reality"] = reality
	}
	return t, nil
}

// utlsFingerprint is the browser fingerprint sing-box imitates for the one a
// link asks for ("" for none). Xray has two names sing-box lacks:
// randomizednoalpn (the random one, read as randomized) and unsafe (Go's own
// TLS, none). REALITY needs one, chrome by default. Any other name is kept,
// and the check of the route refuses it.
func utlsFingerprint(fp string, reality bool) string {
	switch fp = strings.ToLower(fp); fp {
	case "randomizednoalpn":
		fp = "randomized"
	case "unsafe", "none":
		fp = ""
	}
	if fp == "" && reality {
		fp = "chrome"
	}
	return fp
}

// transport builds the v2ray transport block for ws/grpc/httpupgrade.
func (p *parsed) transport() (map[string]any, error) {
	switch typ := strings.ToLower(p.get("type")); typ {
	case "", "tcp", "raw":
		// Xray's TCP with an HTTP/1.1 header in front: sing-box has no such
		// transport, and without the header the server answers nothing.
		if h := strings.ToLower(p.get("headerType")); h != "" && h != "none" {
			return nil, fmt.Errorf("TCP with a %q header (headerType) is not supported", h)
		}
		return nil, nil
	case "ws":
		t := map[string]any{"type": "ws"}
		wsPath(t, p.get("path"))
		if host := p.get("host"); host != "" {
			t["headers"] = map[string]any{"Host": host}
		}
		return t, nil
	case "grpc":
		return map[string]any{"type": "grpc", "service_name": p.get("serviceName", "service_name")}, nil
	case "httpupgrade":
		t := map[string]any{"type": "httpupgrade", "path": orDefault(p.get("path"), "/")}
		if host := p.get("host"); host != "" {
			t["host"] = host
		}
		return t, nil
	case "http", "h2":
		t := map[string]any{"type": "http", "path": orDefault(p.get("path"), "/")}
		if host := p.get("host"); host != "" {
			t["host"] = strings.Split(host, ",")
		}
		return t, nil
	case "quic":
		return map[string]any{"type": "quic"}, nil
	default:
		return nil, fmt.Errorf("transport %q is not supported", typ)
	}
}

func orDefault(v, d string) string {
	if v == "" {
		return d
	}
	return v
}

func parseVLESS(link string) (*Route, error) {
	p, err := split(link)
	if err != nil {
		return nil, err
	}
	uuid := p.u.User.Username()
	if uuid == "" {
		return nil, errors.New("VLESS link has no user id")
	}
	if enc := p.get("encryption"); enc != "" && enc != "none" {
		return nil, fmt.Errorf("VLESS encryption %q is not supported", enc)
	}
	ob := map[string]any{"type": "vless", "server": p.host, "server_port": p.port, "uuid": uuid}
	// The "-udp443" variant Xray has is the same flow to sing-box.
	if flow := strings.TrimSuffix(p.get("flow"), "-udp443"); flow != "" {
		ob["flow"] = flow
	}
	if enc := p.get("packetEncoding"); enc == "packetaddr" || enc == "xudp" {
		ob["packet_encoding"] = enc
	}
	if t, err := p.tls(false); err != nil {
		return nil, err
	} else if t != nil {
		ob["tls"] = t
	}
	if tr, err := p.transport(); err != nil {
		return nil, err
	} else if tr != nil {
		ob["transport"] = tr
	}
	return &Route{Label: p.label, Outbound: ob}, nil
}

func parseTrojan(link string) (*Route, error) {
	p, err := split(link)
	if err != nil {
		return nil, err
	}
	password := p.u.User.Username()
	if password == "" {
		return nil, errors.New("Trojan link has no password")
	}
	ob := map[string]any{"type": "trojan", "server": p.host, "server_port": p.port, "password": password}
	t, err := p.tls(true)
	if err != nil {
		return nil, err
	}
	if t == nil {
		return nil, errors.New("Trojan without TLS is not supported")
	}
	ob["tls"] = t
	if tr, err := p.transport(); err != nil {
		return nil, err
	} else if tr != nil {
		ob["transport"] = tr
	}
	return &Route{Label: p.label, Outbound: ob}, nil
}

func parseHysteria2(link string) (*Route, error) {
	// Hysteria's own form of port hopping: the ports in the address,
	// host:443,20000-30000. url.Parse takes one port; the rest goes to mport.
	link, authorityPorts := hysteriaPorts(link)
	p, err := split(link)
	if err != nil {
		return nil, err
	}
	if authorityPorts != "" && p.get("mport") == "" {
		p.q.Set("mport", authorityPorts)
	}
	password := p.u.User.Username()
	if pw, ok := p.u.User.Password(); ok {
		password += ":" + pw
	}
	if password == "" {
		return nil, errors.New("Hysteria2 link has no password")
	}
	t := map[string]any{"enabled": true, "server_name": orDefault(p.get("sni", "peer"), p.host)}
	if truthy(p.get("insecure", "allowInsecure")) {
		t["insecure"] = true
	}
	t["alpn"] = []string{"h3"}
	ob := map[string]any{"type": "hysteria2", "server": p.host, "server_port": p.port, "password": password, "tls": t}
	if obfs := p.get("obfs"); obfs != "" {
		if obfs != "salamander" {
			return nil, fmt.Errorf("Hysteria2 obfs %q is not supported", obfs)
		}
		ob["obfs"] = map[string]any{"type": "salamander", "password": p.get("obfs-password", "obfs_password")}
	}
	// Port hopping: "20000-30000,31000" in links, "20000:30000" in sing-box.
	if mport := p.get("mport"); mport != "" {
		var hops []string
		for _, r := range strings.Split(mport, ",") {
			if r = strings.TrimSpace(r); r != "" {
				r = strings.Replace(r, "-", ":", 1)
				if !isPortRange(r) {
					return nil, fmt.Errorf("Hysteria2 port range %q is malformed", short(r))
				}
				hops = append(hops, r)
			}
		}
		ob["server_ports"] = hops
	}
	return &Route{Label: p.label, Outbound: ob}, nil
}

var ssMethods = map[string]bool{
	"aes-128-gcm": true, "aes-256-gcm": true, "chacha20-ietf-poly1305": true, "xchacha20-ietf-poly1305": true,
	"2022-blake3-aes-128-gcm": true, "2022-blake3-aes-256-gcm": true, "2022-blake3-chacha20-poly1305": true,
}

func parseShadowsocks(link string) (*Route, error) {
	rest := strings.TrimPrefix(strings.TrimPrefix(link, "ss://"), "SS://")
	label := ""
	if i := strings.Index(rest, "#"); i >= 0 {
		label, _ = url.PathUnescape(rest[i+1:])
		rest = rest[:i]
	}
	// SIP002: userinfo@host:port, userinfo base64 or plain "method:password";
	// legacy: base64("method:password@host:port").
	if !strings.Contains(rest, "@") {
		decoded, err := DecodeBase64(strings.SplitN(rest, "?", 2)[0])
		if err != nil {
			return nil, errors.New("Shadowsocks link is malformed")
		}
		rest = string(decoded)
	}
	at := strings.LastIndex(rest, "@")
	if at < 0 {
		return nil, errors.New("Shadowsocks link is malformed")
	}
	userinfo, hostport, query := rest[:at], rest[at+1:], ""
	if i := strings.Index(hostport, "?"); i >= 0 {
		hostport, query = hostport[:i], hostport[i+1:]
	}
	hostport = strings.TrimSuffix(hostport, "/")
	if decoded, err := DecodeBase64(userinfo); err == nil && strings.Contains(string(decoded), ":") {
		userinfo = string(decoded)
	} else if u, err := url.PathUnescape(userinfo); err == nil {
		userinfo = u
	}
	method, password, ok := strings.Cut(userinfo, ":")
	if !ok || password == "" || !ssMethods[strings.ToLower(method)] {
		return nil, fmt.Errorf("Shadowsocks method %q is not supported", method)
	}
	host, portText, err := net.SplitHostPort(hostport)
	port, perr := strconv.Atoi(portText)
	if err != nil || perr != nil || host == "" || port < 1 || port > 65535 {
		return nil, errors.New("Shadowsocks link needs a host and a port")
	}
	if label == "" {
		label = hostport
	}
	ob := map[string]any{
		"type": "shadowsocks", "server": host, "server_port": port, "method": strings.ToLower(method), "password": password,
	}
	// SIP003: ?plugin=name;options. sing-box has obfs-local (simple-obfs is
	// its old name) and v2ray-plugin built in. A link naming another plugin
	// is refused: without its plugin the server answers nothing.
	if q, err := url.ParseQuery(query); err == nil {
		name, opts, _ := strings.Cut(q.Get("plugin"), ";")
		if name == "simple-obfs" {
			name = "obfs-local"
		}
		switch name {
		case "", "none":
		case "obfs-local", "v2ray-plugin":
			// Only the options a route may set (plugin.go): sing-box would
			// read a file for one of the others.
			if opts, err = pluginOptions(name, opts); err != nil {
				return nil, err
			}
			ob["plugin"] = name
			if opts != "" {
				ob["plugin_opts"] = opts
			}
		default:
			return nil, fmt.Errorf("Shadowsocks plugin %q is not supported", short(name))
		}
	}
	return &Route{Label: label, Outbound: ob}, nil
}

// hysteriaPorts splits a port list out of a Hysteria link's address
// ("hysteria2://auth@host:443,20000-30000/?..."): the link comes back with
// the first port alone, and the whole list for port hopping. A link with one
// port comes back as it is.
func hysteriaPorts(link string) (string, string) {
	scheme, rest, ok := strings.Cut(link, "://")
	if !ok {
		return link, ""
	}
	end := strings.IndexAny(rest, "/?#")
	if end < 0 {
		end = len(rest)
	}
	authority := rest[:end]
	hostStart := strings.LastIndex(authority, "@") + 1
	colon := strings.LastIndex(authority, ":")
	if colon < hostStart || colon < strings.LastIndex(authority, "]") {
		return link, ""
	}
	ports := authority[colon+1:]
	if !strings.ContainsAny(ports, ",-") {
		return link, ""
	}
	first, _, _ := strings.Cut(ports, ",")
	first, _, _ = strings.Cut(first, "-")
	return scheme + "://" + authority[:colon+1] + first + rest[end:], ports
}

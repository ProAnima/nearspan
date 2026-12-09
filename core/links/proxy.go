package links

import (
	"net"
	"net/netip"
	"net/url"
	"strconv"
	"strings"
)

// parseHTTPProxy reads http://[user:pass@]host:port, and https:// for a
// proxy that itself speaks TLS. An HTTP proxy carries TCP only (CONNECT).
//
// Unlike a v2ray transport (Vet) it may point at this computer or the local
// network, like SOCKS: its request line is "CONNECT host:port" for whatever
// the user opens, with nothing in it for a link's author to choose.
func parseHTTPProxy(link string) (*Route, error) {
	p, err := split(link)
	if err != nil {
		return nil, err
	}
	ob := map[string]any{"type": "http", "server": p.host, "server_port": p.port}
	if user := p.u.User.Username(); user != "" {
		ob["username"] = user
		if pw, ok := p.u.User.Password(); ok {
			ob["password"] = pw
		}
	}
	if strings.EqualFold(p.u.Scheme, "https") {
		ob["tls"] = map[string]any{"enabled": true}
	}
	return &Route{Label: p.label, Outbound: ob}, nil
}

// IsProxyURL tells an HTTP proxy's address from a subscription's: both are
// http(s) URLs. A proxy is a host and a port and nothing after them; over
// https it also names a user (an https URL with only a host and a port is
// read as a subscription, as it always was).
func IsProxyURL(text string) bool {
	u, err := url.Parse(strings.TrimSpace(text))
	if err != nil || u.Port() == "" || (u.Path != "" && u.Path != "/") || u.RawQuery != "" {
		return false
	}
	switch strings.ToLower(u.Scheme) {
	case "http":
		return true
	case "https":
		return u.User != nil
	}
	return false
}

// bareProxy reads a proxy the way sellers hand them out, without a scheme:
// host:port:user:pass, user:pass@host:port or host:port@user:pass (and
// user:pass:host:port). It returns the same proxy as an http:// link: HTTP
// is what every seller's proxy speaks; one that is SOCKS only is added with
// socks5:// in front.
func bareProxy(text string) (string, bool) {
	text = strings.TrimSpace(text)
	if text == "" || strings.ContainsAny(text, " \t/?#") {
		return "", false
	}
	var hostPort, creds string
	if left, right, ok := cutLast(text, "@"); ok {
		switch {
		case isHostPort(right):
			hostPort, creds = right, left
		case isHostPort(left):
			hostPort, creds = left, right
		}
	}
	// No "@", or one that is part of the password (host:port:user:p@ss).
	if hostPort == "" {
		parts := strings.SplitN(text, ":", 4)
		if len(parts) != 4 {
			return "", false
		}
		first, last := isHostPort(parts[0]+":"+parts[1]), isHostPort(parts[2]+":"+parts[3])
		switch {
		case first && last && isIP(parts[2]) && !isIP(parts[0]):
			// Both pairs read as an address ("login.with.dot:12345:1.2.3.4:8080"):
			// the one with an IP address is the server, as the app reads it.
			hostPort, creds = parts[2]+":"+parts[3], parts[0]+":"+parts[1]
		case first:
			hostPort, creds = parts[0]+":"+parts[1], parts[2]+":"+parts[3]
		case last:
			hostPort, creds = parts[2]+":"+parts[3], parts[0]+":"+parts[1]
		default:
			return "", false
		}
	}
	user, pass, ok := strings.Cut(creds, ":")
	if !ok || user == "" {
		return "", false
	}
	u := url.URL{Scheme: "http", User: url.UserPassword(user, pass), Host: hostPort}
	return u.String(), true
}

func cutLast(s, sep string) (before, after string, found bool) {
	if i := strings.LastIndex(s, sep); i >= 0 {
		return s[:i], s[i+len(sep):], true
	}
	return s, "", false
}

// isIP: host is an IP address (an IPv6 one may be in brackets).
func isIP(host string) bool {
	if strings.HasPrefix(host, "[") && strings.HasSuffix(host, "]") {
		host = host[1 : len(host)-1]
	}
	_, err := netip.ParseAddr(host)
	return err == nil
}

// isHostPort: an IPv4 address or a host name with a dot, and a port.
func isHostPort(s string) bool {
	host, port, err := net.SplitHostPort(s)
	if err != nil {
		return false
	}
	if n, err := strconv.Atoi(port); err != nil || n < 1 || n > 65535 {
		return false
	}
	if addr, err := netip.ParseAddr(host); err == nil {
		return addr.Is4()
	}
	return hostPattern.MatchString(host) && strings.Contains(host, ".") && !strings.HasPrefix(host, ".") &&
		!strings.HasSuffix(host, ".")
}

// IsProxy reports whether a route is a plain proxy (HTTP or SOCKS): bought
// or run by the user to give chosen sites another address, rather than a
// way out of a blocked network.
func IsProxy(ob map[string]any) bool {
	typ, _ := ob["type"].(string)
	return typ == "http" || typ == "socks"
}

// LocalServer reports whether a route's server is this computer or the
// local network, by its address (a name is taken to be out on the internet).
func LocalServer(ob map[string]any) bool {
	server, _ := ob["server"].(string)
	if strings.EqualFold(server, "localhost") {
		return true
	}
	addr, err := netip.ParseAddr(server)
	return err == nil && LocalAddress(addr)
}

// ProxySpec is a plain proxy as a form holds it: its fields, not a link.
type ProxySpec struct {
	// Type is "socks5", "http" or "https" (an HTTP proxy that speaks TLS).
	Type     string
	Host     string
	Port     int
	Username string
	Password string
	// Name is the route's label; empty names it host:port.
	Name string
	// TCP limits a SOCKS5 proxy to TCP ("network": "tcp"), as an imported
	// config may have said; the form has no field for it, an edit keeps it.
	TCP bool
}

// maxCredential is the longest login or password a proxy takes: SOCKS5
// sends each behind one byte of length (RFC 1929).
const maxCredential = 255

// Proxy builds the route of a plain proxy from its fields. Nothing is read
// out of a URL, so a password may hold any characters; the outbound then
// goes through Sanitize, like every route that is being added. No error it
// returns quotes the login or the password.
func Proxy(spec ProxySpec) (*Route, error) {
	host := strings.TrimSpace(spec.Host)
	if strings.HasPrefix(host, "[") && strings.HasSuffix(host, "]") {
		host = host[1 : len(host)-1]
	}
	if _, err := netip.ParseAddr(host); host == "" || (err != nil && !hostPattern.MatchString(host)) ||
		strings.Contains(host, "%") {
		return nil, invalid("the proxy's address must be a host name or an IP address")
	}
	if spec.Port < 1 || spec.Port > 65535 {
		return nil, invalid("the proxy's port must be between 1 and 65535")
	}
	ob := map[string]any{"server": host, "server_port": spec.Port}
	switch strings.ToLower(strings.TrimSpace(spec.Type)) {
	case "socks5", "socks":
		ob["type"], ob["version"] = "socks", "5"
	case "http":
		ob["type"] = "http"
	case "https":
		ob["type"], ob["tls"] = "http", map[string]any{"enabled": true}
	default:
		return nil, invalid("the proxy's type must be socks5, http or https")
	}
	switch {
	case spec.Username == "" && spec.Password != "":
		return nil, invalid("a password needs a login")
	case len(spec.Username) > maxCredential || len(spec.Password) > maxCredential:
		return nil, invalid("the login and the password may be up to %d bytes each", maxCredential)
	case ob["type"] == "http" && strings.Contains(spec.Username, ":"):
		// HTTP sends "login:password" as one string (RFC 7617).
		return nil, invalid("the login of an HTTP proxy cannot hold a colon")
	}
	if spec.Username != "" {
		ob["username"] = spec.Username
		if spec.Password != "" {
			ob["password"] = spec.Password
		}
	}
	if spec.TCP && ob["type"] == "socks" {
		ob["network"] = "tcp"
	}
	label := cleanLabel(spec.Name)
	if label == "" {
		label = net.JoinHostPort(host, strconv.Itoa(spec.Port))
	}
	if err := checkString(label, "name"); err != nil {
		return nil, err
	}
	clean, err := Sanitize(ob)
	if err != nil {
		return nil, err
	}
	return &Route{Label: label, Outbound: clean}, nil
}

// proxyFields are the fields of a plain proxy's outbound the form has words
// for: what Proxy writes, and the tag a config gives every outbound. A proxy
// with any other field (a TLS server name or certificate rule, a transport,
// UDP over TCP) is not edited as fields: rebuilt from the form it would lose
// that field and could stop working.
var proxyFields = map[string]bool{
	"type": true, "tag": true, "server": true, "server_port": true, "username": true, "password": true,
	"version": true, "tls": true, "network": true,
}

// ProxyOf reads a plain proxy's outbound back into the fields of a form.
// ok is false for any other route, and for a proxy the form has no words
// for (SOCKS4, UDP over TCP, TLS settings beyond "on", any field Proxy does
// not write): those are not edited as fields.
func ProxyOf(ob map[string]any) (spec ProxySpec, ok bool) {
	for k := range ob {
		if !proxyFields[k] {
			return ProxySpec{}, false
		}
	}
	var good bool
	if spec.Host, good = ob["server"].(string); !good {
		return ProxySpec{}, false
	}
	spec.Port, _ = toInt(ob["server_port"])
	if spec.Username, good = textField(ob, "username"); !good {
		return ProxySpec{}, false
	}
	if spec.Password, good = textField(ob, "password"); !good {
		return ProxySpec{}, false
	}
	switch network, present := ob["network"]; {
	case !present:
	case network == "tcp" && ob["type"] == "socks":
		spec.TCP = true
	default:
		// An HTTP proxy is TCP by its nature; "udp" is a limit the form
		// cannot show.
		return ProxySpec{}, false
	}
	switch ob["type"] {
	case "socks":
		if v, present := ob["version"]; present && v != "5" && v != "" {
			return ProxySpec{}, false
		}
		if _, tls := ob["tls"]; tls {
			return ProxySpec{}, false
		}
		spec.Type = "socks5"
	case "http":
		if _, version := ob["version"]; version {
			return ProxySpec{}, false
		}
		spec.Type = "http"
		if raw, present := ob["tls"]; present {
			// Only "on" or "off": a server name, a certificate rule or ALPN
			// is more than the form can hold.
			t, _ := raw.(map[string]any)
			if t == nil || len(t) != 1 {
				return ProxySpec{}, false
			}
			on, isBool := t["enabled"].(bool)
			if !isBool {
				return ProxySpec{}, false
			}
			if on {
				spec.Type = "https"
			}
		}
	default:
		return ProxySpec{}, false
	}
	return spec, spec.Host != "" && spec.Port > 0
}

// textField is a string field of an outbound: "" when it is absent, and ok
// false when it holds anything but a string.
func textField(ob map[string]any, key string) (string, bool) {
	v, present := ob[key]
	if !present {
		return "", true
	}
	s, ok := v.(string)
	return s, ok
}

// ProbesUDP reports whether an outbound is a SOCKS5 proxy whose UDP has to
// be asked about (engine.ProbeSOCKSUDP): the address does not say whether
// its server carries any.
func ProbesUDP(ob map[string]any) bool {
	if ob["type"] != "socks" {
		return false
	}
	if v, present := ob["version"]; present && v != "5" && v != "" {
		return false
	}
	server, _ := ob["server"].(string)
	port, _ := toInt(ob["server_port"])
	network, _ := ob["network"].(string)
	_, uot := ob["udp_over_tcp"]
	return server != "" && port > 0 && network != "tcp" && !uot
}

// TCPOnly reports whether a route cannot carry UDP. An HTTP proxy never
// does (CONNECT is TCP). A SOCKS5 proxy does where its server allows it,
// which only a probe tells: noUDP says one found that it carries none.
// Until a probe has said so the proxy is given UDP, as it was before
// proxies were asked. SOCKS4 has no UDP; UDP over TCP is the route's author
// saying its server carries UDP. Any route limited to "network": "tcp" is
// TCP-only by its own word.
func TCPOnly(ob map[string]any, noUDP bool) bool {
	if network, _ := ob["network"].(string); network == "tcp" {
		return true
	}
	switch ob["type"] {
	case "http":
		return true
	case "socks":
		if _, uot := ob["udp_over_tcp"]; uot {
			return false
		}
		if v, _ := ob["version"].(string); v != "" && v != "5" {
			return true
		}
		return noUDP
	}
	return false
}

package links

import (
	"crypto/x509"
	"encoding/base64"
	"encoding/pem"
	"net/netip"
	"regexp"
	"strconv"
	"strings"
	"time"
	"unicode/utf8"
)

// The whitelist says which fields a config may set; this file says what
// their values may be. sing-box trusts its config: it writes a transport's
// method and headers into the request as they are, hands a duration to a
// ticker, sends as many junk packets as it is told to. A value from somebody
// else's config is checked here before it gets that far.

const (
	maxStringLen = 16 << 10
	maxListLen   = 64
)

// checkString refuses what no field has a use for and several would pass
// on as they are: control characters (a line break in a header, in a
// WireGuard setting) and broken UTF-8.
func checkString(s, path string) error {
	if len(s) > maxStringLen {
		return invalid("%s is too long", path)
	}
	if !utf8.ValidString(s) {
		return invalid("%s is not text", path)
	}
	for _, r := range s {
		if r < 0x20 || r == 0x7f {
			return invalid("%s has a control character in it", path)
		}
	}
	return nil
}

// durations are the bounds of every duration field: a negative one makes a
// ticker panic, a tiny one makes it spin.
var durations = map[string][2]time.Duration{
	"":                            {time.Second, 24 * time.Hour},
	"tls.fragment_fallback_delay": {time.Millisecond, 10 * time.Second},
	"tuic.heartbeat":              {time.Second, time.Minute},
	// AnyTLS sleeps this long before it notices that it was closed: every
	// closed engine keeps a goroutine for that time.
	"anytls.idle_session_check_interval": {time.Second, 10 * time.Minute},
	"anytls.idle_session_timeout":        {time.Second, time.Hour},
	"hysteria2.hop_interval":             {5 * time.Second, 24 * time.Hour},
	"hysteria2.hop_interval_max":         {5 * time.Second, 24 * time.Hour},
	"hysteria.hop_interval":              {5 * time.Second, 24 * time.Hour},
}

func checkDuration(d time.Duration, key, path string) error {
	bounds, ok := durations[key]
	if !ok {
		bounds = durations[""]
	}
	if d < bounds[0] || d > bounds[1] {
		return invalid("%s must be between %s and %s", path, bounds[0], bounds[1])
	}
	return nil
}

// numbers are the bounds of the whole-number fields ("" is the default).
// The AmneziaWG ones matter most: amneziawg-go sends jc junk packets of up
// to jmax bytes on every handshake, whatever jc is.
var numbers = map[string][2]int{
	"":                          {0, 65535},
	"amnezia.jc":                {0, 128},
	"amnezia.jmin":              {0, 1280},
	"amnezia.jmax":              {0, 1280},
	"amnezia.s1":                {0, 1280},
	"amnezia.s2":                {0, 1280},
	"amnezia.s3":                {0, 1280},
	"amnezia.s4":                {0, 1280},
	"amneziawg.mtu":             {576, 9000},
	"multiplex.max_connections": {0, 64},
	"multiplex.min_streams":     {0, 1024},
	"multiplex.max_streams":     {0, 1024},
	"anytls.min_idle_session":   {0, 16},
	"hysteria.recv_window_conn": {0, 1 << 30},
	"hysteria.recv_window":      {0, 1 << 30},
	"hysteria.up_mbps":          {0, 100000},
	"hysteria.down_mbps":        {0, 100000},
	"hysteria2.up_mbps":         {0, 100000},
	"hysteria2.down_mbps":       {0, 100000},
	"brutal.up_mbps":            {0, 100000},
	"brutal.down_mbps":          {0, 100000},
	"obfs.min_packet_size":      {0, 2048},
	"obfs.max_packet_size":      {0, 2048},
}

func checkNumber(n int, key, path string) error {
	bounds, ok := numbers[key]
	if !ok {
		bounds = numbers[""]
	}
	if n < bounds[0] || n > bounds[1] {
		return invalid("%s must be between %d and %d", path, bounds[0], bounds[1])
	}
	return nil
}

var (
	hostPattern     = regexp.MustCompile(`^[A-Za-z0-9._-]{1,253}$`)
	hostPortPattern = regexp.MustCompile(`^[A-Za-z0-9._\[\]:-]{1,260}$`)
	tokenPattern    = regexp.MustCompile(`^[A-Za-z0-9._/+-]{1,64}$`)
	cipherPattern   = regexp.MustCompile(`^[A-Z0-9_]{1,64}$`)
	hexPattern      = regexp.MustCompile(`^([0-9a-fA-F]{2}){0,8}$`)
	headerRange     = regexp.MustCompile(`^[0-9]{1,10}(-[0-9]{1,10})?$`)
	noSpacePattern  = regexp.MustCompile(`^\S*$`)
)

// formats are the fields whose text has a shape: where it ends up (a
// request line, a Host header, a TLS extension, a UAPI line) leaves no room
// for anything else.
var formats = map[string]func(s string) bool{
	"tls.server_name":                   isHost,
	"tls.alpn":                          tokenPattern.MatchString,
	"tls.cipher_suites":                 cipherPattern.MatchString,
	"tls.certificate_public_key_sha256": isKey32,
	"reality.public_key":                isRealityKey,
	"reality.short_id":                  hexPattern.MatchString,
	"transport.host":                    hostPortPattern.MatchString,
	"transport.path":                    noSpacePattern.MatchString,
	"transport.service_name":            noSpacePattern.MatchString,
	"hysteria2.server_ports":            isPortRange,
	"hysteria.server_ports":             isPortRange,
	"amnezia.h1":                        headerRange.MatchString,
	"amnezia.h2":                        headerRange.MatchString,
	"amnezia.h3":                        headerRange.MatchString,
	"amnezia.h4":                        headerRange.MatchString,
	"amnezia.i1":                        isTemplate,
	"amnezia.i2":                        isTemplate,
	"amnezia.i3":                        isTemplate,
	"amnezia.i4":                        isTemplate,
	"amnezia.i5":                        isTemplate,
	"amneziawg.pre_shared_key":          isKey32,
	"amneziawg.private_key":             isKey32,
	"amneziawg.peer_public_key":         isKey32,
}

func checkFormat(s, key, path string) error {
	if ok, has := formats[key]; has && !ok(s) {
		// The value is not quoted: it may be a key.
		return invalid("%s is malformed", path)
	}
	return nil
}

func short(s string) string {
	if r := []rune(s); len(r) > 40 {
		return string(r[:40]) + "…"
	}
	return s
}

// isHost is a host name or an IP address.
func isHost(s string) bool {
	if hostPattern.MatchString(s) {
		return true
	}
	_, err := netip.ParseAddr(s)
	return err == nil && !strings.Contains(s, "%")
}

func isKey32(s string) bool {
	b, err := base64.StdEncoding.DecodeString(s)
	return err == nil && len(b) == 32
}

func isRealityKey(s string) bool {
	b, err := base64.RawURLEncoding.DecodeString(strings.TrimRight(s, "="))
	return err == nil && len(b) == 32
}

// isPortRange is one port or sing-box's range of them: "443", "20000:30000".
func isPortRange(s string) bool {
	from, to, ranged := strings.Cut(s, ":")
	a, err := strconv.Atoi(from)
	if err != nil || a < 1 || a > 65535 {
		return false
	}
	if !ranged {
		return true
	}
	b, err := strconv.Atoi(to)
	return err == nil && b >= a && b <= 65535
}

// isCertificates reports whether lines (a PEM file as one string or line
// by line) hold certificates and nothing else.
func isCertificates(lines []string) bool {
	rest := []byte(strings.Join(lines, "\n"))
	found := 0
	for {
		var block *pem.Block
		block, rest = pem.Decode(rest)
		if block == nil {
			break
		}
		if _, err := x509.ParseCertificate(block.Bytes); block.Type != "CERTIFICATE" || err != nil {
			return false
		}
		found++
	}
	return found > 0 && strings.TrimSpace(string(rest)) == ""
}

// isPEMText is what an ECH config may be before sing-box parses it:
// printable lines.
func isPEMText(lines []string) bool {
	for _, line := range strings.Split(strings.Join(lines, "\n"), "\n") {
		for _, r := range strings.TrimRight(line, "\r") {
			if r < 0x20 || r > 0x7e {
				return false
			}
		}
	}
	return true
}

// headerNames are the HTTP headers a transport may set. A route's "HTTP"
// is a disguise, and these are the ones a disguise uses; a header that
// frames the request, authenticates it or carries a cookie is not among them.
var headerNames = map[string]string{}

func init() {
	for _, name := range []string{
		"Host", "User-Agent", "Accept", "Accept-Encoding", "Accept-Language", "Cache-Control", "Pragma", "Referer",
		"Origin", "Content-Type", "DNT",
	} {
		headerNames[strings.ToLower(name)] = name
	}
}

// localTarget reports whether a server is this computer or something on
// the local network (by address, or by a name that only resolves there).
func localTarget(server string) bool {
	if addr, err := netip.ParseAddr(strings.Trim(server, "[]")); err == nil {
		return LocalAddress(addr)
	}
	name := strings.ToLower(strings.TrimSuffix(server, "."))
	if !strings.Contains(name, ".") {
		return true
	}
	for _, suffix := range []string{".localhost", ".local", ".lan", ".home", ".internal", ".intranet", ".corp", ".localdomain", ".home.arpa"} {
		if strings.HasSuffix(name, suffix) {
			return true
		}
	}
	return false
}

// Vet refuses a route whose "HTTP" could be aimed at a device nearby. A
// v2ray transport (or a Shadowsocks plugin) opens with an HTTP request whose
// path, host and headers come from the route: pointed at a router or a
// printer on the local network, that is a request of somebody else's choosing
// made from this computer at every probe. A proxy worth adding is out on
// the internet; one at home that needs such a transport is rare enough to
// give up. It applies to every route when it is added, links included.
func Vet(ob map[string]any) error {
	server, _ := ob["server"].(string)
	if kind := HTTPLike(ob); kind != "" && localTarget(server) {
		return invalid("a route with the %s transport cannot point at this computer or the local network (%s)", kind, short(server))
	}
	return nil
}

// HTTPLike names the part of a route that opens with an HTTP request (a
// v2ray transport, a Shadowsocks plugin), or is "" when there is none. Such
// a route must not reach the local network by a name either: the config
// resolves its server through a resolver that refuses local answers.
func HTTPLike(ob map[string]any) string {
	transport, _ := ob["transport"].(map[string]any)
	kind, _ := transport["type"].(string)
	if plugin, _ := ob["plugin"].(string); plugin != "" {
		kind = plugin
	}
	switch kind {
	case "http", "ws", "httpupgrade", "grpc", "obfs-local", "v2ray-plugin":
		return kind
	}
	return ""
}

// LocalAddress reports whether addr is this computer or the local network.
func LocalAddress(addr netip.Addr) bool {
	addr = addr.Unmap()
	return addr.IsLoopback() || addr.IsPrivate() || addr.IsLinkLocalUnicast() || addr.IsUnspecified() ||
		addr.IsMulticast() || netip.MustParsePrefix("100.64.0.0/10").Contains(addr)
}

// safe is what every outbound must hold whatever its age, a route read
// back from the settings included: no control character in any string (one
// in a Host header is a request of its own, one in an AmneziaWG setting a
// setting of its own), and packet templates the parser in amneziawg-go
// survives. Unlike Sanitize it sets no bounds: a route that worked goes on
// working.
func safe(v any, path string) error {
	switch x := v.(type) {
	case string:
		return checkString(x, path)
	case []string:
		for _, item := range x {
			if err := checkString(item, path); err != nil {
				return err
			}
		}
	case []any:
		for _, item := range x {
			if err := safe(item, path); err != nil {
				return err
			}
		}
	case map[string]any:
		for key, item := range x {
			if err := safe(item, path+"."+key); err != nil {
				return err
			}
			if s, isString := item.(string); isString && len(key) == 2 && key[0] == 'i' && path == "route.amnezia" && !isTemplate(s) {
				return invalid("AmneziaWG config: %s is not a packet template", strings.ToUpper(key))
			}
		}
	}
	return nil
}

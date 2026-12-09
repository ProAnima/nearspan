package links

import (
	"net/url"
	"regexp"
	"strconv"
	"strings"
)

// The options of a Shadowsocks plugin are a little config of their own
// ("mode=websocket;host=example.com;tls"), and sing-box takes more from it
// than a route may say: v2ray-plugin's "cert" is a path it reads while it
// builds the outbound, "certRaw" a certificate to trust, and obfs-local
// crashes on a host that is not one. So the options are parsed here and
// written back from what is known: the keys below, each with a value of the
// only shape it has.

var (
	pluginPath = regexp.MustCompile(`^/[A-Za-z0-9._~%/-]{0,255}$`)

	pluginKeys = map[string]map[string]func(string) bool{
		"obfs-local": {
			"obfs":      func(v string) bool { return v == "http" || v == "tls" },
			"obfs-host": isURLHost,
		},
		"v2ray-plugin": {
			"mode": func(v string) bool { return v == "websocket" || v == "quic" },
			"host": isURLHost,
			"path": pluginPath.MatchString,
			"tls":  func(v string) bool { return v == "" },
			"mux":  func(v string) bool { n, err := strconv.Atoi(v); return err == nil && n >= 0 && n <= 8 },
		},
	}
	// The order the options are written back in.
	pluginOrder = []string{"obfs", "obfs-host", "mode", "host", "path", "tls", "mux"}
)

// isURLHost is a host name that also makes a URL: obfs-local builds its
// request from "http://<host>/" and does not look at the error.
func isURLHost(host string) bool {
	if !hostPattern.MatchString(host) {
		return false
	}
	u, err := url.Parse("http://" + host + "/")
	return err == nil && u.Host == host
}

// pluginOptions checks the options of a plugin sing-box has built in and
// returns them in one canonical form.
func pluginOptions(plugin, opts string) (string, error) {
	keys, ok := pluginKeys[plugin]
	if !ok {
		return "", invalid("Shadowsocks plugin %q is not supported", short(plugin))
	}
	values := map[string]string{}
	for _, item := range strings.Split(opts, ";") {
		if item = strings.TrimSpace(item); item == "" {
			continue
		}
		key, value, _ := strings.Cut(item, "=")
		check, known := keys[key]
		if _, twice := values[key]; !known || twice {
			return "", invalid("Shadowsocks plugin option %q is not one a route may set", short(key))
		}
		if !check(value) {
			return "", invalid("Shadowsocks plugin option %q is malformed", key)
		}
		values[key] = value
	}
	var out []string
	for _, key := range pluginOrder {
		value, set := values[key]
		switch {
		case !set:
		case value == "":
			out = append(out, key)
		default:
			out = append(out, key+"="+value)
		}
	}
	return strings.Join(out, ";"), nil
}

// AmneziaWG's I1..I5 are packet templates: tags one after another, each
// one of <b 0x...> (bytes), <c> (a counter), <t> (a timestamp), <r N>
// (N random bytes) and <wt N> (wait N ms). amneziawg-go's parser of them
// panics on a tag it does not expect ("<1>"), and takes a negative count,
// so nothing but the grammar gets to it.
var templateTag = regexp.MustCompile(`^<(?:b 0[xX][0-9a-fA-F]+|c|t|r [0-9]{1,4}|wt [0-9]{1,4})>`)

func isTemplate(s string) bool {
	if s == "" || len(s) > maxStringLen {
		return false
	}
	seen := map[string]bool{}
	for s != "" {
		tag := templateTag.FindString(s)
		if tag == "" {
			return false
		}
		name, param, _ := strings.Cut(strings.Trim(tag, "<>"), " ")
		switch name {
		case "c", "t":
			if seen[name] {
				return false
			}
			seen[name] = true
		case "r":
			if n, _ := strconv.Atoi(param); n > 1000 {
				return false
			}
		case "wt":
			if n, _ := strconv.Atoi(param); n > 5000 {
				return false
			}
		}
		s = s[len(tag):]
	}
	return true
}

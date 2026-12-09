package links

import (
	"errors"
	"reflect"
	"strconv"
	"strings"
	"testing"
)

// A proxy built from the fields of a form: the outbound sing-box takes, a
// password with any characters kept as typed, and the fields read back.
func TestProxyFromFields(t *testing.T) {
	const password = `p@ss:w/ord "#%&?' ё`
	for _, c := range []struct {
		name  string
		spec  ProxySpec
		want  map[string]any
		label string
	}{
		{"SOCKS5 with a login", ProxySpec{Type: "socks5", Host: "gate.example.net", Port: 1080, Username: "buyer", Password: password, Name: " Home \n US "},
			map[string]any{"type": "socks", "server": "gate.example.net", "server_port": 1080, "version": "5", "username": "buyer", "password": password},
			"Home US"},
		{"HTTP, no login", ProxySpec{Type: "HTTP", Host: " 198.51.100.7 ", Port: 8080},
			map[string]any{"type": "http", "server": "198.51.100.7", "server_port": 8080}, "198.51.100.7:8080"},
		{"HTTPS", ProxySpec{Type: "https", Host: "gate.example.net", Port: 443, Username: "buyer", Password: password},
			map[string]any{"type": "http", "server": "gate.example.net", "server_port": 443, "username": "buyer", "password": password,
				"tls": map[string]any{"enabled": true}}, "gate.example.net:443"},
		{"IPv6 in brackets", ProxySpec{Type: "socks5", Host: "[2001:db8::7]", Port: 1080, Username: "a:b", Password: "x"},
			map[string]any{"type": "socks", "server": "2001:db8::7", "server_port": 1080, "version": "5", "username": "a:b", "password": "x"},
			"[2001:db8::7]:1080"},
		{"a login alone", ProxySpec{Type: "socks5", Host: "gate.example.net", Port: 1080, Username: "buyer"},
			map[string]any{"type": "socks", "server": "gate.example.net", "server_port": 1080, "version": "5", "username": "buyer"},
			"gate.example.net:1080"},
	} {
		route, err := Proxy(c.spec)
		if err != nil {
			t.Fatalf("%s: %v", c.name, err)
		}
		got := map[string]any{}
		for k, v := range route.Outbound {
			got[k] = v
		}
		if n, ok := toInt(got["server_port"]); ok {
			got["server_port"] = n
		}
		if !reflect.DeepEqual(got, c.want) || route.Label != c.label {
			t.Fatalf("%s: label %q, fields %v", c.name, route.Label, keysOf(got))
		}
		if err := Vet(route.Outbound); err != nil {
			t.Fatalf("%s: %v", c.name, err)
		}

		// Read back, it is the form again.
		spec, ok := ProxyOf(route.Outbound)
		want := c.spec
		want.Type, want.Host, want.Name = strings.ToLower(want.Type), route.Outbound["server"].(string), ""
		if !ok || spec != want {
			t.Fatalf("%s: read back as %s %s:%d", c.name, spec.Type, spec.Host, spec.Port)
		}
		// And its share link is the same proxy.
		link, err := Format(route)
		if err != nil {
			t.Fatalf("%s: %v", c.name, err)
		}
		again, err := Parse(link)
		text := func(v any) string {
			s, _ := v.(string)
			return s
		}
		if err != nil {
			t.Fatalf("%s: %v", c.name, err)
		}
		for _, field := range []string{"type", "server", "username", "password"} {
			if text(again.Outbound[field]) != text(route.Outbound[field]) {
				t.Fatalf("%s: the link does not read back as the same proxy (%s)", c.name, field)
			}
		}
	}
}

func atoi(t *testing.T, s string) int {
	t.Helper()
	n, err := strconv.Atoi(s)
	if err != nil {
		t.Fatal(err)
	}
	return n
}

func keysOf(m map[string]any) []string {
	var out []string
	for k := range m {
		out = append(out, k)
	}
	return out
}

// What a form may hold and a proxy cannot be is refused in words that never
// repeat the login or the password.
func TestProxyFromFieldsRefusals(t *testing.T) {
	const login, password = "buyer-login-17", "a-secret-word"
	long := strings.Repeat("x", 256)
	for name, spec := range map[string]ProxySpec{
		"no host":               {Type: "socks5", Port: 1080},
		"a URL":                 {Type: "http", Host: "http://gate.example.net", Port: 80},
		"a host with a path":    {Type: "http", Host: "gate.example.net/x", Port: 80},
		"a host with a port":    {Type: "http", Host: "gate.example.net:80", Port: 80},
		"a host with a space":   {Type: "http", Host: "gate example.net", Port: 80},
		"a host with a login":   {Type: "http", Host: "user@gate.example.net", Port: 80},
		"a zone":                {Type: "socks5", Host: "fe80::1%eth0", Port: 1080},
		"port 0":                {Type: "socks5", Host: "gate.example.net", Port: 0},
		"a negative port":       {Type: "socks5", Host: "gate.example.net", Port: -1},
		"port 65536":            {Type: "socks5", Host: "gate.example.net", Port: 65536},
		"no type":               {Host: "gate.example.net", Port: 1080},
		"SOCKS4":                {Type: "socks4", Host: "gate.example.net", Port: 1080},
		"another protocol":      {Type: "vless", Host: "gate.example.net", Port: 1080},
		"a password, no login":  {Type: "socks5", Host: "gate.example.net", Port: 1080, Password: password},
		"a long login":          {Type: "socks5", Host: "gate.example.net", Port: 1080, Username: login + long, Password: password},
		"a long password":       {Type: "socks5", Host: "gate.example.net", Port: 1080, Username: login, Password: password + long},
		"a colon in HTTP login": {Type: "http", Host: "gate.example.net", Port: 80, Username: login + ":x", Password: password},
	} {
		if spec.Username == "" && name != "a password, no login" {
			spec.Username, spec.Password = login, password
		}
		_, err := Proxy(spec)
		var invalid *InvalidError
		if !errors.As(err, &invalid) {
			t.Fatalf("%s: %v", name, err)
		}
		if strings.Contains(err.Error(), login) || strings.Contains(err.Error(), password) {
			t.Fatalf("%s: the refusal repeats a credential", name)
		}
	}
}

// Only a plain proxy the form has words for is read back as one.
func TestProxyOfOtherRoutes(t *testing.T) {
	for name, ob := range map[string]map[string]any{
		"a VPN route":  {"type": "trojan", "server": "example.com", "server_port": 443, "password": "p"},
		"SOCKS4":       {"type": "socks", "server": "example.com", "server_port": 1080, "version": "4"},
		"UDP over TCP": {"type": "socks", "server": "example.com", "server_port": 1080, "udp_over_tcp": true},
		"no address":   {"type": "http", "server_port": 8080},
		"no port":      {"type": "http", "server": "example.com"},
		"nothing":      {},
	} {
		if _, ok := ProxyOf(ob); ok {
			t.Fatalf("%s is not a proxy of the form", name)
		}
	}
	if spec, ok := ProxyOf(map[string]any{"type": "socks", "server": "example.com", "server_port": float64(1080)}); !ok ||
		spec.Type != "socks5" || spec.Port != 1080 {
		t.Fatalf("a SOCKS proxy with no version is SOCKS5, its port as JSON holds it: %+v", spec)
	}
}

// Which routes carry TCP only, and which of them a probe is worth.
func TestTCPOnlyAndWhatIsProbed(t *testing.T) {
	socks := func(extra map[string]any) map[string]any {
		ob := map[string]any{"type": "socks", "server": "example.com", "server_port": 1080, "version": "5"}
		for k, v := range extra {
			ob[k] = v
		}
		return ob
	}
	for _, c := range []struct {
		name                     string
		ob                       map[string]any
		unknown, afterNo, probed bool
	}{
		{"an HTTP proxy", map[string]any{"type": "http", "server": "example.com", "server_port": 8080}, true, true, false},
		// Not known (a proxy stored before proxies were asked, or one that
		// could not be reached): UDP is given to it, as it was then.
		{"a SOCKS5 proxy", socks(nil), false, true, true},
		{"a SOCKS5 proxy with a dial option", socks(map[string]any{"tcp_fast_open": true}), false, true, true},
		{"a SOCKS5 proxy limited to TCP", socks(map[string]any{"network": "tcp"}), true, true, false},
		{"a SOCKS5 proxy with UDP over TCP", socks(map[string]any{"udp_over_tcp": true}), false, false, false},
		{"a SOCKS4 proxy", socks(map[string]any{"version": "4a"}), true, true, false},
		{"a VPN route", map[string]any{"type": "vless", "server": "example.com", "server_port": 443}, false, false, false},
		{"a VPN route limited to TCP", map[string]any{"type": "vless", "server": "example.com", "server_port": 443, "network": "tcp"}, true, true, false},
	} {
		if TCPOnly(c.ob, false) != c.unknown || TCPOnly(c.ob, true) != c.afterNo || ProbesUDP(c.ob) != c.probed {
			t.Fatalf("%s: TCP-only %v (UDP not known) and %v (found to carry none), probed %v", c.name,
				TCPOnly(c.ob, false), TCPOnly(c.ob, true), ProbesUDP(c.ob))
		}
	}
}

// A proxy with a field the form has no words for is not edited as fields:
// rebuilt from the form it would lose that field.
func TestProxyOfRefusesWhatTheFormCannotHold(t *testing.T) {
	base := func(typ string, extra map[string]any) map[string]any {
		ob := map[string]any{"type": typ, "server": "gate.example.net", "server_port": float64(8443), "username": "u",
			"password": "p"}
		for k, v := range extra {
			ob[k] = v
		}
		return ob
	}
	for name, ob := range map[string]map[string]any{
		"a TLS server name":    base("http", map[string]any{"tls": map[string]any{"enabled": true, "server_name": "cdn.example.net"}}),
		"TLS without checks":   base("http", map[string]any{"tls": map[string]any{"enabled": true, "insecure": true}}),
		"TLS with ALPN":        base("http", map[string]any{"tls": map[string]any{"enabled": true, "alpn": []any{"h2"}}}),
		"TLS that is no map":   base("http", map[string]any{"tls": true}),
		"a path":               base("http", map[string]any{"path": "/x"}),
		"headers":              base("http", map[string]any{"headers": map[string]any{"Host": "x"}}),
		"HTTP limited to TCP":  base("http", map[string]any{"network": "tcp"}),
		"SOCKS limited to UDP": base("socks", map[string]any{"network": "udp"}),
		"SOCKS with TLS":       base("socks", map[string]any{"tls": map[string]any{"enabled": true}}),
		"a dial option":        base("socks", map[string]any{"tcp_fast_open": true}),
		"a login as a number":  base("socks", map[string]any{"username": 7}),
		"a version on HTTP":    base("http", map[string]any{"version": "5"}),
	} {
		if _, ok := ProxyOf(ob); ok {
			t.Fatalf("%s: read as a proxy of the form", name)
		}
	}
	// What Proxy writes itself, the tag of a config's outbound and a SOCKS5
	// proxy limited to TCP are read; the limit is kept for the rebuild.
	for name, c := range map[string]struct {
		ob   map[string]any
		want ProxySpec
	}{
		"HTTPS":          {base("http", map[string]any{"tls": map[string]any{"enabled": true}, "tag": "x"}), ProxySpec{Type: "https"}},
		"TLS off":        {base("http", map[string]any{"tls": map[string]any{"enabled": false}}), ProxySpec{Type: "http"}},
		"SOCKS5 for TCP": {base("socks", map[string]any{"version": "5", "network": "tcp"}), ProxySpec{Type: "socks5", TCP: true}},
	} {
		spec, ok := ProxyOf(c.ob)
		c.want.Host, c.want.Port, c.want.Username, c.want.Password = "gate.example.net", 8443, "u", "p"
		if !ok || spec != c.want {
			t.Fatalf("%s: %v %+v", name, ok, spec.Type)
		}
		route, err := Proxy(spec)
		if err != nil {
			t.Fatalf("%s: %v", name, err)
		}
		if again, _ := ProxyOf(route.Outbound); again != spec {
			t.Fatalf("%s: rebuilt as %+v", name, again.Type)
		}
	}
}

// An "@" in a seller's line may be part of the password rather than what
// parts the login from the address.
func TestSellerLineWithAnAtSignInThePassword(t *testing.T) {
	for line, password := range map[string]string{
		"gate.example.net:7000:user:p@ss": "p@ss",
		"203.0.113.9:7000:user:p@ss:w@rd": "p@ss:w@rd",
		"user:p@ss@gate.example.net:7000": "p@ss",
	} {
		r, err := ParseStrict(line)
		if err != nil {
			t.Fatalf("%s: %v", line, err)
		}
		if ob := r.Outbound; ob["type"] != "http" || ob["server_port"] != 7000 || ob["username"] != "user" || ob["password"] != password {
			t.Fatalf("%s: read as %v:%v", line, ob["server"], ob["server_port"])
		}
	}
	// Four parts where both pairs could be an address: the pair with an IP
	// address is the server when the other's host is a name; otherwise the
	// first pair is, as before.
	for line, want := range map[string][4]string{
		"login.with.dot:12345:198.51.100.7:8080":   {"198.51.100.7", "8080", "login.with.dot", "12345"},
		"gate.example.net:8080:login.with.dot:123": {"gate.example.net", "8080", "login.with.dot", "123"},
		"198.51.100.7:8080:203.0.113.9:1234":       {"198.51.100.7", "8080", "203.0.113.9", "1234"},
		"198.51.100.7:8080:login.with.dot:1234":    {"198.51.100.7", "8080", "login.with.dot", "1234"},
	} {
		r, err := ParseStrict(line)
		if err != nil {
			t.Fatalf("%s: %v", line, err)
		}
		ob := r.Outbound
		if ob["server"] != want[0] || ob["server_port"] != atoi(t, want[1]) || ob["username"] != want[2] || ob["password"] != want[3] {
			t.Fatalf("%s: read as %v:%v", line, ob["server"], ob["server_port"])
		}
	}
	for _, line := range []string{"user@host", "a@b:c:d", "mail@example.com:note:more:words"} {
		if _, ok := bareProxy(line); ok {
			t.Fatalf("%q is not a proxy", line)
		}
	}
}

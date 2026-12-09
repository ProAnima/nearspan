package links

import "testing"

// An HTTP proxy is added by its address, with or without a user; https
// means the proxy itself speaks TLS. It comes back as the same link.
func TestHTTPProxyLinks(t *testing.T) {
	for link, want := range map[string]struct {
		user, pass string
		tls        bool
	}{
		"http://user:pa%40ss@gate.example.net:7000#US":  {user: "user", pass: "pa@ss"},
		"http://203.0.113.9:3128":                       {},
		"https://user:secret@gate.example.net:8443#TLS": {user: "user", pass: "secret", tls: true},
	} {
		r, err := ParseStrict(link)
		if err != nil {
			t.Fatalf("%s: %v", link, err)
		}
		ob := r.Outbound
		tlsBlock, _ := ob["tls"].(map[string]any)
		if ob["type"] != "http" || asText(ob["username"]) != want.user || asText(ob["password"]) != want.pass ||
			flagOn(tlsBlock, "enabled") != want.tls {
			t.Fatalf("%s: %v", link, ob)
		}
		if !IsProxy(ob) {
			t.Fatalf("%s is a plain proxy", link)
		}
		written, err := Format(r)
		if err != nil {
			t.Fatalf("%s: %v", link, err)
		}
		again, err := ParseStrict(written)
		if err != nil || again.Outbound["server"] != ob["server"] || asText(again.Outbound["password"]) != want.pass {
			t.Fatalf("%s came back as %s: %v %v", link, written, again, err)
		}
	}
	if _, err := ParseStrict("http://gate.example.net"); err == nil {
		t.Fatal("a proxy needs a port")
	}
}

// Sellers hand proxies out without a scheme, in a few shapes; each is read
// as an HTTP proxy. Anything else is not mistaken for one.
func TestSellerProxyLines(t *testing.T) {
	for _, line := range []string{
		"gate.example.net:7000:user:pa:ss",
		"user:pa:ss@gate.example.net:7000",
		"gate.example.net:7000@user:pa:ss",
		"203.0.113.9:7000:user:pa:ss",
	} {
		r, err := ParseStrict(line)
		if err != nil {
			t.Fatalf("%s: %v", line, err)
		}
		ob := r.Outbound
		if ob["type"] != "http" || ob["server_port"] != 7000 || ob["username"] != "user" || ob["password"] != "pa:ss" {
			t.Fatalf("%s: %v", line, ob)
		}
	}
	if r, err := ParseStrict("user:secret:gate.example.net:7000"); err != nil || r.Outbound["server"] != "gate.example.net" ||
		r.Outbound["username"] != "user" {
		t.Fatalf("user:pass:host:port: %v %v", r, err)
	}
	for _, line := range []string{
		"just some words", "note: remember 8080", "a:b:c:d", "gate.example.net:7000", "localhost:1:2:3",
		"host.example.net:99999:user:pass", "user@host", "C:\\Users\\me\\file.conf",
	} {
		if _, ok := bareProxy(line); ok {
			t.Fatalf("%q is not a proxy", line)
		}
	}
	entries, err := Import("gate.example.net:7000:user:secret\nsocks5://u:p@203.0.113.9:1080#S")
	if err != nil || len(entries) != 2 || entries[0].Outbound["type"] != "http" || entries[1].Outbound["type"] != "socks" {
		t.Fatalf("a pasted list of proxies: %v %v", entries, err)
	}
}

// A proxy's address and a subscription's are both http(s) URLs.
func TestProxyURLOrSubscription(t *testing.T) {
	for text, proxy := range map[string]bool{
		"http://gate.example.net:7000":            true,
		"http://user:pass@gate.example.net:7000/": true,
		"https://user:pass@gate.example.net:8443": true,
		"https://gate.example.net:8443":           false, // as before: a subscription
		"https://sub.example.com/list?token=abc":  false,
		"https://user:pass@sub.example.com/list":  false,
		"http://sub.example.com/list":             false, // refused as a plain-http subscription
		"http://gate.example.net":                 false,
		"socks5://gate.example.net:1080":          false,
	} {
		if got := IsProxyURL(text); got != proxy {
			t.Errorf("IsProxyURL(%q) = %v", text, got)
		}
	}
}

func TestLocalServer(t *testing.T) {
	for server, local := range map[string]bool{
		"127.0.0.1": true, "localhost": true, "192.168.1.10": true, "10.0.0.2": true, "100.64.0.5": true, "::1": true,
		"203.0.113.9": false, "gate.example.net": false,
	} {
		if got := LocalServer(map[string]any{"server": server}); got != local {
			t.Errorf("LocalServer(%q) = %v", server, got)
		}
	}
}

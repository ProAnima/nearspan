package links

import (
	"bufio"
	"bytes"
	"compress/zlib"
	"encoding/base64"
	"encoding/binary"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"net/netip"
	"net/url"
	"strconv"
	"strings"
)

// IsWireGuardConf reports whether text is a WireGuard / AmneziaWG .conf.
func IsWireGuardConf(text string) bool {
	return strings.Contains(text, "[Interface]") && strings.Contains(text, "[Peer]")
}

// amneziaKeys are AmneziaWG's [Interface] settings, as in its .conf files.
var amneziaKeys = map[string]string{
	"jc": "jc", "jmin": "jmin", "jmax": "jmax",
	"s1": "s1", "s2": "s2", "s3": "s3", "s4": "s4",
	"h1": "h1", "h2": "h2", "h3": "h3", "h4": "h4",
	"i1": "i1", "i2": "i2", "i3": "i3", "i4": "i4", "i5": "i5",
}

var amneziaNumeric = map[string]bool{"jc": true, "jmin": true, "jmax": true, "s1": true, "s2": true, "s3": true, "s4": true}

// parseWireGuardConf turns a WireGuard or AmneziaWG .conf into an
// "amneziawg" outbound (plain WireGuard is AmneziaWG with no obfuscation).
func parseWireGuardConf(text, label string) (*Route, error) {
	iface, peer := map[string]string{}, map[string]string{}
	var section map[string]string
	sc := bufio.NewScanner(strings.NewReader(text))
	sc.Buffer(make([]byte, 0, 64<<10), 1<<20)
	peers := 0
	for sc.Scan() {
		line := strings.TrimSpace(sc.Text())
		if line == "" || strings.HasPrefix(line, "#") || strings.HasPrefix(line, ";") {
			continue
		}
		switch strings.ToLower(line) {
		case "[interface]":
			section = iface
			continue
		case "[peer]":
			peers++
			section = peer
			continue
		}
		k, v, ok := strings.Cut(line, "=")
		if !ok || section == nil {
			continue
		}
		section[strings.ToLower(strings.TrimSpace(k))] = strings.TrimSpace(v)
	}
	if peers != 1 {
		return nil, fmt.Errorf("a WireGuard config with %d peers is not supported (one is)", peers)
	}
	host, port, err := splitEndpoint(peer["endpoint"])
	if err != nil {
		return nil, err
	}
	ob := map[string]any{
		"type": "amneziawg", "server": host, "server_port": port,
		"private_key": iface["privatekey"], "peer_public_key": peer["publickey"],
	}
	addrs, err := prefixes(iface["address"])
	if err != nil || len(addrs) == 0 {
		return nil, fmt.Errorf("WireGuard config: bad or missing Address %q", iface["address"])
	}
	ob["address"] = addrs
	if v := peer["presharedkey"]; v != "" {
		ob["pre_shared_key"] = v
	}
	if v := peer["allowedips"]; v != "" {
		allowed, err := prefixes(v)
		if err != nil {
			return nil, fmt.Errorf("WireGuard config: bad AllowedIPs %q", v)
		}
		ob["allowed_ips"] = allowed
	}
	if v := peer["persistentkeepalive"]; v != "" {
		if n, err := strconv.Atoi(v); err == nil && n > 0 {
			ob["persistent_keepalive_interval"] = n
		}
	}
	if v := iface["mtu"]; v != "" {
		if n, err := strconv.Atoi(v); err == nil && n > 0 {
			ob["mtu"] = n
		}
	}
	amnezia := map[string]any{}
	for k, name := range amneziaKeys {
		v := iface[k]
		if v == "" {
			continue
		}
		if amneziaNumeric[k] {
			n, err := strconv.Atoi(v)
			if err != nil {
				return nil, fmt.Errorf("AmneziaWG config: %s=%q is not a number", k, v)
			}
			if n != 0 {
				amnezia[name] = n
			}
			continue
		}
		amnezia[name] = v
	}
	kind := "WireGuard"
	if len(amnezia) > 0 {
		ob["amnezia"] = amnezia
		kind = "AmneziaWG"
	}
	for _, k := range []string{"private_key", "peer_public_key"} {
		if b, err := base64.StdEncoding.DecodeString(ob[k].(string)); err != nil || len(b) != 32 {
			return nil, fmt.Errorf("WireGuard config: %s is missing or not a key", k)
		}
	}
	if label == "" {
		label = kind + " · " + host
	}
	return &Route{Label: label, Outbound: ob}, nil
}

func splitEndpoint(endpoint string) (string, int, error) {
	host, portText, err := net.SplitHostPort(strings.TrimSpace(endpoint))
	if err != nil {
		return "", 0, fmt.Errorf("WireGuard config: bad Endpoint %q", endpoint)
	}
	port, err := strconv.Atoi(portText)
	if err != nil || port < 1 || port > 65535 {
		return "", 0, fmt.Errorf("WireGuard config: bad port in Endpoint %q", endpoint)
	}
	return host, port, nil
}

func prefixes(list string) ([]string, error) {
	var out []string
	for _, item := range strings.Split(list, ",") {
		item = strings.TrimSpace(item)
		if item == "" {
			continue
		}
		if !strings.Contains(item, "/") {
			a, err := netip.ParseAddr(item)
			if err != nil {
				return nil, err
			}
			item = netip.PrefixFrom(a, a.BitLen()).String()
		}
		p, err := netip.ParsePrefix(item)
		if err != nil {
			return nil, err
		}
		out = append(out, p.String())
	}
	return out, nil
}

// parseWireGuardURI reads wireguard://<private key>@host:port?publickey=
// &address=&presharedkey=&mtu=&jc=...#label (v2rayN / Hiddify style).
func parseWireGuardURI(link string) (*Route, error) {
	u, err := url.Parse(link)
	if err != nil {
		return nil, err
	}
	q := u.Query()
	priv, _ := url.PathUnescape(u.User.Username())
	var b strings.Builder
	b.WriteString("[Interface]\nPrivateKey = " + priv + "\n")
	b.WriteString("Address = " + firstOf(q, "address", "ip") + "\n")
	if v := q.Get("mtu"); v != "" {
		b.WriteString("MTU = " + v + "\n")
	}
	for k := range amneziaKeys {
		if v := q.Get(k); v != "" {
			b.WriteString(k + " = " + v + "\n")
		}
	}
	b.WriteString("[Peer]\nPublicKey = " + firstOf(q, "publickey", "peer_public_key", "pbk") + "\n")
	if v := firstOf(q, "presharedkey", "psk"); v != "" {
		b.WriteString("PresharedKey = " + v + "\n")
	}
	b.WriteString("Endpoint = " + u.Host + "\n")
	b.WriteString("AllowedIPs = " + orDefault(firstOf(q, "allowedips"), "0.0.0.0/0, ::/0") + "\n")
	if v := q.Get("keepalive"); v != "" {
		b.WriteString("PersistentKeepalive = " + v + "\n")
	}
	label, _ := url.PathUnescape(u.Fragment)
	return parseWireGuardConf(b.String(), label)
}

func firstOf(q url.Values, keys ...string) string {
	for _, k := range keys {
		if v := q.Get(k); v != "" {
			return v
		}
	}
	return ""
}

// parseAmneziaKey reads a key the Amnezia apps share ("vpn://..."): Qt's
// qCompress of a JSON server description (a 4-byte big-endian length, then
// zlib), base64url-encoded. The AmneziaWG (or WireGuard) container's config
// inside becomes the route; other containers are not supported.
func parseAmneziaKey(link string) (*Route, error) {
	data := strings.TrimSpace(link[len("vpn://"):])
	raw, err := base64.RawURLEncoding.DecodeString(strings.TrimRight(data, "="))
	if err != nil {
		return nil, fmt.Errorf("Amnezia key: %w", err)
	}
	plain := raw
	if len(raw) > 4 {
		if r, err := zlib.NewReader(bytes.NewReader(raw[4:])); err == nil {
			if out, err := io.ReadAll(io.LimitReader(r, 4<<20)); err == nil && binary.BigEndian.Uint32(raw[:4]) == uint32(len(out)) {
				plain = out
			}
		}
	}
	var doc any
	if err := json.Unmarshal(plain, &doc); err != nil {
		return nil, errors.New("Amnezia key: not a server description")
	}
	conf := findConf(doc, 0)
	if conf == "" {
		return nil, errors.New("Amnezia key: no AmneziaWG or WireGuard server in it (only those are supported)")
	}
	label := ""
	if m, ok := doc.(map[string]any); ok {
		for _, k := range []string{"description", "name", "hostName"} {
			if v, ok := m[k].(string); ok && strings.TrimSpace(v) != "" {
				label = strings.TrimSpace(v)
				break
			}
		}
	}
	return parseWireGuardConf(conf, label)
}

// findConf looks through a JSON document for a WireGuard config; Amnezia
// keeps it in a string that is itself JSON ("last_config").
func findConf(v any, depth int) string {
	if depth > 12 {
		return ""
	}
	switch x := v.(type) {
	case string:
		// JSON first: Amnezia's last_config is JSON that holds the config.
		if s := strings.TrimSpace(x); strings.HasPrefix(s, "{") {
			var inner any
			if json.Unmarshal([]byte(s), &inner) == nil {
				return findConf(inner, depth+1)
			}
		}
		if IsWireGuardConf(x) {
			return x
		}
	case map[string]any:
		for _, k := range []string{"config", "last_config", "awg", "wireguard", "containers"} {
			if c, ok := x[k]; ok {
				if conf := findConf(c, depth+1); conf != "" {
					return conf
				}
			}
		}
		for _, c := range x {
			if conf := findConf(c, depth+1); conf != "" {
				return conf
			}
		}
	case []any:
		for _, c := range x {
			if conf := findConf(c, depth+1); conf != "" {
				return conf
			}
		}
	}
	return ""
}

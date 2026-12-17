package links

import (
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"net/url"
	"strconv"
	"strings"
)

// parseVMess reads vmess://<base64 JSON> (v2rayN's format).
func parseVMess(link string) (*Route, error) {
	raw, err := DecodeBase64(strings.TrimSpace(link[len("vmess://"):]))
	if err != nil {
		return nil, errors.New("VMess link is not base64")
	}
	var v map[string]any
	if err := json.Unmarshal(raw, &v); err != nil {
		return nil, errors.New("VMess link is not JSON")
	}
	str := func(k string) string {
		switch x := v[k].(type) {
		case string:
			return strings.TrimSpace(x)
		case float64:
			return strconv.FormatFloat(x, 'f', -1, 64)
		}
		return ""
	}
	host := str("add")
	port, err := strconv.Atoi(str("port"))
	if host == "" || err != nil || port < 1 || port > 65535 {
		return nil, errors.New("VMess link needs a server and a port")
	}
	if str("id") == "" {
		return nil, errors.New("VMess link has no user id")
	}
	ob := map[string]any{"type": "vmess", "server": host, "server_port": port, "uuid": str("id"),
		"security": orDefault(str("scy"), "auto")}
	if aid, _ := strconv.Atoi(str("aid")); aid > 0 {
		ob["alter_id"] = aid
	}
	q := url.Values{}
	for _, k := range []string{"type", "host", "path", "sni", "alpn", "fp", "pbk", "sid", "allowInsecure"} {
		if s := str(k); s != "" {
			q.Set(k, s)
		}
	}
	// "type" in a VMess link is the header of a TCP transport (none, http).
	q.Set("headerType", str("type"))
	q.Set("type", str("net"))
	if str("net") == "grpc" {
		q.Set("serviceName", str("path"))
	}
	q.Set("security", str("tls"))
	p := &parsed{q: q, host: host, port: port}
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
	label := str("ps")
	if label == "" {
		label = net.JoinHostPort(host, strconv.Itoa(port))
	}
	return &Route{Label: label, Outbound: ob}, nil
}

func (p *parsed) simpleTLS(alpn string) map[string]any {
	t := map[string]any{"enabled": true, "server_name": orDefault(p.get("sni", "peer"), p.host)}
	if truthy(p.get("insecure", "allowInsecure", "allow_insecure")) {
		t["insecure"] = true
	}
	if a := p.get("alpn"); a != "" {
		t["alpn"] = strings.Split(a, ",")
	} else if alpn != "" {
		t["alpn"] = []string{alpn}
	}
	return t
}

// parseTUIC reads tuic://uuid:password@host:port?congestion_control=&alpn=&sni=.
func parseTUIC(link string) (*Route, error) {
	p, err := split(link)
	if err != nil {
		return nil, err
	}
	uuid := p.u.User.Username()
	password, _ := p.u.User.Password()
	if uuid == "" || password == "" {
		return nil, errors.New("TUIC link needs a user id and a password")
	}
	ob := map[string]any{"type": "tuic", "server": p.host, "server_port": p.port, "uuid": uuid, "password": password,
		"congestion_control": orDefault(p.get("congestion_control", "congestion"), "bbr"), "tls": p.simpleTLS("h3")}
	if mode := p.get("udp_relay_mode"); mode != "" {
		ob["udp_relay_mode"] = mode
	}
	return &Route{Label: p.label, Outbound: ob}, nil
}

// parseHysteria reads Hysteria v1: hysteria://host:port?auth=&peer=&upmbps=&downmbps=&obfsParam=.
func parseHysteria(link string) (*Route, error) {
	p, err := split(link)
	if err != nil {
		return nil, err
	}
	if proto := p.get("protocol"); proto != "" && proto != "udp" {
		return nil, fmt.Errorf("Hysteria protocol %q is not supported", proto)
	}
	up, _ := strconv.Atoi(orDefault(p.get("upmbps", "up"), "50"))
	down, _ := strconv.Atoi(orDefault(p.get("downmbps", "down"), "100"))
	ob := map[string]any{"type": "hysteria", "server": p.host, "server_port": p.port,
		"up_mbps": up, "down_mbps": down, "tls": p.simpleTLS("hysteria")}
	if auth := p.get("auth"); auth != "" {
		ob["auth_str"] = auth
	}
	if obfs := p.get("obfsParam", "obfs"); obfs != "" {
		ob["obfs"] = obfs
	}
	return &Route{Label: p.label, Outbound: ob}, nil
}

// parseAnyTLS reads anytls://password@host:port?sni=&insecure=.
func parseAnyTLS(link string) (*Route, error) {
	p, err := split(link)
	if err != nil {
		return nil, err
	}
	password := p.u.User.Username()
	if password == "" {
		return nil, errors.New("AnyTLS link has no password")
	}
	t := p.simpleTLS("")
	if fp := p.get("fp"); fp != "" {
		t["utls"] = map[string]any{"enabled": true, "fingerprint": fp}
	}
	return &Route{Label: p.label, Outbound: map[string]any{"type": "anytls", "server": p.host, "server_port": p.port,
		"password": password, "tls": t}}, nil
}

// parseSOCKS reads socks5://[user:pass@]host:port.
func parseSOCKS(link string) (*Route, error) {
	p, err := split(link)
	if err != nil {
		return nil, err
	}
	ob := map[string]any{"type": "socks", "server": p.host, "server_port": p.port, "version": "5"}
	if user := p.u.User.Username(); user != "" {
		ob["username"] = user
		if pw, ok := p.u.User.Password(); ok {
			ob["password"] = pw
		}
	}
	return &Route{Label: p.label, Outbound: ob}, nil
}

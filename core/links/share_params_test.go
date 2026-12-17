package links

import (
	"encoding/json"
	"strings"
	"testing"
)

// A link asking for something sing-box cannot do is refused when added; a
// route that comes in but cannot reach its server is worse.
func TestShareLinkParametersAreHonoured(t *testing.T) {
	const id = "11111111-2222-3333-4444-555555555555"
	const ss = "ss://YWVzLTI1Ni1nY206cGFzcw@198.51.100.1:8388"
	for name, c := range map[string]struct {
		link string
		want []string // fragments of the outbound's JSON
	}{
		"hysteria2 port hopping in the address": {
			"hysteria2://pw@hy.example.com:443,20000-30000/?sni=hy.example.com#x",
			[]string{`"server_port":443`, `"server_ports":["443","20000:30000"]`},
		},
		"hysteria2 ports in the address, IPv6": {
			"hy2://pw@[2001:db8::1]:8443,9000-9100?insecure=1#x",
			[]string{`"server":"2001:db8::1"`, `"server_port":8443`, `"server_ports":["8443","9000:9100"]`},
		},
		"websocket early data in the path": {
			"vless://" + id + "@198.51.100.1:443?type=ws&security=tls&path=%2Fws%3Fed%3D2048&host=a.example.com#x",
			[]string{`"path":"/ws"`, `"max_early_data":2048`, `"early_data_header_name":"Sec-WebSocket-Protocol"`},
		},
		"xray's randomizednoalpn": {
			"vless://" + id + "@198.51.100.1:443?security=tls&sni=a.example.com&fp=randomizednoalpn#x",
			[]string{`"fingerprint":"randomized"`},
		},
		"simple-obfs is obfs-local": {
			ss + "?plugin=simple-obfs%3Bobfs%3Dhttp%3Bobfs-host%3Da.example.com#x",
			[]string{`"plugin":"obfs-local"`, `"plugin_opts":"obfs=http;obfs-host=a.example.com"`},
		},
		"TCP with no header": {
			"trojan://pw@198.51.100.1:443?security=tls&type=tcp&headerType=none&sni=a.example.com#x",
			[]string{`"type":"trojan"`},
		},
	} {
		r, err := Parse(c.link)
		if err != nil {
			t.Errorf("%s: %v", name, err)
			continue
		}
		b, _ := json.Marshal(r.Outbound)
		for _, w := range c.want {
			if !strings.Contains(string(b), w) {
				t.Errorf("%s: %s lacks %s", name, b, w)
			}
		}
	}
	for name, link := range map[string]string{
		"TCP with an HTTP header": "vless://" + id + "@198.51.100.1:80?type=tcp&headerType=http&host=a.example.com#x",
		"VMess with an HTTP header": "vmess://" + b64(`{"v":"2","ps":"x","add":"198.51.100.1","port":"80","id":"`+
			id+`","net":"tcp","type":"http","host":"a.example.com"}`),
		"a plugin sing-box lacks": ss + "?plugin=kcptun%3Bkey%3Dx#x",
	} {
		if r, err := Parse(link); err == nil {
			t.Errorf("%s: must be refused, got %v", name, r.Outbound)
		}
	}
}

func TestHysteriaPortsLeaveOtherLinksAlone(t *testing.T) {
	for _, link := range []string{
		"hysteria2://pw@hy.example.com:443/?sni=a.example.com#a-b,c",
		"hysteria2://user:p-w,x@hy.example.com:443?mport=1000-2000",
		"hysteria2://pw@[2001:db8::1]:443",
	} {
		if got, ports := hysteriaPorts(link); got != link || ports != "" {
			t.Errorf("%s: became %s with ports %q", link, got, ports)
		}
	}
}

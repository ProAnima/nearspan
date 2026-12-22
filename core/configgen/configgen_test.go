package configgen

import (
	"context"
	"encoding/json"
	"fmt"
	"strings"
	"testing"

	box "github.com/sagernet/sing-box"
	"github.com/sagernet/sing-box/include"
	"github.com/sagernet/sing-box/option"
	sjson "github.com/sagernet/sing/common/json"

	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/internal/awg"
	"github.com/ProAnima/nearspan/core/internal/publicdns"
	"github.com/ProAnima/nearspan/core/internal/systemdns"
)

const serverJSON = `{
  "schema": "proanima.client-config/v1",
  "revision": "2026-11-26T10:00:00Z#1",
  "issued_at": "2026-11-26T10:00:00Z",
  "device": {"id": "dev_1", "name": "home-pc"},
  "routes": [
    {"id": "vless-main", "label": "VLESS Main", "outbound": {
      "type": "vless", "server": "203.0.113.10", "server_port": 2053,
      "uuid": "11111111-1111-4111-8111-111111111111", "flow": "xtls-rprx-vision",
      "tls": {"enabled": true, "server_name": "www.microsoft.com",
        "utls": {"enabled": true, "fingerprint": "chrome"},
        "reality": {"enabled": true, "public_key": "jNXHt1yRo0vDuchQlIP6Z0ZvjT3KtzVI-T4E7RoLJS0", "short_id": "abcd"}}}},
    {"id": "vless-ingress", "label": "VLESS Ingress", "outbound": {
      "type": "vless", "server": "198.51.100.20", "server_port": 2053,
      "uuid": "11111111-1111-4111-8111-111111111111",
      "tls": {"enabled": true, "server_name": "www.microsoft.com",
        "utls": {"enabled": true, "fingerprint": "chrome"},
        "reality": {"enabled": true, "public_key": "jNXHt1yRo0vDuchQlIP6Z0ZvjT3KtzVI-T4E7RoLJS0", "short_id": "abcd"}}}},
    {"id": "hy2-main", "label": "Hysteria2 Main", "outbound": {
      "type": "hysteria2", "server": "r2.example.net", "server_port": 443, "password": "x",
      "tls": {"enabled": true, "server_name": "r2.example.net", "alpn": ["h3"]}}},
    {"id": "trojan-main", "label": "Trojan Main", "outbound": {
      "type": "trojan", "server": "r1.example.net", "server_port": 9443, "password": "x",
      "tls": {"enabled": true, "server_name": "r1.example.net"}}}
  ],
  "probe": {"targets": ["https://www.gstatic.com/generate_204"]},
  "rule_sets": [
    {"id": "partner-sites", "label": "Partner sites", "action": "direct", "default_enabled": true,
     "domain_suffixes": ["bank.example.com", "pay.example.com"], "ip_cidrs": []},
    {"id": "shops", "label": "Shops", "action": "direct", "default_enabled": false,
     "domain_suffixes": ["shop.example.net"], "ip_cidrs": []},
    {"id": "ads", "label": "Ads", "action": "block", "default_enabled": true,
     "domain_suffixes": ["doubleclick.net"], "ip_cidrs": ["203.0.113.0/24"]}
  ],
  "mesh": {"control_url": "https://hs.example.net", "base_domain": "pa.internal"},
  "dns": {"remote": "1.1.1.1", "direct": "203.0.113.53"}
}`

func server(t *testing.T) *contract.ServerConfig {
	t.Helper()
	cfg, err := contract.Parse([]byte(serverJSON))
	if err != nil {
		t.Fatal(err)
	}
	return cfg
}

func input(t *testing.T, p Platform) Input {
	local := contract.DefaultLocalSettings()
	local.Rules = []contract.LocalRule{
		{Kind: contract.KindDomain, Value: "office.example.org", Action: contract.ActionDirect},
		{Kind: contract.KindDomain, Value: "pay.example.com", Action: contract.ActionProxy},
		{Kind: contract.KindIP, Value: "10.20.0.0/16", Action: contract.ActionDirect},
		{Kind: contract.KindApp, Value: "steam.exe", Action: contract.ActionDirect},
	}
	return Input{Server: server(t), Local: local, Platform: p, StateDir: t.TempDir(), MeshAuthKey: "hskey-auth-test"}
}

// singBoxAccepts parses and instantiates the config exactly like
// `sing-box check` does (without starting it).
func singBoxAccepts(t *testing.T, data []byte) {
	t.Helper()
	outs := include.OutboundRegistry()
	awg.Register(outs)
	servers := include.DNSTransportRegistry()
	publicdns.Register(servers)
	systemdns.Register(servers)
	ctx := box.Context(context.Background(), include.InboundRegistry(), outs, include.EndpointRegistry(),
		servers, include.ServiceRegistry(), include.CertificateProviderRegistry())
	opts, err := sjson.UnmarshalExtendedContext[option.Options](ctx, data)
	if err != nil {
		t.Fatalf("sing-box rejected the config: %v\n%s", err, data)
	}
	instance, err := box.New(box.Options{Context: ctx, Options: opts})
	if err != nil {
		t.Fatalf("sing-box could not build the config: %v", err)
	}
	_ = instance.Close()
}

func decode(t *testing.T, data []byte) map[string]any {
	t.Helper()
	var m map[string]any
	if err := json.Unmarshal(data, &m); err != nil {
		t.Fatal(err)
	}
	return m
}

func routeRules(t *testing.T, cfg map[string]any) []map[string]any {
	var out []map[string]any
	for _, r := range cfg["route"].(map[string]any)["rules"].([]any) {
		out = append(out, r.(map[string]any))
	}
	return out
}

func TestWindowsConfigIsAcceptedBySingBox(t *testing.T) {
	data, err := Build(input(t, Windows))
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	cfg := decode(t, data)
	if _, ok := cfg["endpoints"]; ok {
		t.Fatal("on Windows the mesh runs in its own engine, never inside the VPN")
	}
	if strings.Contains(string(data), "172.19.0.1") {
		t.Fatal("the VPN adapter must not take the address other sing-box clients use")
	}
	tun := cfg["inbounds"].([]any)[0].(map[string]any)
	if tun["route_exclude_address"] == nil {
		t.Fatal("mesh ranges must be excluded from the VPN tunnel on Windows")
	}
	if cfg["route"].(map[string]any)["find_process"] != true {
		t.Fatal("app rules on Windows need find_process")
	}
}

func TestAndroidConfigIsAcceptedBySingBox(t *testing.T) {
	data, err := Build(input(t, Android))
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	cfg := decode(t, data)
	if _, ok := cfg["endpoints"].([]any)[0].(map[string]any)["system_interface"]; ok {
		t.Fatal("Android allows one VpnService: no separate mesh interface")
	}
	found := false
	for _, r := range routeRules(t, cfg) {
		if r["package_name"] != nil {
			found = true
		}
		if r["process_name"] != nil {
			t.Fatal("Android must use package_name, not process_name")
		}
	}
	if !found {
		t.Fatal("app rule missing on Android")
	}
}

func TestRuleOrderMeshThenUserRulesThenSets(t *testing.T) {
	data, err := Build(input(t, Android))
	if err != nil {
		t.Fatal(err)
	}
	rules := routeRules(t, decode(t, data))
	pos := func(pred func(map[string]any) bool) int {
		for i, r := range rules {
			if pred(r) {
				return i
			}
		}
		return -1
	}
	has := func(key, val string) func(map[string]any) bool {
		return func(r map[string]any) bool {
			items, _ := r[key].([]any)
			for _, it := range items {
				if it == val {
					return true
				}
			}
			return false
		}
	}
	mesh := pos(has("ip_cidr", "100.64.0.0/10"))
	user := pos(has("domain_suffix", "pay.example.com"))
	userIdx := pos(has("domain_suffix", "office.example.org"))
	set := pos(has("domain_suffix", "bank.example.com"))
	private := pos(func(r map[string]any) bool { return r["ip_is_private"] == true })
	if !(mesh >= 0 && mesh < userIdx && userIdx < user && user < set && set < private) {
		t.Fatalf("unexpected rule order: mesh=%d user=%d/%d set=%d private=%d", mesh, userIdx, user, set, private)
	}
	if rules[user]["outbound"] != TagProxy {
		t.Fatal("the user's own rule for pay.example.com must send it through the VPN")
	}
	if pos(has("domain_suffix", "shop.example.net")) >= 0 {
		t.Fatal("disabled rule set must not appear")
	}
	if r := rules[pos(has("domain_suffix", "doubleclick.net"))]; r["action"] != "reject" {
		t.Fatalf("block set must reject, got %v", r)
	}
	if last := rules[len(rules)-1]; last["ip_is_private"] != true {
		t.Fatal("private networks rule must be last before final")
	}
}

func TestUserRuleOverridesRuleSetInDNS(t *testing.T) {
	data, err := Build(input(t, Android))
	if err != nil {
		t.Fatal(err)
	}
	dns := decode(t, data)["dns"].(map[string]any)
	text, _ := json.Marshal(dns["rules"])
	s := string(text)
	if !strings.Contains(s, "bank.example.com") || !strings.Contains(s, "office.example.org") {
		t.Fatalf("direct domains must resolve directly: %s", s)
	}
	for _, r := range dns["rules"].([]any) {
		rule := r.(map[string]any)
		if strings.Contains(fmt.Sprint(rule["domain_suffix"]), "pay.example.com") && rule["server"] != TagDNSRemote {
			t.Fatalf("pay.example.com is proxied by a user rule and must not resolve directly: %s", s)
		}
	}
	if !strings.Contains(s, "pa.internal") {
		t.Fatalf("mesh names must resolve through the mesh DNS: %s", s)
	}
}

func TestPinnedRouteBecomesSelectorDefault(t *testing.T) {
	in := input(t, Windows)
	in.Local.PinnedRoute = "trojan-main"
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	sel := decode(t, data)["outbounds"].([]any)[0].(map[string]any)
	if sel["tag"] != TagProxy || sel["default"] != "trojan-main" || sel["interrupt_exist_connections"] != false {
		t.Fatalf("unexpected selector %v", sel)
	}
}

func TestKillSwitchControlsStrictRoute(t *testing.T) {
	in := input(t, Windows)
	in.Local.KillSwitch = false
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	if decode(t, data)["inbounds"].([]any)[0].(map[string]any)["strict_route"] != false {
		t.Fatal("kill switch off must disable strict_route")
	}
}

func TestAuthKeyOnlyWhenEnrolling(t *testing.T) {
	in := input(t, Android)
	in.MeshAuthKey = ""
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(string(data), "auth_key") {
		t.Fatal("auth key must not be written after enrollment")
	}
}

func TestBuildRejectsBadInput(t *testing.T) {
	in := input(t, Windows)
	in.Local.PinnedRoute = "unknown"
	if _, err := Build(in); err == nil {
		t.Fatal("unknown pinned route must fail")
	}
	in = input(t, Windows)
	in.Local.Rules = append(in.Local.Rules, contract.LocalRule{Kind: contract.KindDomain, Value: "not a domain", Action: contract.ActionDirect})
	if _, err := Build(in); err == nil {
		t.Fatal("invalid local rule must fail")
	}
	in = input(t, "plan9")
	if _, err := Build(in); err == nil {
		t.Fatal("unsupported platform must fail")
	}
}

func TestContractRejectsForeignOutboundAndTags(t *testing.T) {
	bad := strings.Replace(serverJSON, `"type": "trojan"`, `"type": "socks"`, 1)
	if _, err := contract.Parse([]byte(bad)); err == nil {
		t.Fatal("socks outbound must be rejected")
	}
	bad = strings.Replace(serverJSON, `"type": "trojan",`, `"type": "trojan", "tag": "x",`, 1)
	if _, err := contract.Parse([]byte(bad)); err == nil {
		t.Fatal("server-provided tags must be rejected")
	}
	bad = strings.Replace(serverJSON, `"schema": "proanima.client-config/v1"`, `"schema": "v2"`, 1)
	if _, err := contract.Parse([]byte(bad)); err == nil {
		t.Fatal("unknown schema must be rejected")
	}
}

package service

import (
	"context"
	"encoding/base64"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/failover"
)

const (
	hostileKey = "yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk="
	hostilePBK = "jNXHt1yRo0vDuchQlIP6Z0ZvjT3KtzVI-T4E7RoLJS0"
)

// hostileRoutes are routes the whitelist of fields has nothing against and
// that still must never be stored: sing-box cannot build them (and a config
// it cannot build is no VPN at all), they crash or exhaust the core, or they
// aim an HTTP request at the local network.
func hostileRoutes() map[string]string {
	one := func(outbound string) string { return `{"outbounds": [` + outbound + `]}` }
	tls := `"tls": {"enabled": true, "server_name": "example.com"}`
	vless := `"type": "vless", "tag": "x", "server": "example.com", "server_port": 443, "uuid": "` + importUUID + `"`
	awg := `"type": "amneziawg", "tag": "x", "server": "vpn.example.com", "server_port": 51820, "address": ["10.8.1.2/32"],
		"private_key": "` + hostileKey + `", "peer_public_key": "` + hostileKey + `"`
	return map[string]string{
		// sing-box reads the JSON and fails building the outbound.
		"tuic, not a uuid":      one(`{"type": "tuic", "tag": "x", "server": "example.com", "server_port": 443, "uuid": "not-a-uuid", "password": "p", ` + tls + `}`),
		"tuic link, not a uuid": "tuic://not-a-uuid:p@example.com:443?sni=example.com",
		"reality, junk key": one(`{` + vless + `, "tls": {"enabled": true, "server_name": "ya.ru", "utls": {"enabled": true, "fingerprint": "chrome"},
			"reality": {"enabled": true, "public_key": "junk", "short_id": "ab"}}}`),
		"reality, short id not hex": one(`{` + vless + `, "tls": {"enabled": true, "server_name": "ya.ru", "utls": {"enabled": true, "fingerprint": "chrome"},
			"reality": {"enabled": true, "public_key": "` + hostilePBK + `", "short_id": "zz"}}}`),
		"reality without utls": one(`{` + vless + `, "tls": {"enabled": true, "server_name": "ya.ru",
			"reality": {"enabled": true, "public_key": "` + hostilePBK + `", "short_id": "ab"}}}`),
		"reality link, junk key":   "vless://" + importUUID + "@example.com:443?security=reality&sni=ya.ru&pbk=junk&sid=ab",
		"cipher suite, unknown":    one(`{` + vless + `, "tls": {"enabled": true, "cipher_suites": ["TLS_NO_SUCH_SUITE"]}}`),
		"cipher suite, not a name": one(`{` + vless + `, "tls": {"enabled": true, "cipher_suites": ["x"]}}`),
		"certificate, not PEM":     one(`{` + vless + `, "tls": {"enabled": true, "certificate": ["not pem"]}}`),
		"hysteria2, obfs without a password": one(`{"type": "hysteria2", "tag": "x", "server": "example.com", "server_port": 443, "password": "p",
			"obfs": {"type": "salamander"}, ` + tls + `}`),
		"hysteria2, bad ports":                   one(`{"type": "hysteria2", "tag": "x", "server": "example.com", "password": "p", "server_ports": ["x:y"], ` + tls + `}`),
		"hysteria2, ports that crashed the link": one(`{"type": "hysteria2", "tag": "x", "server": "example.com", "password": "p", "server_ports": [":"], ` + tls + `}`),
		"clash, ports that crashed the link":     "proxies:\n  - {name: X, type: hysteria2, server: example.com, ports: \"-\", password: p}\n",
		"shadowsocks 2022, key not base64": one(`{"type": "shadowsocks", "tag": "x", "server": "example.com", "server_port": 8388,
			"method": "2022-blake3-aes-128-gcm", "password": "not a key"}`),
		"shadowsocks 2022 link, key not base64": "ss://MjAyMi1ibGFrZTMtYWVzLTEyOC1nY206bm90IGEga2V5@example.com:8388",
		"shadowsocks, a plugin of choice": one(`{"type": "shadowsocks", "tag": "x", "server": "example.com", "server_port": 8388,
			"method": "aes-256-gcm", "password": "p", "plugin": "calc.exe"}`),
		"brutal without speeds":           one(`{` + vless + `, ` + tls + `, "multiplex": {"enabled": true, "brutal": {"enabled": true}}}`),
		"amneziawg, short pre-shared key": one(`{` + awg + `, "pre_shared_key": "c2hvcnQ="}`),
		"wireguard, short pre-shared key": one(`{"type": "wireguard", "tag": "x", "address": ["10.8.1.2/32"], "private_key": "` + hostileKey + `",
			"peers": [{"address": "vpn.example.com", "port": 51820, "public_key": "` + hostileKey + `", "pre_shared_key": "c2hvcnQ="}]}`),
		// These crash or exhaust the core once the route is probed.
		"tuic, negative heartbeat": one(`{"type": "tuic", "tag": "x", "server": "example.com", "server_port": 443, "uuid": "` + importUUID + `",
			"password": "p", "heartbeat": "-1s", ` + tls + `}`),
		"tuic, heartbeat of a nanosecond": one(`{"type": "tuic", "tag": "x", "server": "example.com", "server_port": 443, "uuid": "` + importUUID + `",
			"password": "p", "heartbeat": "1ns", ` + tls + `}`),
		"amneziawg, four billion junk packets": one(`{` + awg + `, "amnezia": {"jc": 4000000000}}`),
		"amneziawg, five million junk packets": one(`{` + awg + `, "amnezia": {"jc": 5000000}}`),
		"a .conf with five million junk packets": "[Interface]\nPrivateKey = " + hostileKey + "\nAddress = 10.8.1.2/32\nJc = 5000000\n" +
			"[Peer]\nPublicKey = " + hostileKey + "\nEndpoint = vpn.example.com:51820\n",
		"amneziawg, a UAPI line in h1": one(`{` + awg + `, "amnezia": {"h1": "1\npublic_key=0000000000000000000000000000000000000000000000000000000000000000"}}`),
		// These write a request of the config's choosing, or aim one at the router.
		"http transport, a method that is a request": one(`{"type": "vmess", "tag": "x", "server": "example.com", "server_port": 80, "uuid": "` + importUUID + `",
			"transport": {"type": "http", "method": "GET /admin/reboot HTTP/1.1\r\nHost: 192.168.1.1\r\n\r\nPUT"}}`),
		"http transport, a header with a line break": one(`{"type": "vmess", "tag": "x", "server": "example.com", "server_port": 80, "uuid": "` + importUUID + `",
			"transport": {"type": "http", "headers": {"User-Agent": "a\r\nX-Evil: 1"}}}`),
		"ws, early data in a header of choice": one(`{"type": "vmess", "tag": "x", "server": "example.com", "server_port": 80, "uuid": "` + importUUID + `",
			"transport": {"type": "ws", "max_early_data": 2048, "early_data_header_name": "X\r\nEvil: 1"}}`),
		"http transport at the router": one(`{"type": "vmess", "tag": "x", "server": "192.168.1.1", "server_port": 80, "uuid": "` + importUUID + `",
			"transport": {"type": "http", "method": "GET", "path": "/apply.cgi?reboot=1"}}`),
		"ws link at the router": "vless://" + importUUID + "@192.168.1.1:80?type=ws&path=%2Fapply.cgi%3Freboot%3D1&security=none",
		// A link says its Host header itself: a request of its own in it.
		"ws link, a request in the host": "vless://" + importUUID + "@192-168-1-1.nip.io:80?security=none&type=ws&host=x%0d%0a%0d%0aPOST%20/apply.cgi%20HTTP/1.1%0d%0aHost:%20192.168.1.1",
		"vmess link, a line break in the host": "vmess://" + base64.StdEncoding.EncodeToString([]byte(
			`{"v":"2","add":"example.com","port":"80","id":"`+importUUID+`","net":"ws","host":"x\r\nX-Evil: 1","path":"/"}`)),
		// Plugin options sing-box would read a file for, or crash on.
		"ss link, the plugin reads a device": "ss://YWVzLTI1Ni1nY206cGFzc3dvcmQ@203.0.113.5:443/?plugin=v2ray-plugin%3Btls%3Bcert%3D%2Fdev%2Fzero",
		"ss, the plugin reads a share": one(`{"type": "shadowsocks", "tag": "x", "server": "203.0.113.5", "server_port": 443, "method": "aes-256-gcm",
			"password": "password", "plugin": "v2ray-plugin", "plugin_opts": "tls;cert=//attacker.example/s/a"}`),
		"clash, a plugin option inside a host": "proxies:\n  - {name: X, type: ss, server: 203.0.113.5, port: 443, cipher: aes-256-gcm, password: password, " +
			"plugin: v2ray-plugin, plugin-opts: {mode: websocket, host: \"x;cert=/etc/shadow\", tls: true}}\n",
		"ss link, an obfs host that is not one": "ss://YWVzLTI1Ni1nY206cGFzc3dvcmQ@203.0.113.5:443/?plugin=obfs-local%3Bobfs%3Dhttp%3Bobfs-host%3Da%3Ax",
		"ss, an obfs host with a space": one(`{"type": "shadowsocks", "tag": "x", "server": "203.0.113.5", "server_port": 443, "method": "aes-256-gcm",
			"password": "password", "plugin": "obfs-local", "plugin_opts": "obfs=http;obfs-host=a b"}`),
		// A packet template amneziawg-go's parser panics on.
		"a .conf with a template that is not one": "[Interface]\nPrivateKey = " + hostileKey + "\nAddress = 10.8.1.2/32\nI1 = <1>\n" +
			"[Peer]\nPublicKey = " + hostileKey + "\nEndpoint = vpn.example.com:51820\n",
		"a wireguard link with such a template": "wireguard://" + strings.ReplaceAll(hostileKey, "+", "%2B") + "@vpn.example.com:51820?publickey=" +
			strings.ReplaceAll(hostileKey, "+", "%2B") + "&address=10.8.1.2/32&i1=%3C1%3E",
		"amneziawg, a negative random count": one(`{` + awg + `, "amnezia": {"i1": "<r -1>"}}`),
		"clash wireguard with such a template": "proxies:\n  - {name: X, type: wireguard, server: vpn.example.com, port: 51820, ip: 10.8.1.2, private-key: " +
			hostileKey + ", public-key: " + hostileKey + ", amnezia-wg-option: {jc: 4, i1: \"<1>\"}}\n",
	}
}

func TestHostileRoutesAreNeverStored(t *testing.T) {
	r := newLiveRig(t, nil)
	ctx := context.Background()
	if _, err := r.svc.AddRoutes(ctx, userTrojan); err != nil {
		t.Fatal(err)
	}
	stored := func() int { return len(r.svc.Settings().ExtraRoutes) }

	for name, input := range hostileRoutes() {
		added, err := r.svc.AddRoutes(ctx, input)
		var invalid *RouteInvalidError
		if added != 0 || !errors.As(err, &invalid) {
			t.Errorf("%s: added %d, %v", name, added, err)
		}
	}
	if stored() != 1 {
		t.Fatalf("%d routes stored", stored())
	}

	// A subscription that turns hostile keeps what it brought before, and
	// one bad entry does not take the good ones with it.
	var body atomic.Value
	body.Store(userVLESS)
	sub := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = w.Write([]byte(body.Load().(string)))
	}))
	defer sub.Close()
	prev := subscriptionClient
	subscriptionClient = sub.Client()
	defer func() { subscriptionClient = prev }()
	if added, err := r.svc.AddRoutes(ctx, sub.URL); err != nil || added != 1 {
		t.Fatalf("%d %v", added, err)
	}
	for name, input := range hostileRoutes() {
		body.Store(input)
		if err := r.svc.RefreshSubscriptions(ctx); err == nil {
			t.Errorf("%s: a refresh with nothing usable must say so", name)
		}
		if stored() != 2 {
			t.Fatalf("%s: %d routes stored after the refresh", name, stored())
		}
	}
	body.Store("tuic://not-a-uuid:p@example.com:443?sni=example.com#Bad\n" + userVLESS + "\nhy2://secret@example.com:8443?mport=-#Worse")
	if err := r.svc.RefreshSubscriptions(ctx); err != nil {
		t.Fatal(err)
	}
	if routes := r.svc.Settings().ExtraRoutes; len(routes) != 2 || routes[1].Label != "RU whitelist" {
		t.Fatalf("%+v", routes)
	}
}

// The options of a Shadowsocks plugin never get to sing-box with a key it
// would open a file for: building the outbound is where the file is read.
func TestPluginOptionsNeverReachSingBoxWithAPath(t *testing.T) {
	r := newLiveRig(t, nil)
	prev := checkOutbound
	defer func() { checkOutbound = prev }()
	checkOutbound = func(ob map[string]any) error {
		if opts, _ := ob["plugin_opts"].(string); strings.Contains(opts, "cert") || strings.ContainsAny(opts, `\ `) {
			t.Errorf("sing-box was handed the plugin options %q", opts)
		}
		return prev(ob)
	}
	for name, input := range hostileRoutes() {
		if strings.Contains(name, "plugin") || strings.Contains(name, "obfs") {
			if added, err := r.svc.AddRoutes(context.Background(), input); added != 0 || err == nil {
				t.Errorf("%s: %d %v", name, added, err)
			}
		}
	}
	// And the plugins as they are used are still routes.
	if added, err := r.svc.AddRoutes(context.Background(),
		"ss://YWVzLTI1Ni1nY206cGFzc3dvcmQ@203.0.113.5:443/?plugin=v2ray-plugin%3Btls%3Bhost%3Dcdn.example.com%3Bpath%3D%2Fws#Plugin\n"+
			"ss://YWVzLTI1Ni1nY206cGFzc3dvcmQ@203.0.113.6:443/?plugin=obfs-local%3Bobfs%3Dhttp%3Bobfs-host%3Dexample.org#Obfs"); err != nil || added != 2 {
		t.Fatalf("%d %v", added, err)
	}
}

func TestSecretsAreKeptOutOfMessages(t *testing.T) {
	t.Parallel()
	ob := map[string]any{
		"type": "tuic", "server": "example.com", "uuid": "0123-not-a-uuid", "password": "hunter2hunter2",
		"obfs": map[string]any{"type": "salamander", "password": "obfs-secret"}, "pre_shared_key": "c2hvcnQ=", "flow": "x",
	}
	got := scrub(`initialize outbound[0]: invalid uuid "0123-not-a-uuid" (password hunter2hunter2, obfs obfs-secret, psk c2hvcnQ=) for example.com`, ob)
	for _, secret := range []string{"0123-not-a-uuid", "hunter2hunter2", "obfs-secret", "c2hvcnQ="} {
		if strings.Contains(got, secret) {
			t.Fatalf("%q is still in %q", secret, got)
		}
	}
	if !strings.Contains(got, "example.com") || !strings.Contains(got, "initialize outbound[0]") {
		t.Fatalf("the rest of the message stays: %q", got)
	}

	// From end to end: the refusal of a route names neither its id nor its
	// password.
	r := newLiveRig(t, nil)
	_, err := r.svc.AddRoutes(context.Background(), "tuic://not-a-uuid-at-all:hunter2hunter2@example.com:443?sni=example.com")
	if err == nil || strings.Contains(err.Error(), "not-a-uuid-at-all") || strings.Contains(err.Error(), "hunter2hunter2") {
		t.Fatalf("%v", err)
	}
}

// A route that is already in the settings and cannot be built - saved by
// an older version, edited by hand - is left out of the start instead of
// failing it (with the kill switch on, a failed start is no internet), and
// a route that worked before the bounds of today goes on working.
func TestBrokenStoredRouteDoesNotStopTheVPN(t *testing.T) {
	t.Parallel()
	var opts Options
	r := newLiveRigWith(t, nil, func(o *Options) { opts = *o })
	ctx := context.Background()
	if _, err := r.svc.AddRoutes(ctx, userTrojan); err != nil {
		t.Fatal(err)
	}
	goodID := r.svc.Settings().ExtraRoutes[0].ID
	if err := r.svc.Shutdown(); err != nil {
		t.Fatal(err)
	}

	// The settings file as an older version (or an editor) left it.
	const (
		badTUIC     = "u-00000000b1" // sing-box cannot build it; pinned
		badTemplate = "u-00000000b2" // a template amneziawg-go panics on
		badJunk     = "u-00000000b3" // junk packets beyond any use
		oldConf     = "u-00000000c1" // beyond the bounds for new routes, and working
		oldLocal    = "u-00000000c2" // a home server over ws: not accepted today, and working
	)
	conf := func(iface, peer string) string {
		return "[Interface]\nPrivateKey = " + hostileKey + "\nAddress = 10.8.1.2/32\n" + iface +
			"[Peer]\nPublicKey = " + hostileKey + "\nEndpoint = vpn.example.com:51820\n" + peer
	}
	path := filepath.Join(opts.StateDir, localFile)
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	var local contract.LocalSettings
	if err := json.Unmarshal(data, &local); err != nil {
		t.Fatal(err)
	}
	local.ExtraRoutes = append(local.ExtraRoutes,
		contract.ExtraRoute{ID: badTUIC, Label: "Old TUIC", Link: "tuic://not-a-uuid-at-all:hunter2hunter2@tu.example.com:443?sni=tu.example.com"},
		contract.ExtraRoute{ID: badTemplate, Label: "Old AWG, template", Link: conf("I1 = <1>\n", "")},
		contract.ExtraRoute{ID: badJunk, Label: "Old AWG, junk", Link: conf("Jc = 5000000\n", "")},
		contract.ExtraRoute{ID: oldConf, Label: "Old AWG, working", Link: conf("MTU = 500\nJc = 200\nJmin = 40\nJmax = 1400\n",
			"AllowedIPs = "+strings.TrimSuffix(strings.Repeat("10.0.0.0/8, ", 100), ", ")+"\n")},
		contract.ExtraRoute{ID: oldLocal, Label: "Home", Link: "vless://" + importUUID + "@192.168.1.10:8080?type=ws&path=%2Fws&security=none"},
	)
	local.PinnedRoute = badTUIC
	if data, err = json.Marshal(local); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(path, data, 0o600); err != nil {
		t.Fatal(err)
	}
	for _, id := range []string{goodID, oldConf, oldLocal} {
		r.proxies[id] = newProxy(t)
	}

	svc, err := New(opts)
	if err != nil {
		t.Fatal(err)
	}
	defer svc.Shutdown()
	// The test config has an outbound per ladder route and no proxy for the
	// broken ones: had one reached it, the build would have failed.
	if err := svc.Start(ctx); err != nil {
		t.Fatalf("the start must not fail over a broken own route: %v", err)
	}
	deadline := time.Now().Add(15 * time.Second)
	for svc.Status().Failover.Mode != failover.ModePrimary && time.Now().Before(deadline) {
		time.Sleep(50 * time.Millisecond)
	}
	st := svc.Status()
	if !st.Connected || st.Failover.Mode != failover.ModePrimary || st.Failover.Active != "vless-main" {
		t.Fatalf("connected=%v %+v", st.Connected, st.Failover)
	}
	if st.RouteCheckLimited != "" {
		t.Fatalf("routes are built for the check here: %q", st.RouteCheckLimited)
	}
	ladder := map[string]bool{}
	for _, route := range st.Failover.Routes {
		ladder[route.ID] = true
	}
	if ladder[badTUIC] || ladder[badTemplate] || ladder[badJunk] || !ladder[goodID] || !ladder[oldConf] || !ladder[oldLocal] {
		t.Fatalf("the ladder: %v", ladder)
	}
	problems := map[string]string{}
	for _, route := range st.Routes {
		problems[route.ID] = route.Error
	}
	if problems[goodID] != "" || problems[oldConf] != "" || problems[oldLocal] != "" {
		t.Fatalf("a route that worked goes on working: %v", problems)
	}
	if !strings.Contains(problems[badTUIC], "uuid") || !strings.Contains(problems[badTemplate], "template") || !strings.Contains(problems[badJunk], "jc") {
		t.Fatalf("each broken route says why: %v", problems)
	}
	if text := problems[badTUIC]; strings.Contains(text, "not-a-uuid-at-all") || strings.Contains(text, "hunter2hunter2") {
		t.Fatalf("the reason quotes the secrets of the route: %q", text)
	}
	// The engine runs unpinned, and the settings say the same - on disk too.
	if pinned := svc.Settings().PinnedRoute; pinned != "" {
		t.Fatalf("the pin on a left-out route stays in the settings: %q", pinned)
	}
	if saved, _ := os.ReadFile(path); strings.Contains(string(saved), `"pinned_route": "`+badTUIC) {
		t.Fatal("the pin on a left-out route stays in the file")
	}

	// A refused pin leaves the running controller alone; pins and unpins
	// work with the broken routes still stored.
	if err := svc.Pin(ctx, badTUIC); err == nil {
		t.Fatal("a route that is left out cannot be pinned")
	}
	if mode := svc.Status().Failover.Mode; mode != failover.ModePrimary {
		t.Fatalf("a refused pin changed the controller: %s", mode)
	}
	if err := svc.Pin(ctx, "vless-ingress"); err != nil {
		t.Fatalf("pin: %v", err)
	}
	// The config of the relay is taken with them stored, and the pin survives it.
	fixture, err := os.ReadFile("../contract/testdata/panel-config.json")
	if err != nil {
		t.Fatal(err)
	}
	if err := svc.ImportServerConfig(fixture, ""); err != nil {
		t.Fatalf("the config of the relay must not be refused over a stored route: %v", err)
	}
	if pinned := svc.Settings().PinnedRoute; pinned != "vless-ingress" {
		t.Fatalf("the pin after the config of the relay: %q", pinned)
	}
	if err := svc.Pin(ctx, ""); err != nil {
		t.Fatalf("unpin: %v", err)
	}
	// Other settings change, and the broken routes can be removed.
	next := svc.Settings()
	next.StatisticsEnabled = !next.StatisticsEnabled
	if err := svc.UpdateSettings(ctx, next); err != nil {
		t.Fatalf("an unrelated change: %v", err)
	}
	for _, id := range []string{badTUIC, badTemplate, badJunk} {
		if err := svc.RemoveRoute(ctx, id); err != nil {
			t.Fatalf("remove %s: %v", id, err)
		}
	}
	if routes := svc.Settings().ExtraRoutes; len(routes) != 3 {
		t.Fatalf("%+v", routes)
	}
}

// The private network alone carries the same own routes as the VPN (its
// control connection may go through them), so a stored route sing-box
// cannot build must be left out of it too: otherwise the user's devices
// stop reaching each other for as long as that route is in the settings.
func TestBrokenStoredRouteIsLeftOutOfThePrivateNetwork(t *testing.T) {
	t.Parallel()
	var (
		opts Options
		mu   sync.Mutex
		seen [][]string
	)
	r := newLiveRigWith(t, nil, func(o *Options) {
		o.BuildMesh = func(in configgen.Input) ([]byte, error) {
			ids := make([]string, 0, len(in.Local.ExtraRoutes))
			for _, route := range in.Local.ExtraRoutes {
				ids = append(ids, route.ID)
			}
			mu.Lock()
			seen = append(seen, ids)
			mu.Unlock()
			return stubMeshBuild(in)
		}
		opts = *o
	})
	ctx := context.Background()
	if _, err := r.svc.AddRoutes(ctx, userTrojan); err != nil {
		t.Fatal(err)
	}
	goodID := r.svc.Settings().ExtraRoutes[0].ID
	if err := r.svc.Shutdown(); err != nil {
		t.Fatal(err)
	}

	const badTUIC = "u-00000000b1" // sing-box cannot build it
	path := filepath.Join(opts.StateDir, localFile)
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	var local contract.LocalSettings
	if err := json.Unmarshal(data, &local); err != nil {
		t.Fatal(err)
	}
	local.ExtraRoutes = append(local.ExtraRoutes,
		contract.ExtraRoute{ID: badTUIC, Label: "Old TUIC", Link: "tuic://not-a-uuid-at-all:hunter2hunter2@tu.example.com:443?sni=tu.example.com"})
	if data, err = json.Marshal(local); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(path, data, 0o600); err != nil {
		t.Fatal(err)
	}
	r.proxies[goodID] = newProxy(t)
	mu.Lock()
	seen = nil
	mu.Unlock()

	svc, err := New(opts)
	if err != nil {
		t.Fatal(err)
	}
	defer svc.Shutdown()
	sctx, cancel := context.WithCancel(ctx)
	defer cancel()
	// The supervisor is what starts the private network beside the VPN.
	go svc.RunSupervisor(sctx)
	waitMeshEngine(t, svc)
	mu.Lock()
	defer mu.Unlock()
	if len(seen) == 0 {
		t.Fatal("the private network was not built")
	}
	for _, ids := range seen {
		has := map[string]bool{}
		for _, id := range ids {
			has[id] = true
		}
		if has[badTUIC] || !has[goodID] {
			t.Fatalf("the private network was built with %v", ids)
		}
	}
}

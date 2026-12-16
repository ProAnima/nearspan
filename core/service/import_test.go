package service

import (
	"context"
	"encoding/base64"
	"errors"
	"net/http"
	"net/http/httptest"
	"strconv"
	"strings"
	"sync/atomic"
	"testing"

	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/links"
)

const (
	importUUID = "11111111-1111-4111-8111-111111111111"
	importPBK  = "jNXHt1yRo0vDuchQlIP6Z0ZvjT3KtzVI-T4E7RoLJS0"

	// A sing-box config as Hiddify exports it: a group, two proxies, a
	// chained one (refused) and the service outbounds.
	singBoxInput = `{"outbounds": [
		{"type": "selector", "tag": "select", "outbounds": ["Main § 0", "Hy2 § 1"]},
		{"type": "vless", "tag": "Main § 0", "server": "203.0.113.5", "server_port": 443, "uuid": "` + importUUID + `",
		 "flow": "xtls-rprx-vision", "domain_strategy": "prefer_ipv4",
		 "tls": {"enabled": true, "server_name": "ya.ru", "utls": {"enabled": true, "fingerprint": "chrome"},
		         "reality": {"enabled": true, "public_key": "` + importPBK + `", "short_id": "ab"}},
		 "multiplex": {"enabled": false}},
		{"type": "hysteria2", "tag": "Hy2 § 1", "server": "hy.example.com", "server_port": 8443, "password": "secret",
		 "up_mbps": 50, "down_mbps": 200, "tls": {"enabled": true, "server_name": "hy.example.com"}},
		{"type": "trojan", "tag": "Chained § 2", "server": "example.org", "server_port": 443, "password": "p",
		 "detour": "Main § 0", "tls": {"enabled": true}},
		{"type": "direct", "tag": "direct"}, {"type": "dns", "tag": "dns-out"}]}`

	xrayInput = `{"remarks": "Берлин", "outbounds": [
		{"tag": "proxy", "protocol": "vmess",
		 "settings": {"vnext": [{"address": "cdn.example.com", "port": 443, "users": [{"id": "` + importUUID + `", "security": "auto"}]}]},
		 "streamSettings": {"network": "ws", "security": "tls", "tlsSettings": {"serverName": "cdn.example.com"},
		                    "wsSettings": {"path": "/ws", "headers": {"Host": "cdn.example.com"}}}},
		{"tag": "direct", "protocol": "freedom"}, {"tag": "block", "protocol": "blackhole"}]}`

	clashInput = `
proxies:
  - {name: Clash SS, type: ss, server: ss.example.com, port: 8388, cipher: aes-256-gcm, password: password}
  - {name: Clash Trojan, type: trojan, server: example.com, port: 443, password: pass, sni: example.com}
proxy-groups:
  - {name: PROXY, type: select, proxies: [Clash SS, Clash Trojan]}
`
)

func extraByLabel(t *testing.T, svc *Service) map[string]contract.ExtraRoute {
	t.Helper()
	out := map[string]contract.ExtraRoute{}
	for _, r := range svc.Settings().ExtraRoutes {
		out[r.Label] = r
	}
	return out
}

func TestConfigsOfOtherAppsBecomeOwnRoutes(t *testing.T) {
	t.Parallel()
	var opts Options
	r := newLiveRigWith(t, nil, func(o *Options) { opts = *o })
	ctx := context.Background()

	if added, err := r.svc.AddRoutes(ctx, singBoxInput); err != nil || added != 2 {
		t.Fatalf("sing-box config: %d %v", added, err)
	}
	if added, err := r.svc.AddRoutes(ctx, xrayInput); err != nil || added != 1 {
		t.Fatalf("Xray config: %d %v", added, err)
	}
	if added, err := r.svc.AddRoutes(ctx, clashInput); err != nil || added != 2 {
		t.Fatalf("Clash config: %d %v", added, err)
	}
	if again, err := r.svc.AddRoutes(ctx, singBoxInput); err != nil || again != 0 {
		t.Fatalf("the same config must not add its routes twice: %d %v", again, err)
	}

	routes := r.svc.Status().Routes
	if len(routes) != 9 {
		t.Fatalf("ladder: %+v", routes)
	}
	want := []struct{ label, protocol string }{
		{"Main", "vless"}, {"Hy2", "hysteria2"}, {"Берлин", "vmess"}, {"Clash SS", "shadowsocks"}, {"Clash Trojan", "trojan"},
	}
	for i, w := range want {
		if got := routes[4+i]; got.Label != w.label || got.Protocol != w.protocol || !got.Custom {
			t.Fatalf("route %d: %+v, want %+v", i, got, w)
		}
	}
	stored := extraByLabel(t, r.svc)
	main := stored["Main"]
	if len(main.Outbound) == 0 || !strings.HasPrefix(main.Link, "vless://") || main.Source != "" {
		t.Fatalf("a route from a config keeps its outbound and gets a link: %+v", main)
	}
	if s := string(main.Outbound); strings.Contains(s, "domain_strategy") || strings.Contains(s, `"tag"`) {
		t.Fatalf("only whitelisted fields are stored: %s", s)
	}
	if hy2 := string(stored["Hy2"].Outbound); !strings.Contains(hy2, `"up_mbps":50`) {
		t.Fatalf("what a link cannot say stays in the outbound: %s", hy2)
	}

	// The saved settings are read again by a fresh core.
	if err := r.svc.Shutdown(); err != nil {
		t.Fatal(err)
	}
	again, err := New(opts)
	if err != nil {
		t.Fatal(err)
	}
	defer again.Shutdown()
	if routes := again.Status().Routes; len(routes) != 9 || routes[4].Label != "Main" || routes[4].Protocol != "vless" {
		t.Fatalf("after a restart: %+v", routes)
	}
}

func TestUnusableInputIsRefusedWithAReason(t *testing.T) {
	r := newLiveRig(t, nil)
	ctx := context.Background()

	for _, input := range []string{"", "  \n ", "hello there", "foo://bar", "{}", `{"outbounds": [{"type": "direct"}]}`, "proxies: []"} {
		if added, err := r.svc.AddRoutes(ctx, input); added != 0 || !errors.Is(err, ErrRoutesUnrecognized) {
			t.Fatalf("%q: %d %v", input, added, err)
		}
	}
	var invalid *RouteInvalidError
	chained := `{"outbounds": [{"type": "trojan", "tag": "Chained", "server": "example.org", "server_port": 443,
		"password": "p", "detour": "warp", "tls": {"enabled": true}}]}`
	if _, err := r.svc.AddRoutes(ctx, chained); !errors.As(err, &invalid) || !strings.Contains(invalid.Detail, "detour") {
		t.Fatalf("a config must not choose where a route goes out: %v", err)
	}
	if _, err := r.svc.AddRoutes(ctx, "vless://203.0.113.5:443"); !errors.As(err, &invalid) {
		t.Fatalf("a broken link: %v", err)
	}
	// What the whitelist lets through, sing-box still has the last word on.
	prev := checkOutbound
	checkOutbound = func(map[string]any) error { return errors.New("sing-box says no") }
	_, err := r.svc.AddRoutes(ctx, userTrojan)
	checkOutbound = prev
	if !errors.As(err, &invalid) || invalid.Detail != "sing-box says no" {
		t.Fatalf("sing-box's refusal: %v", err)
	}
	if n := len(r.svc.Settings().ExtraRoutes); n != 0 {
		t.Fatalf("nothing may be stored from refused input: %d", n)
	}
}

func TestSingBoxChecksImportedOutbounds(t *testing.T) {
	t.Parallel()
	entries, err := links.Import(singBoxInput + "\n")
	if err != nil || len(entries) != 2 {
		t.Fatalf("%v %v", entries, err)
	}
	for _, e := range entries {
		if err := checkOutbound(e.Outbound); err != nil {
			t.Fatalf("%s: %v", e.Label, err)
		}
	}
	if err := checkOutbound(map[string]any{"type": "vless", "server": "example.com", "server_port": 443, "uuid": importUUID, "no_such_field": true}); err == nil {
		t.Fatal("sing-box must refuse a field it does not know")
	}
}

func TestOwnRoutesAreLimited(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	ctx := context.Background()
	var b strings.Builder
	b.WriteString("proxies:\n")
	for i := 0; i < 40; i++ {
		b.WriteString("  - {name: n" + strconv.Itoa(i) + ", type: trojan, server: s" + strconv.Itoa(i) + ".example.org, port: 443, password: p}\n")
	}
	if added, err := r.svc.AddRoutes(ctx, b.String()); err != nil || added != contract.MaxExtraRoutes {
		t.Fatalf("a big config fills the room there is: %d %v", added, err)
	}
	if _, err := r.svc.AddRoutes(ctx, userVLESS); !errors.Is(err, ErrRoutesLimit) {
		t.Fatalf("no room left: %v", err)
	}
}

func TestSubscriptionWithAConfigBody(t *testing.T) {
	r := newLiveRig(t, nil)
	ctx := context.Background()
	var body atomic.Value
	body.Store(clashInput)
	sub := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = w.Write([]byte(body.Load().(string)))
	}))
	defer sub.Close()
	prev := subscriptionClient
	subscriptionClient = sub.Client()
	defer func() { subscriptionClient = prev }()

	if added, err := r.svc.AddRoutes(ctx, sub.URL); err != nil || added != 2 {
		t.Fatalf("Clash subscription: %d %v", added, err)
	}
	before := r.svc.Settings().ExtraRoutes
	if before[0].Source != sub.URL || len(before[0].Outbound) == 0 || !strings.HasPrefix(before[0].ID, "s-") {
		t.Fatalf("%+v", before[0])
	}
	// The same body again: the same ids, so nothing reconnects.
	if err := r.svc.RefreshSubscriptions(ctx); err != nil {
		t.Fatal(err)
	}
	if after := r.svc.Settings().ExtraRoutes; len(after) != 2 || after[0].ID != before[0].ID || after[1].ID != before[1].ID {
		t.Fatalf("ids must be stable across refreshes: %+v", after)
	}
	// The provider switches to a sing-box config in base64, then to nothing useful.
	body.Store(base64.StdEncoding.EncodeToString([]byte(singBoxInput)))
	if err := r.svc.RefreshSubscriptions(ctx); err != nil {
		t.Fatal(err)
	}
	if got := extraByLabel(t, r.svc); len(got) != 2 || got["Main"].Source != sub.URL || got["Hy2"].ID == "" {
		t.Fatalf("after the format change: %+v", got)
	}
	body.Store("<html>blocked</html>")
	if err := r.svc.RefreshSubscriptions(ctx); !errors.Is(err, ErrRoutesUnrecognized) {
		t.Fatalf("a body with no routes: %v", err)
	}
	s := r.svc.Settings()
	if len(s.ExtraRoutes) != 2 || s.Subscriptions[0].Error == "" {
		t.Fatalf("a failed refresh keeps the routes and records why: %+v", s.Subscriptions)
	}
}

func TestSharingAnOwnRoute(t *testing.T) {
	r := newLiveRig(t, nil)
	ctx := context.Background()
	if _, err := r.svc.AddRoutes(ctx, userVLESS); err != nil {
		t.Fatal(err)
	}
	if _, err := r.svc.AddRoutes(ctx, singBoxInput); err != nil {
		t.Fatal(err)
	}
	stored := extraByLabel(t, r.svc)

	// A route added as a link is shared as that very link.
	info, err := r.svc.Share(stored["RU whitelist"].ID, "")
	if err != nil || info.Link != userVLESS || info.Label != "RU whitelist" {
		t.Fatalf("%+v %v", info, err)
	}
	checkQR(t, info.QR)

	// A route from a config is shared as a link written from its outbound.
	info, err = r.svc.Share(stored["Hy2"].ID, "")
	if err != nil {
		t.Fatal(err)
	}
	back, err := links.Parse(info.Link)
	if err != nil || back.Protocol() != "hysteria2" || back.Outbound["server"] != "hy.example.com" ||
		back.Outbound["password"] != "secret" || back.Label != "Hy2" {
		t.Fatalf("%q: %+v %v", info.Link, back, err)
	}
	checkQR(t, info.QR)

	if _, err := r.svc.Share("u-0000000000", ""); err == nil {
		t.Fatal("an unknown route cannot be shared")
	}
	if _, err := r.svc.Share("vless-main", ""); err == nil {
		t.Fatal("the relay's routes are not the user's to share")
	}
	if _, err := r.svc.Share("", "https://sub.example.com/x"); err == nil {
		t.Fatal("an unknown subscription cannot be shared")
	}

	sub := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = w.Write([]byte(userTrojan))
	}))
	defer sub.Close()
	prev := subscriptionClient
	subscriptionClient = sub.Client()
	defer func() { subscriptionClient = prev }()
	if _, err := r.svc.AddRoutes(ctx, sub.URL); err != nil {
		t.Fatal(err)
	}
	info, err = r.svc.Share("", sub.URL)
	if err != nil || info.Link != sub.URL {
		t.Fatalf("a subscription is shared as its URL: %+v %v", info, err)
	}
	checkQR(t, info.QR)

	// Too long for a QR code: the link is still there to copy.
	long := shareInfo("x", strings.Repeat("a", 4000))
	if long.Link == "" || long.QR == nil || len(long.QR) != 0 {
		t.Fatalf("%d rows", len(long.QR))
	}
}

// checkQR looks at the shape of a code: square, with the three finder
// patterns in its corners.
func checkQR(t *testing.T, rows []string) {
	t.Helper()
	n := len(rows)
	if n < 21 || (n-17)%4 != 0 {
		t.Fatalf("not a QR size: %d", n)
	}
	for _, row := range rows {
		if len(row) != n || strings.Trim(row, "01") != "" {
			t.Fatalf("not a square of modules: %q", row)
		}
	}
	finder := []string{"1111111", "1000001", "1011101", "1011101", "1011101", "1000001", "1111111"}
	for i, want := range finder {
		if rows[i][:7] != want || rows[i][n-7:] != want || rows[n-7+i][:7] != want {
			t.Fatalf("finder patterns are missing:\n%s", strings.Join(rows, "\n"))
		}
	}
}

// A subscription on https is not followed down to plain http, where its
// routes' keys could be read or swapped on the way; a redirect that stays on
// https is followed.
func TestSubscriptionRedirectStaysOnHTTPS(t *testing.T) {
	var plainHit atomic.Bool
	plain := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		plainHit.Store(true)
		_, _ = w.Write([]byte(singBoxInput))
	}))
	defer plain.Close()
	sub := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/down":
			http.Redirect(w, r, plain.URL+"/sub", http.StatusFound)
		case "/moved":
			http.Redirect(w, r, "/sub", http.StatusMovedPermanently)
		case "/loop":
			http.Redirect(w, r, "/loop", http.StatusFound)
		default:
			_, _ = w.Write([]byte(singBoxInput))
		}
	}))
	defer sub.Close()
	prev := subscriptionClient
	subscriptionClient = sub.Client()
	subscriptionClient.CheckRedirect = keepTLS
	defer func() { subscriptionClient = prev }()
	ctx := context.Background()

	if _, _, err := fetchSubscription(ctx, sub.URL+"/down"); err == nil || !strings.Contains(err.Error(), "plain http") {
		t.Errorf("https to http: %v", err)
	}
	if plainHit.Load() {
		t.Error("the plain http server was asked")
	}
	if _, _, err := fetchSubscription(ctx, sub.URL+"/loop"); err == nil || !strings.Contains(err.Error(), "too many redirects") {
		t.Errorf("a loop: %v", err)
	}
	if routes, _, err := fetchSubscription(ctx, sub.URL+"/moved"); err != nil || len(routes) != 2 {
		t.Errorf("https to https: %d %v", len(routes), err)
	}
}

package service

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	N "github.com/sagernet/sing/common/network"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/engine"
	"github.com/ProAnima/nearspan/core/failover"
	"github.com/ProAnima/nearspan/core/internal/fakeproxy"
)

// No test of this package asks a real server about UDP: a SOCKS5 proxy
// that is added is "not known" unless the test says what the probe answers.
func init() {
	probeSOCKSUDP = func(context.Context, N.Dialer, map[string]any) (bool, bool) { return false, false }
}

// udpProbe replaces the probe of a proxy that is being added for one test
// and counts what it was asked.
type udpProbe struct {
	mu      sync.Mutex
	asked   int
	dialers []bool // per question: was a dialer of the running VPN given
	carries bool
	known   bool
}

func stubUDPProbe(t *testing.T, carries, known bool) *udpProbe {
	t.Helper()
	p := &udpProbe{carries: carries, known: known}
	prev := probeSOCKSUDP
	probeSOCKSUDP = func(_ context.Context, dialer N.Dialer, _ map[string]any) (bool, bool) {
		p.mu.Lock()
		defer p.mu.Unlock()
		p.asked++
		p.dialers = append(p.dialers, dialer != nil)
		return p.carries, p.known
	}
	t.Cleanup(func() { probeSOCKSUDP = prev })
	return p
}

func (p *udpProbe) set(carries, known bool) {
	p.mu.Lock()
	defer p.mu.Unlock()
	p.carries, p.known = carries, known
}

func (p *udpProbe) count() int {
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.asked
}

// generatedConfigs is a BuildFunc: the config the app really generates,
// with a loopback inbound in place of the VPN adapter (which needs
// administrator rights). It keeps the last config for the test to read.
type generatedConfigs struct {
	mu   sync.Mutex
	last map[string]any
}

func (g *generatedConfigs) build(in configgen.Input) ([]byte, error) {
	data, err := configgen.Build(in)
	if err != nil {
		return nil, err
	}
	var cfg map[string]any
	if err := json.Unmarshal(data, &cfg); err != nil {
		return nil, err
	}
	g.mu.Lock()
	g.last = cfg
	g.mu.Unlock()
	var run map[string]any
	_ = json.Unmarshal(data, &run)
	run["inbounds"] = []any{map[string]any{"type": "mixed", "tag": "in", "listen": "127.0.0.1", "listen_port": 0}}
	return json.Marshal(run)
}

// outbound is an outbound of the last config, by its tag.
func (g *generatedConfigs) outbound(tag string) map[string]any {
	g.mu.Lock()
	defer g.mu.Unlock()
	items, _ := g.last["outbounds"].([]any)
	for _, item := range items {
		if ob, _ := item.(map[string]any); ob["tag"] == tag {
			return ob
		}
	}
	return nil
}

// proxyRig is a device with no relay: its own routes are all it has.
type proxyRig struct {
	t       *testing.T
	svc     *Service
	configs *generatedConfigs
}

func newProxyRig(t *testing.T) *proxyRig {
	t.Helper()
	probe := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusNoContent) }))
	t.Cleanup(probe.Close)
	configs := &generatedConfigs{}
	svc, err := New(Options{
		StateDir: t.TempDir(), Platform: configgen.Windows, Policy: fastPolicy(),
		Build: configs.build, BuildMesh: stubMeshBuild, ProbeTargets: []string{probe.URL},
		RetryBackoff: []time.Duration{100 * time.Millisecond},
	})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = svc.Shutdown() })
	return &proxyRig{t: t, svc: svc, configs: configs}
}

func (r *proxyRig) waitFor(desc string, mode failover.Mode, active string) {
	r.t.Helper()
	deadline := time.Now().Add(15 * time.Second)
	for time.Now().Before(deadline) {
		if f := r.svc.Status().Failover; f.Mode == mode && f.Active == active {
			return
		}
		time.Sleep(50 * time.Millisecond)
	}
	f := r.svc.Status().Failover
	r.t.Fatalf("%s: want %s/%q, got %s/%q", desc, mode, active, f.Mode, f.Active)
}

// add adds a proxy by its fields and returns the id it got.
func (r *proxyRig) add(in ProxyInput) string {
	r.t.Helper()
	before := map[string]bool{}
	for _, route := range r.svc.Settings().ExtraRoutes {
		before[route.ID] = true
	}
	report, err := r.svc.AddProxy(context.Background(), in)
	if err != nil || report.Added != 1 {
		r.t.Fatalf("add a proxy (%s %s:%d): %+v %v", in.Type, in.Host, in.Port, report, err)
	}
	for _, route := range r.svc.Settings().ExtraRoutes {
		if !before[route.ID] {
			return route.ID
		}
	}
	r.t.Fatal("the proxy is not in the settings")
	return ""
}

func (r *proxyRig) stored(id string) contract.ExtraRoute {
	r.t.Helper()
	for _, route := range r.svc.Settings().ExtraRoutes {
		if route.ID == id {
			return route
		}
	}
	r.t.Fatalf("no route %s", id)
	return contract.ExtraRoute{}
}

func (r *proxyRig) info(id string) RouteInfo {
	r.t.Helper()
	st := r.svc.Status()
	for _, route := range append(st.Routes, st.ServiceRoutes...) {
		if route.ID == id {
			return route
		}
	}
	r.t.Fatalf("no route %s in the status", id)
	return RouteInfo{}
}

// A password as a seller may well issue it: every character that breaks a
// URL or a "host:port:login:password" line. Made up, like the logins.
const (
	testLogin    = "buyer-17"
	testPassword = `p@ss:w/ord "#%&?' ё`
)

func fakeHTTP(t *testing.T, opts fakeproxy.Options) *fakeproxy.Proxy {
	t.Helper()
	p, err := fakeproxy.NewHTTP(opts)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(p.Close)
	return p
}

func fakeSOCKS(t *testing.T, opts fakeproxy.Options) *fakeproxy.Proxy {
	t.Helper()
	p, err := fakeproxy.NewSOCKS5(opts)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(p.Close)
	return p
}

// Two bought proxies and no relay: the proxies, added by their fields, are
// the whole failover ladder. The VPN connects through the first, moves to
// the second when the first is cut and comes back; the passwords reach the
// servers exactly as typed (the fakes refuse anything else).
func TestTwoProxiesAreTheLadderOfADeviceWithNoRelay(t *testing.T) {
	t.Parallel()
	r := newProxyRig(t)
	ctx := context.Background()
	creds := fakeproxy.Options{Username: testLogin, Password: testPassword}
	first, second := fakeHTTP(t, creds), fakeSOCKS(t, creds)

	if st := r.svc.Status(); st.CanConnect || len(st.Routes) != 0 {
		t.Fatalf("a device with no relay and no routes has nothing to connect through: %+v", st.Routes)
	}
	if _, err := r.svc.AddProxy(ctx, ProxyInput{Type: "http", Host: "127.0.0.1", Port: first.Port(), Services: true}); !errors.Is(err, ErrLastRoute) {
		t.Fatalf("with no other route a proxy cannot be kept for services: %v", err)
	}
	a := r.add(ProxyInput{Type: "http", Host: "127.0.0.1", Port: first.Port(), Username: testLogin, Password: testPassword, Name: "First"})
	b := r.add(ProxyInput{Type: "socks5", Host: "127.0.0.1", Port: second.Port(), Username: testLogin, Password: testPassword})
	st := r.svc.Status()
	if !st.CanConnect || len(st.Routes) != 2 || len(st.ServiceRoutes) != 0 || st.Routes[0].ID != a || st.Routes[1].ID != b {
		t.Fatalf("both proxies are rungs of the ladder, in the order they were added: %+v", st.Routes)
	}
	if st.Routes[0].Label != "First" || st.Routes[0].Protocol != "http" || st.Routes[1].Protocol != "socks" ||
		!strings.HasPrefix(st.Routes[1].Label, "127.0.0.1:") {
		t.Fatalf("named as asked, or by the address: %+v", st.Routes)
	}
	if !st.Routes[0].TCPOnly || st.Routes[1].TCPOnly {
		t.Fatalf("an HTTP proxy is TCP-only, a SOCKS5 proxy not known about is given UDP: %+v", st.Routes)
	}

	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	r.waitFor("connected through the first proxy", failover.ModePrimary, a)
	if first.Sessions() == 0 {
		t.Fatal("the first proxy carried the probe")
	}
	first.SetUp(false)
	r.waitFor("the first proxy is cut", failover.ModeReserve, b)
	second.SetUp(false)
	r.waitFor("both are cut", failover.ModeReconnecting, "")
	second.SetUp(true)
	r.waitFor("the second is back", failover.ModeReserve, b)
	first.SetUp(true)
	r.waitFor("the first is back and stable", failover.ModePrimary, a)

	// What the routes are used for still follows the rules of any route.
	if err := r.svc.SetRouteUse(ctx, b, true, false); err != nil {
		t.Fatalf("one of two rungs may be kept for services: %v", err)
	}
	if err := r.svc.SetRouteUse(ctx, a, true, false); !errors.Is(err, ErrLastRoute) {
		t.Fatalf("the last rung stays in the ladder: %v", err)
	}
	if st := r.svc.Status(); len(st.Routes) != 1 || len(st.ServiceRoutes) != 1 {
		t.Fatalf("one rung, one route for services: %+v %+v", st.Routes, st.ServiceRoutes)
	}
	if err := r.svc.SetRouteUse(ctx, b, false, false); err != nil {
		t.Fatal(err)
	}
	if len(r.svc.Status().Routes) != 2 {
		t.Fatal("back in the ladder")
	}
}

// A proxy added by its fields is stored like any own route, and nothing the
// service says about it afterwards holds its password, except the share
// link the user asks for.
func TestProxyByFieldsIsStoredAndItsPasswordStaysPut(t *testing.T) {
	t.Parallel()
	r := newProxyRig(t)
	ctx := context.Background()

	id := r.add(ProxyInput{Type: "https", Host: " gate.example.net ", Port: 8443, Username: testLogin, Password: testPassword, Name: "  Bought\n one "})
	stored := r.stored(id)
	if !strings.HasPrefix(id, "u-") || stored.Label != "Bought one" || stored.Source != "" || stored.Services {
		t.Fatalf("an own route for all traffic: %+v", stored.Label)
	}
	view := ProxyView(stored)
	if view == nil || *view != (ProxyInfo{Type: "https", Host: "gate.example.net", Port: 8443, Username: testLogin, HasPassword: true}) {
		t.Fatalf("the form's view of it: %+v", view)
	}
	for name, v := range map[string]any{"the status": r.svc.Status(), "the form's view": view} {
		if raw, _ := json.Marshal(v); strings.Contains(string(raw), testPassword) || strings.Contains(string(raw), "p@ss") {
			t.Fatalf("%s holds the password", name)
		}
	}
	shared, err := r.svc.Share(id, "")
	if err != nil || !strings.HasPrefix(shared.Link, "https://"+testLogin+":") || !strings.Contains(shared.Link, "@gate.example.net:8443") {
		t.Fatalf("the share link: %v", err)
	}
	// The link is the same proxy: read back, it has the password as typed.
	again, err := contract.ExtraRoute{ID: "u-0000000001", Label: "x", Link: shared.Link}.Route()
	if err != nil || again.Outbound["password"] != testPassword || again.Outbound["username"] != testLogin {
		t.Fatalf("the share link does not read back as the same proxy: %v", err)
	}

	// The same proxy again is nothing new.
	report, err := r.svc.AddProxy(ctx, ProxyInput{Type: "https", Host: "gate.example.net", Port: 8443, Username: testLogin, Password: testPassword, Name: "Bought one"})
	if err != nil || report.Added != 0 || len(r.svc.Settings().ExtraRoutes) != 1 {
		t.Fatalf("a duplicate: %+v %v", report, err)
	}
	// Kept for services when asked, and the report names it.
	report, err = r.svc.AddProxy(ctx, ProxyInput{Type: "socks5", Host: "198.51.100.7", Port: 1080, Services: true})
	if err != nil || report.Added != 1 || report.Services != 1 || len(report.ServiceIDs) != 1 {
		t.Fatalf("a proxy for chosen services: %+v %v", report, err)
	}
	if got := r.info(report.ServiceIDs[0]); !got.Services || got.TCPOnly {
		t.Fatalf("the route for services: %+v", got)
	}

	// What cannot be a proxy is refused, and the refusal does not repeat
	// the password.
	for name, in := range map[string]ProxyInput{
		"no address":         {Type: "socks5", Port: 1080, Password: testPassword, Username: testLogin},
		"no port":            {Type: "socks5", Host: "gate.example.net", Password: testPassword, Username: testLogin},
		"a port too large":   {Type: "http", Host: "gate.example.net", Port: 70000, Password: testPassword, Username: testLogin},
		"an unknown type":    {Type: "socks4", Host: "gate.example.net", Port: 1080, Password: testPassword, Username: testLogin},
		"a URL for a host":   {Type: "http", Host: "http://gate.example.net/x", Port: 80, Password: testPassword, Username: testLogin},
		"a host with a tab":  {Type: "http", Host: "gate.example\t.net", Port: 80, Password: testPassword, Username: testLogin},
		"password, no login": {Type: "http", Host: "gate.example.net", Port: 80, Password: testPassword},
		"a login too long":   {Type: "socks5", Host: "gate.example.net", Port: 80, Username: strings.Repeat("u", 300), Password: testPassword},
		"a password too long": {Type: "socks5", Host: "gate.example.net", Port: 80, Username: testLogin,
			Password: testPassword + strings.Repeat("x", 300)},
	} {
		_, err := r.svc.AddProxy(ctx, in)
		var invalid *RouteInvalidError
		if !errors.As(err, &invalid) {
			t.Fatalf("%s: %v", name, err)
		}
		if strings.Contains(err.Error(), "p@ss") {
			t.Fatalf("%s: the refusal repeats the password", name)
		}
	}
	if len(r.svc.Settings().ExtraRoutes) != 2 {
		t.Fatal("a refused proxy is not stored")
	}
}

// Editing a proxy keeps its id, and with it everything that names the
// route: the rules, a rule set, the pin, the order, what it is used for.
// The stored password is kept when the form leaves it empty.
func TestEditingAProxyKeepsWhatPointsAtIt(t *testing.T) {
	t.Parallel()
	r := newProxyRig(t)
	ctx := context.Background()
	original := ProxyInput{Type: "http", Host: "gate.example.net", Port: 7000, Username: testLogin, Password: testPassword, Name: "Bought"}
	ladderOne := r.add(ProxyInput{Type: "socks5", Host: "198.51.100.7", Port: 1080, Name: "Main"})
	if _, err := r.svc.AddRoutes(ctx, userTrojan); err != nil {
		t.Fatal(err)
	}
	original.Services = true
	id := r.add(original)

	next := r.svc.Settings()
	trojan := next.ExtraRoutes[1].ID
	next.RuleSets["media"] = true
	next.RuleSetRoutes = map[string]string{"media": id}
	next.Rules = append(next.Rules,
		contract.LocalRule{Kind: contract.KindDomain, Value: "ai.example.com", Action: contract.ActionProxy, Route: id})
	next.RouteOrder = []string{trojan, ladderOne}
	next.PinnedRoute = ladderOne
	if err := r.svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}

	// The pinned rung of the ladder: another server, another type.
	if err := r.svc.EditProxy(ctx, ladderOne, ProxyInput{Type: "https", Host: "203.0.113.9", Port: 443, Name: "Main, moved"}); err != nil {
		t.Fatal(err)
	}
	// The route for services: another type, address and login. The stored
	// password is not sent to what may be another server: an empty field is
	// refused, in words the form can show, and nothing changes.
	moved := ProxyInput{Type: "socks5", Host: "gate2.example.net", Port: 7001, Username: "buyer-18"}
	unmoved, _ := json.Marshal(r.svc.Settings())
	var refused *RouteInvalidError
	if err := r.svc.EditProxy(ctx, id, moved); !errors.Is(err, ErrProxyPasswordNeeded) || !errors.As(err, &refused) {
		t.Fatalf("a moved proxy with the password left empty: %v", err)
	}
	if after, _ := json.Marshal(r.svc.Settings()); string(after) != string(unmoved) {
		t.Fatal("a refused move changed the settings")
	}
	moved.Password = testPassword
	if err := r.svc.EditProxy(ctx, id, moved); err != nil {
		t.Fatal(err)
	}

	got := r.svc.Settings()
	if len(got.ExtraRoutes) != 3 || got.ExtraRoutes[0].ID != ladderOne || got.ExtraRoutes[1].ID != trojan || got.ExtraRoutes[2].ID != id {
		t.Fatalf("the routes keep their ids and places: %v", []string{got.ExtraRoutes[0].ID, got.ExtraRoutes[1].ID, got.ExtraRoutes[2].ID})
	}
	if got.PinnedRoute != ladderOne || len(got.RouteOrder) != 2 || got.RouteOrder[1] != ladderOne ||
		got.RuleSetRoutes["media"] != id || got.Rules[len(got.Rules)-1].Route != id {
		t.Fatalf("what named the routes still does: pin %q, order %v, sets %v", got.PinnedRoute, got.RouteOrder, got.RuleSetRoutes)
	}
	if !got.ExtraRoutes[2].Services || got.ExtraRoutes[0].Services {
		t.Fatal("what each route is used for is kept")
	}
	if view := ProxyView(got.ExtraRoutes[0]); view == nil || *view != (ProxyInfo{Type: "https", Host: "203.0.113.9", Port: 443}) ||
		got.ExtraRoutes[0].Label != "Main, moved" {
		t.Fatalf("the edited rung: %+v", view)
	}
	if view := ProxyView(got.ExtraRoutes[2]); view == nil ||
		*view != (ProxyInfo{Type: "socks5", Host: "gate2.example.net", Port: 7001, Username: "buyer-18", HasPassword: true}) ||
		got.ExtraRoutes[2].Label != "gate2.example.net:7001" {
		t.Fatalf("the edited route for services: %+v", view)
	}
	st := r.svc.Status()
	if len(st.Routes) != 2 || st.Routes[0].ID != trojan || st.Routes[1].ID != ladderOne || st.Routes[1].Protocol != "http" ||
		len(st.ServiceRoutes) != 1 || st.ServiceRoutes[0].Protocol != "socks" {
		t.Fatalf("the status after the edit: %+v %+v", st.Routes, st.ServiceRoutes)
	}
	password := func() any {
		route, err := r.stored(id).Route()
		if err != nil {
			t.Fatal(err)
		}
		return route.Outbound["password"]
	}
	if password() != testPassword {
		t.Fatal("the password typed with the move is stored")
	}
	if shared, err := r.svc.Share(id, ""); err != nil || !strings.HasPrefix(shared.Link, "socks5://buyer-18:") ||
		!strings.Contains(shared.Link, "@gate2.example.net:7001") {
		t.Fatalf("the share link follows the edit: %v", err)
	}
	// The same server (its name in other letters), another login and name,
	// the field left empty: the stored password stays.
	if err := r.svc.EditProxy(ctx, id, ProxyInput{Type: "SOCKS5", Host: "Gate2.Example.NET", Port: 7001, Username: "buyer-19",
		Name: "Renamed"}); err != nil || password() != testPassword {
		t.Fatalf("an empty password field keeps the stored password on the same server: %v", err)
	}

	// A new password replaces it; no login means no password either.
	edit := ProxyInput{Type: "socks5", Host: "gate2.example.net", Port: 7001, Username: "buyer-18", Password: "another one"}
	if err := r.svc.EditProxy(ctx, id, edit); err != nil || password() != "another one" {
		t.Fatalf("a new password: %v", err)
	}
	edit.Username, edit.Password = "", ""
	if err := r.svc.EditProxy(ctx, id, edit); err != nil || password() != nil || ProxyView(r.stored(id)).HasPassword {
		t.Fatalf("no login, no password: %v", err)
	}

	// The proxy as it first was can be added again: its old id is taken by
	// the edited route, so it gets another.
	original.Services = false
	back := r.add(original)
	if back == id || back == ladderOne || len(r.svc.Settings().ExtraRoutes) != 4 {
		t.Fatalf("the re-added proxy took a stored route's id: %s", back)
	}
	if view := ProxyView(r.stored(id)); view.Host != "gate2.example.net" {
		t.Fatalf("the edited route was written over: %+v", view)
	}

	// What cannot be edited, and an edit that is refused, change nothing.
	before, _ := json.Marshal(r.svc.Settings())
	if err := r.svc.EditProxy(ctx, "u-0000000000", edit); !errors.Is(err, ErrRouteNotFound) {
		t.Fatalf("an unknown route: %v", err)
	}
	if err := r.svc.EditProxy(ctx, trojan, edit); !errors.Is(err, ErrNotProxy) {
		t.Fatalf("a route that is not a proxy: %v", err)
	}
	var invalid *RouteInvalidError
	bad := ProxyInput{Type: "http", Host: "gate.example.net", Port: 0, Username: testLogin, Password: testPassword}
	if err := r.svc.EditProxy(ctx, back, bad); !errors.As(err, &invalid) || strings.Contains(err.Error(), "p@ss") {
		t.Fatalf("an edit with no port: %v", errors.As(err, &invalid))
	}
	if after, _ := json.Marshal(r.svc.Settings()); string(after) != string(before) {
		t.Fatal("a refused edit changed the settings")
	}
	if ProxyView(r.stored(trojan)) != nil {
		t.Fatal("a route that is not a proxy has no form")
	}
	fromSubscription := r.stored(back)
	fromSubscription.Source = "https://sub.example.com/x"
	if ProxyView(fromSubscription) != nil {
		t.Fatal("a subscription's route is not edited here: the next refresh would undo it")
	}
}

// A SOCKS5 proxy is asked about UDP when it is added (free text or the
// form) and edited, an HTTP proxy never; what it says is stored with the
// route and decides whether the route is TCP-only.
func TestUDPIsAskedWhenAProxyIsStored(t *testing.T) {
	r := newProxyRig(t)
	ctx := context.Background()
	probe := stubUDPProbe(t, true, true)

	withUDP := r.add(ProxyInput{Type: "socks5", Host: "198.51.100.7", Port: 1080})
	if got := r.stored(withUDP); got.UDP != contract.UDPYes || r.info(withUDP).TCPOnly {
		t.Fatalf("a SOCKS5 proxy that carries UDP: %q", got.UDP)
	}
	probe.set(false, true)
	without := r.add(ProxyInput{Type: "socks5", Host: "198.51.100.8", Port: 1080})
	if got := r.stored(without); got.UDP != contract.UDPNo || !r.info(without).TCPOnly {
		t.Fatalf("a SOCKS5 proxy that carries none: %q", got.UDP)
	}
	probe.set(false, false)
	unknown := r.add(ProxyInput{Type: "socks5", Host: "198.51.100.9", Port: 1080})
	if got := r.stored(unknown); got.UDP != "" || r.info(unknown).TCPOnly {
		t.Fatalf("a SOCKS5 proxy that could not be reached is given UDP until it is known: %q", got.UDP)
	}
	if probe.count() != 3 {
		t.Fatalf("each was asked once: %d", probe.count())
	}
	plain := r.add(ProxyInput{Type: "http", Host: "198.51.100.10", Port: 8080})
	if probe.count() != 3 || r.stored(plain).UDP != "" || !r.info(plain).TCPOnly {
		t.Fatal("an HTTP proxy is TCP-only and is not asked")
	}

	// Free text: every SOCKS5 proxy in it is asked, nothing else is.
	probe.set(true, true)
	report, err := r.svc.AddRoutesReport(ctx, "socks5://198.51.100.11:1080#One\nsocks5://198.51.100.12:1080#Two\n"+
		"198.51.100.13:8080:"+testLogin+":secret-word\n"+userTrojan)
	if err != nil || report.Added != 4 || probe.count() != 5 {
		t.Fatalf("free text: %+v %v, asked %d", report, err, probe.count())
	}
	if len(report.ServiceIDs) != report.Services || report.Services != 3 {
		t.Fatalf("the proxies of a free-text add are kept for services and named: %+v", report)
	}
	for _, route := range r.svc.Settings().ExtraRoutes {
		if (route.Label == "One" || route.Label == "Two") && route.UDP != contract.UDPYes {
			t.Fatalf("%s: %q", route.Label, route.UDP)
		}
	}

	// An edit that moves the proxy asks again; a new name alone does not.
	probe.set(false, true)
	if err := r.svc.EditProxy(ctx, withUDP, ProxyInput{Type: "socks5", Host: "198.51.100.7", Port: 1080, Name: "Renamed"}); err != nil {
		t.Fatal(err)
	}
	if got := r.stored(withUDP); got.UDP != contract.UDPYes || got.Label != "Renamed" || probe.count() != 5 {
		t.Fatalf("a rename keeps what is known: %q, asked %d", got.UDP, probe.count())
	}
	if err := r.svc.EditProxy(ctx, withUDP, ProxyInput{Type: "socks5", Host: "198.51.100.77", Port: 1080, Name: "Renamed"}); err != nil {
		t.Fatal(err)
	}
	if got := r.stored(withUDP); got.UDP != contract.UDPNo || probe.count() != 6 {
		t.Fatalf("another server is asked again: %q, asked %d", got.UDP, probe.count())
	}
	if err := r.svc.EditProxy(ctx, withUDP, ProxyInput{Type: "http", Host: "198.51.100.77", Port: 1080, Name: "Renamed"}); err != nil {
		t.Fatal(err)
	}
	if got := r.stored(withUDP); got.UDP != "" || probe.count() != 6 {
		t.Fatalf("an HTTP proxy has nothing to know: %q", got.UDP)
	}
	for _, d := range probe.dialers {
		if d {
			t.Fatal("with the VPN off the proxy is asked straight from this device")
		}
	}
}

// "Check the exit" asks a SOCKS5 proxy about UDP again, through the running
// VPN, and stores what it says. An answer through it is "yes"; only a clear
// refusal is "no" (the VPN's config then limits it to TCP); silence, or a
// proxy that cannot be reached, says nothing and changes nothing - a lost
// packet does not take UDP away from a proxy known to carry it, and nothing
// is reconnected for it.
func TestCheckingTheExitAsksAboutUDPAgain(t *testing.T) {
	r := newProxyRig(t)
	ctx := context.Background()
	web, socks := fakeHTTP(t, fakeproxy.Options{}), fakeSOCKS(t, fakeproxy.Options{})
	viaHTTP := r.add(ProxyInput{Type: "http", Host: "127.0.0.1", Port: web.Port()})
	viaSOCKS := r.add(ProxyInput{Type: "socks5", Host: "127.0.0.1", Port: socks.Port()})

	var mu sync.Mutex
	asked := 0
	answer, fails := engine.UDPCarries, false
	prevExit, prevAsk := exitOf, askRouteUDP
	t.Cleanup(func() { exitOf, askRouteUDP = prevExit, prevAsk })
	exitOf = func(_ *engine.Engine, _ context.Context, id string) (engine.Exit, error) {
		mu.Lock()
		defer mu.Unlock()
		if fails {
			return engine.Exit{}, errors.New("no answer")
		}
		return engine.Exit{IP: "203.0.113.77", Country: "DE"}, nil
	}
	askRouteUDP = func(_ context.Context, dialer N.Dialer, _ map[string]any) engine.UDPAnswer {
		mu.Lock()
		defer mu.Unlock()
		if dialer == nil {
			t.Error("the proxy is asked through the running engine")
		}
		asked++
		return answer
	}
	set := func(a engine.UDPAnswer, f bool) {
		mu.Lock()
		defer mu.Unlock()
		answer, fails = a, f
	}
	count := func() int {
		mu.Lock()
		defer mu.Unlock()
		return asked
	}
	running := func() *engine.Engine {
		r.svc.mu.Lock()
		defer r.svc.mu.Unlock()
		return r.svc.engine
	}

	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	r.waitFor("connected", failover.ModePrimary, viaHTTP)
	if ob := r.configs.outbound(viaSOCKS); ob == nil || ob["network"] != nil {
		t.Fatalf("a SOCKS5 proxy not known about is given UDP, as in 0.1.14: %v", ob["network"])
	}
	if ob := r.configs.outbound(viaHTTP); ob == nil || ob["type"] != "http" {
		t.Fatal("the HTTP proxy is an outbound of the config")
	}

	if exit, err := r.svc.RouteExit(ctx, viaHTTP); err != nil || exit.IP != "203.0.113.77" || count() != 0 {
		t.Fatalf("an HTTP proxy has an exit and is not asked about UDP: %+v %v, asked %d", exit, err, count())
	}
	set(engine.UDPCarries, true)
	if _, err := r.svc.RouteExit(ctx, viaSOCKS); err == nil || r.stored(viaSOCKS).UDP != "" {
		t.Fatal("a check that failed says nothing about UDP")
	}
	set(engine.UDPCarries, false)
	if exit, err := r.svc.RouteExit(ctx, viaSOCKS); err != nil || exit.Country != "DE" {
		t.Fatalf("the exit: %+v %v", exit, err)
	}
	if got := r.stored(viaSOCKS); got.UDP != contract.UDPYes || r.info(viaSOCKS).TCPOnly {
		t.Fatalf("what the proxy said is stored: %q", got.UDP)
	}
	r.waitFor("connected", failover.ModePrimary, viaHTTP)
	if ob := r.configs.outbound(viaSOCKS); ob == nil || ob["network"] != nil {
		t.Fatalf("a SOCKS5 proxy known to carry UDP is not limited: %v", ob["network"])
	}

	// Silence, or a proxy out of reach, keeps "yes" and the running VPN.
	before := running()
	for _, a := range []engine.UDPAnswer{engine.UDPSilent, engine.UDPUnreached} {
		set(a, false)
		asked := count()
		if _, err := r.svc.RouteExit(ctx, viaSOCKS); err != nil || count() != asked+1 {
			t.Fatalf("%s: %v", a, err)
		}
		if got := r.stored(viaSOCKS); got.UDP != contract.UDPYes || r.info(viaSOCKS).TCPOnly {
			t.Fatalf("%s: a lost exchange took UDP away: %q", a, got.UDP)
		}
		if running() != before {
			t.Fatalf("%s: the VPN was reconnected for nothing", a)
		}
	}

	// A clear refusal is "no".
	set(engine.UDPRefused, false)
	if _, err := r.svc.RouteExit(ctx, viaSOCKS); err != nil || r.stored(viaSOCKS).UDP != contract.UDPNo || !r.info(viaSOCKS).TCPOnly {
		t.Fatalf("and the other way round: %v", err)
	}
	r.waitFor("connected again with the new config", failover.ModePrimary, viaHTTP)
	if ob := r.configs.outbound(viaSOCKS); ob == nil || ob["network"] != "tcp" {
		t.Fatalf("a SOCKS5 proxy that refused UDP is limited to TCP: %v", ob["network"])
	}
	// The same answer again changes nothing.
	before = running()
	if _, err := r.svc.RouteExit(ctx, viaSOCKS); err != nil || r.stored(viaSOCKS).UDP != contract.UDPNo || running() != before {
		t.Fatalf("the same answer again: %v", err)
	}

	// With the VPN running a proxy that is added is asked past the VPN
	// adapter, through an outbound of the running engine.
	probe := stubUDPProbe(t, false, true)
	r.add(ProxyInput{Type: "socks5", Host: "198.51.100.7", Port: 1080})
	if len(probe.dialers) != 1 || !probe.dialers[0] {
		t.Fatalf("the probe of a new proxy goes through the running engine: %v", probe.dialers)
	}
}

// A subscription's SOCKS5 routes are asked about UDP when they come in. One
// found to carry UDP keeps that across refreshes; the others are asked
// again each time, as nothing else asks them.
func TestSubscriptionProxiesAreAskedAboutUDP(t *testing.T) {
	r := newProxyRig(t)
	ctx := context.Background()
	probe := stubUDPProbe(t, true, true)
	var body atomic.Value
	body.Store("socks5://198.51.100.21:1080#First\n" + userTrojan)
	sub := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = w.Write([]byte(body.Load().(string)))
	}))
	defer sub.Close()
	prev := subscriptionClient
	subscriptionClient = sub.Client()
	defer func() { subscriptionClient = prev }()
	udpOf := func() map[string]string {
		out := map[string]string{}
		for _, route := range r.svc.Settings().ExtraRoutes {
			out[route.Label] = route.UDP
		}
		return out
	}

	if added, err := r.svc.AddRoutes(ctx, sub.URL); err != nil || added != 2 {
		t.Fatalf("the subscription: %d %v", added, err)
	}
	if got := udpOf(); got["First"] != contract.UDPYes || probe.count() != 1 {
		t.Fatalf("asked when it came in: %v, asked %d", got, probe.count())
	}
	if err := r.svc.RefreshSubscriptions(ctx); err != nil {
		t.Fatal(err)
	}
	if got := udpOf(); got["First"] != contract.UDPYes || probe.count() != 1 {
		t.Fatalf("a proxy known to carry UDP is not asked again: %v, asked %d", got, probe.count())
	}

	probe.set(false, true)
	body.Store("socks5://198.51.100.21:1080#First\nsocks5://198.51.100.22:1080#Second\n" + userTrojan)
	if err := r.svc.RefreshSubscriptions(ctx); err != nil {
		t.Fatal(err)
	}
	if got := udpOf(); got["First"] != contract.UDPYes || got["Second"] != contract.UDPNo || probe.count() != 2 {
		t.Fatalf("only the new proxy is asked: %v, asked %d", got, probe.count())
	}
	// Its server learns UDP: the next refresh finds out, and the route stops
	// being TCP-only.
	probe.set(true, true)
	if err := r.svc.RefreshSubscriptions(ctx); err != nil {
		t.Fatal(err)
	}
	if got := udpOf(); got["Second"] != contract.UDPYes || probe.count() != 3 {
		t.Fatalf("a proxy not known to carry UDP is asked again: %v, asked %d", got, probe.count())
	}
	for _, route := range r.svc.Status().Routes {
		if route.TCPOnly {
			t.Fatalf("%s is still TCP-only", route.Label)
		}
	}
}

package service

import (
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"sync"
	"testing"
	"time"

	N "github.com/sagernet/sing/common/network"

	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/failover"
	"github.com/ProAnima/nearspan/core/internal/fakeproxy"
)

// gate holds whatever calls wait() until open() is called, and says when
// the first call came.
type gate struct {
	reached chan struct{}
	release chan struct{}
	once    sync.Once
}

func newGate() *gate { return &gate{reached: make(chan struct{}), release: make(chan struct{})} }

func (g *gate) wait() {
	g.once.Do(func() { close(g.reached) })
	<-g.release
}

func (g *gate) open() { close(g.release) }

// whileHeld runs op in the background, waits until it is held at g, runs
// meanwhile, lets op go on and returns its error.
func whileHeld(t *testing.T, g *gate, op func() error, meanwhile func()) error {
	t.Helper()
	done := make(chan error, 1)
	go func() { done <- op() }()
	select {
	case <-g.reached:
	case err := <-done:
		t.Fatalf("finished without waiting: %v", err)
	case <-time.After(10 * time.Second):
		t.Fatal("never reached the slow part")
	}
	meanwhile()
	g.open()
	select {
	case err := <-done:
		return err
	case <-time.After(20 * time.Second):
		t.Fatal("did not finish")
	}
	return nil
}

// reportsOff switches route reports off, as the user does in Settings.
func reportsOff(t *testing.T, svc *Service) {
	t.Helper()
	next := svc.Settings()
	off := false
	next.ServerReports = &off
	if err := svc.UpdateSettings(context.Background(), next); err != nil {
		t.Fatal(err)
	}
}

func reportsStayOff(t *testing.T, svc *Service, what string) {
	t.Helper()
	if svc.Settings().ServerReportsOn() {
		t.Fatalf("%s wrote the settings it started with over a change made meanwhile", what)
	}
}

// A subscription is fetched and its proxies asked about UDP for seconds;
// a setting changed meanwhile survives the refresh, whether the refresh
// changes routes or only the subscription's time.
func TestASettingChangedDuringASlowRefreshSurvives(t *testing.T) {
	for _, routesChange := range []bool{true, false} {
		r := newProxyRig(t)
		ctx := context.Background()
		var (
			mu   sync.Mutex
			body = "socks5://198.51.100.21:1080#First\n" + userTrojan
			held *gate
		)
		sub := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
			mu.Lock()
			g, text := held, body
			mu.Unlock()
			if g != nil {
				g.wait()
			}
			_, _ = w.Write([]byte(text))
		}))
		defer sub.Close()
		prev := subscriptionClient
		subscriptionClient = sub.Client()
		defer func() { subscriptionClient = prev }()
		if added, err := r.svc.AddRoutes(ctx, sub.URL); err != nil || added != 2 {
			t.Fatalf("the subscription: %d %v", added, err)
		}
		before := r.svc.Settings().Subscriptions[0].UpdatedAt

		g := newGate()
		mu.Lock()
		held = g
		if routesChange {
			body = "socks5://198.51.100.22:1080#Second\n" + userTrojan
		}
		mu.Unlock()
		err := whileHeld(t, g, func() error { return r.svc.RefreshSubscriptions(ctx) }, func() { reportsOff(t, r.svc) })
		if err != nil {
			t.Fatal(err)
		}
		reportsStayOff(t, r.svc, "a refresh")
		got := r.svc.Settings()
		labels := map[string]bool{}
		for _, route := range got.ExtraRoutes {
			labels[route.Label] = true
		}
		if routesChange && (!labels["Second"] || labels["First"]) {
			t.Fatalf("the refresh's routes: %v", labels)
		}
		if !routesChange && (!labels["First"] || got.Subscriptions[0].UpdatedAt < before) {
			t.Fatalf("the refresh's time: %v %d", labels, got.Subscriptions[0].UpdatedAt)
		}
	}
}

// slowUDPProbe makes the probe of a proxy that is being stored wait at g.
func slowUDPProbe(t *testing.T, g *gate, carries, known bool) {
	t.Helper()
	prev := probeSOCKSUDP
	probeSOCKSUDP = func(context.Context, N.Dialer, map[string]any) (bool, bool) {
		g.wait()
		return carries, known
	}
	t.Cleanup(func() { probeSOCKSUDP = prev })
}

// Adding or editing a SOCKS5 proxy asks it about UDP for seconds; a setting
// changed meanwhile, or a route added meanwhile, survives.
func TestASettingChangedWhileAProxyIsAskedSurvives(t *testing.T) {
	r := newProxyRig(t)
	ctx := context.Background()
	web := fakeHTTP(t, fakeproxy.Options{})
	first := r.add(ProxyInput{Type: "http", Host: "127.0.0.1", Port: web.Port()})

	// AddProxy.
	g := newGate()
	slowUDPProbe(t, g, true, true)
	var report AddReport
	err := whileHeld(t, g, func() error {
		var err error
		report, err = r.svc.AddProxy(ctx, ProxyInput{Type: "socks5", Host: "198.51.100.7", Port: 1080, Name: "Asked"})
		return err
	}, func() {
		reportsOff(t, r.svc)
		if _, err := r.svc.AddRoutes(ctx, userTrojan); err != nil {
			t.Fatal(err)
		}
	})
	if err != nil || report.Added != 1 {
		t.Fatalf("add: %+v %v", report, err)
	}
	reportsStayOff(t, r.svc, "adding a proxy")
	if got := r.svc.Settings().ExtraRoutes; len(got) != 3 || got[0].ID != first || got[1].Label != "Spare" ||
		got[2].Label != "Asked" || got[2].UDP != contract.UDPYes {
		t.Fatalf("the routes after the add: %+v", got)
	}
	asked := r.svc.Settings().ExtraRoutes[2].ID

	// EditProxy: another server, asked again.
	on := true
	next := r.svc.Settings()
	next.ServerReports = &on
	if err := r.svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}
	g = newGate()
	slowUDPProbe(t, g, false, true)
	err = whileHeld(t, g, func() error {
		return r.svc.EditProxy(ctx, asked, ProxyInput{Type: "socks5", Host: "198.51.100.8", Port: 1080, Name: "Moved"})
	}, func() { reportsOff(t, r.svc) })
	if err != nil {
		t.Fatal(err)
	}
	reportsStayOff(t, r.svc, "editing a proxy")
	if got := r.stored(asked); got.Label != "Moved" || got.UDP != contract.UDPNo {
		t.Fatalf("the edited proxy: %+v", got)
	}

	// AddRoutesReport (free text with a SOCKS5 proxy).
	next = r.svc.Settings()
	next.ServerReports = &on
	if err := r.svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}
	g = newGate()
	slowUDPProbe(t, g, true, true)
	err = whileHeld(t, g, func() error {
		_, err := r.svc.AddRoutesReport(ctx, "socks5://198.51.100.9:1080#Pasted")
		return err
	}, func() { reportsOff(t, r.svc) })
	if err != nil {
		t.Fatal(err)
	}
	reportsStayOff(t, r.svc, "pasting a proxy")
	if got := r.svc.Settings().ExtraRoutes; len(got) != 4 || got[3].Label != "Pasted" || got[3].UDP != contract.UDPYes {
		t.Fatalf("the routes after the paste: %+v", got)
	}
}

// A new subscription is fetched for seconds: a setting changed meanwhile
// survives.
func TestASettingChangedWhileASubscriptionIsAddedSurvives(t *testing.T) {
	r := newProxyRig(t)
	ctx := context.Background()
	g := newGate()
	sub := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		g.wait()
		_, _ = w.Write([]byte(userTrojan))
	}))
	defer sub.Close()
	prev := subscriptionClient
	subscriptionClient = sub.Client()
	defer func() { subscriptionClient = prev }()
	err := whileHeld(t, g, func() error {
		_, err := r.svc.AddRoutes(ctx, sub.URL)
		return err
	}, func() { reportsOff(t, r.svc) })
	if err != nil {
		t.Fatal(err)
	}
	reportsStayOff(t, r.svc, "adding a subscription")
	if got := r.svc.Settings(); len(got.Subscriptions) != 1 || len(got.ExtraRoutes) != 1 {
		t.Fatalf("the subscription: %+v", got.Subscriptions)
	}
}

// SOCKS5 proxies stored by 0.1.14 have no "udp": they are given UDP as
// then, and asked once in the background after the service starts. The
// answers are stored and reach the running VPN the way every change does;
// a proxy that cannot be reached stays unknown (and keeps UDP).
func TestStoredProxiesAreAskedAboutUDPAfterTheStart(t *testing.T) {
	r := newProxyRig(t)
	ctx := context.Background()
	web := fakeHTTP(t, fakeproxy.Options{})
	viaHTTP := r.add(ProxyInput{Type: "http", Host: "127.0.0.1", Port: web.Port()})
	// As 0.1.14 stored them: no "udp".
	const noUDP, withUDP, away, edited = "u-00000000e1", "u-00000000e2", "u-00000000e3", "u-00000000e4"
	next := r.svc.Settings()
	next.ExtraRoutes = append(next.ExtraRoutes,
		contract.ExtraRoute{ID: noUDP, Label: "No UDP", Link: "socks5://198.51.100.31:1080"},
		contract.ExtraRoute{ID: withUDP, Label: "UDP", Link: "socks5://198.51.100.32:1080"},
		contract.ExtraRoute{ID: away, Label: "Away", Link: "socks5://198.51.100.33:1080"},
		contract.ExtraRoute{ID: edited, Label: "Asked meanwhile", Link: "socks5://198.51.100.34:1080"},
	)
	if err := r.svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}
	for _, id := range []string{noUDP, withUDP, away} {
		if r.info(id).TCPOnly {
			t.Fatalf("%s: a proxy not asked yet is given UDP, as in 0.1.14", id)
		}
	}
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	r.waitFor("connected", failover.ModePrimary, viaHTTP)
	if ob := r.configs.outbound(noUDP); ob == nil || ob["network"] != nil {
		t.Fatalf("not limited before it is asked: %v", ob)
	}

	var mu sync.Mutex
	asked := map[string]int{}
	throughEngine := true
	prev, prevDelay := probeSOCKSUDP, storedUDPDelay
	t.Cleanup(func() { probeSOCKSUDP, storedUDPDelay = prev, prevDelay })
	storedUDPDelay = 10 * time.Millisecond
	probeSOCKSUDP = func(_ context.Context, dialer N.Dialer, ob map[string]any) (bool, bool) {
		mu.Lock()
		defer mu.Unlock()
		server, _ := ob["server"].(string)
		asked[server]++
		throughEngine = throughEngine && dialer != nil
		switch server {
		case "198.51.100.31":
			return false, true
		case "198.51.100.32":
			return true, true
		case "198.51.100.34":
			// Asked by "Check the exit" while this probe ran: that answer wins.
			if err := r.svc.noteUDP(context.Background(), edited, contract.UDPYes); err != nil {
				t.Error(err)
			}
			return false, true
		}
		return false, false
	}
	refresher, stop := context.WithCancel(ctx)
	defer stop()
	go r.svc.RunRefresher(refresher)
	deadline := time.Now().Add(15 * time.Second)
	for r.stored(noUDP).UDP == "" && time.Now().Before(deadline) {
		time.Sleep(20 * time.Millisecond)
	}
	if got := r.stored(noUDP).UDP; got != contract.UDPNo || !r.info(noUDP).TCPOnly {
		t.Fatalf("a proxy found to carry no UDP: %q", got)
	}
	if got := r.stored(withUDP).UDP; got != contract.UDPYes || r.info(withUDP).TCPOnly {
		t.Fatalf("a proxy found to carry UDP: %q", got)
	}
	if got := r.stored(away).UDP; got != "" || r.info(away).TCPOnly {
		t.Fatalf("a proxy that cannot be reached stays unknown and keeps UDP: %q", got)
	}
	if got := r.stored(edited).UDP; got != contract.UDPYes {
		t.Fatalf("an answer stored meanwhile is not written over: %q", got)
	}
	r.waitFor("connected again", failover.ModePrimary, viaHTTP)
	deadline = time.Now().Add(15 * time.Second)
	for time.Now().Before(deadline) {
		if ob := r.configs.outbound(noUDP); ob != nil && ob["network"] == "tcp" {
			break
		}
		time.Sleep(20 * time.Millisecond)
	}
	if ob := r.configs.outbound(noUDP); ob == nil || ob["network"] != "tcp" {
		t.Fatalf("the running VPN's config limits it to TCP: %v", ob)
	}
	mu.Lock()
	if asked["198.51.100.31"] != 1 || asked["198.51.100.32"] != 1 || asked["198.51.100.33"] != 1 || !throughEngine {
		t.Fatalf("each was asked once, through the running engine: %v %v", asked, throughEngine)
	}
	mu.Unlock()

	// Asked once per start: nothing asks again by itself.
	if err := r.svc.askStoredUDP(ctx); err != nil {
		t.Fatal(err)
	}
	mu.Lock()
	defer mu.Unlock()
	if asked["198.51.100.31"] != 1 || asked["198.51.100.33"] != 2 {
		t.Fatalf("only the unknown one is asked again: %v", asked)
	}
}

// An imported proxy with settings the form cannot hold (a TLS server name)
// is not edited as fields: rebuilt from the form it would lose them.
func TestAnImportedProxyWithMoreThanTheFormIsNotEdited(t *testing.T) {
	t.Parallel()
	r := newProxyRig(t)
	ctx := context.Background()
	config := `{"outbounds": [{"type": "http", "tag": "cdn", "server": "gate.example.net", "server_port": 443,
	  "username": "u", "password": "p", "tls": {"enabled": true, "server_name": "cdn.example.net"}}]}`
	if added, err := r.svc.AddRoutes(ctx, config); err != nil || added != 1 {
		t.Fatalf("import: %d %v", added, err)
	}
	route := r.svc.Settings().ExtraRoutes[0]
	if ProxyView(route) != nil {
		t.Fatal("the form is offered for a proxy it cannot hold")
	}
	before := r.svc.Settings()
	err := r.svc.EditProxy(ctx, route.ID, ProxyInput{Type: "https", Host: "gate.example.net", Port: 443, Username: "u",
		Name: "Renamed"})
	if !errors.Is(err, ErrNotProxy) {
		t.Fatalf("an edit: %v", err)
	}
	if after := r.svc.Settings(); string(after.ExtraRoutes[0].Outbound) != string(before.ExtraRoutes[0].Outbound) {
		t.Fatal("the refused edit changed the route")
	}
}

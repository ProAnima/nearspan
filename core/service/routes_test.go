package service

import (
	"context"
	"encoding/base64"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"

	"github.com/ProAnima/nearspan/core/failover"
)

const (
	userVLESS  = "vless://11111111-1111-4111-8111-111111111111@203.0.113.5:443?security=reality&type=tcp&sni=ya.ru&pbk=jNXHt1yRo0vDuchQlIP6Z0ZvjT3KtzVI-T4E7RoLJS0&sid=ab&fp=chrome#RU%20whitelist"
	userTrojan = "trojan://pass@example.com:443?sni=example.com#Spare"
)

func TestUserRoutesAndSubscriptions(t *testing.T) {
	r := newLiveRig(t, nil)
	ctx := context.Background()

	added, err := r.svc.AddRoutes(ctx, userVLESS+"\n\n"+userTrojan+"\nvmess://unsupported")
	if err != nil || added != 2 {
		t.Fatalf("add links: %d %v", added, err)
	}
	if again, _ := r.svc.AddRoutes(ctx, userVLESS); again != 0 {
		t.Fatal("the same link must not be added twice")
	}
	if _, err := r.svc.AddRoutes(ctx, "vmess://unsupported"); err == nil {
		t.Fatal("input with no usable link must fail")
	}

	var body atomic.Value
	body.Store(base64.StdEncoding.EncodeToString([]byte("hy2://s@example.com:8443?sni=example.com#Sub%201\nss://YWVzLTI1Ni1nY206cGFzc3dvcmQ@example.com:8388#Sub%202")))
	sub := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = w.Write([]byte(body.Load().(string)))
	}))
	defer sub.Close()
	prev := subscriptionClient
	subscriptionClient = sub.Client()
	defer func() { subscriptionClient = prev }()

	// (With a path: an http URL that is only a host and a port is a proxy.)
	if _, err := r.svc.AddRoutes(ctx, strings.Replace(sub.URL, "https", "http", 1)+"/list"); err == nil {
		t.Fatal("plain http subscriptions must be refused")
	}
	if added, err := r.svc.AddRoutes(ctx, sub.URL); err != nil || added != 2 {
		t.Fatalf("add subscription: %d %v", added, err)
	}
	routes := r.svc.Status().Routes
	if len(routes) != 8 || !routes[4].Custom || routes[7].Source != SubscriptionID(sub.URL) || routes[4].Label != "RU whitelist" {
		t.Fatalf("ladder: %+v", routes)
	}

	// The provider changed its servers: refresh replaces the subscription's routes only.
	body.Store("trojan://new@example.org:443?sni=example.org#Sub%20new")
	if err := r.svc.RefreshSubscriptions(ctx); err != nil {
		t.Fatal(err)
	}
	routes = r.svc.Status().Routes
	if len(routes) != 7 || routes[6].Label != "Sub new" || routes[4].Label != "RU whitelist" {
		t.Fatalf("after refresh: %+v", routes)
	}

	if err := r.svc.RemoveSubscription(ctx, sub.URL); err != nil {
		t.Fatal(err)
	}
	if err := r.svc.RemoveRoute(ctx, routes[5].ID); err != nil {
		t.Fatal(err)
	}
	if n := len(r.svc.Status().Routes); n != 5 {
		t.Fatalf("after removals: %d routes", n)
	}
}

func TestFailoverReachesTheUsersOwnRoute(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	ctx := context.Background()
	// A user route that works through its own switchable proxy.
	userProxy := newProxy(t)
	if _, err := r.svc.AddRoutes(ctx, userTrojan); err != nil {
		t.Fatal(err)
	}
	userID := r.svc.Status().Routes[4].ID
	r.proxies[userID] = userProxy
	if err := r.svc.Start(ctx); err != nil {
		t.Fatal(err)
	}
	r.waitFor("our primary first", failover.ModePrimary, "vless-main")

	r.set(false, "vless-main", "vless-ingress", "hy2-main", "trojan-main")
	r.waitFor("all our routes cut: the user's own route takes over", failover.ModeReserve, userID)

	r.set(true, "vless-main")
	r.waitFor("our primary back", failover.ModePrimary, "vless-main")
}

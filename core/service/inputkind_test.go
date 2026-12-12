package service

import (
	"context"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

// The app asks what a QR code or the clipboard holds before it offers it:
// the answer names the kind and whether everything in it is stored, and
// asking changes nothing.
func TestInputKindSaysWhatTextHoldsWithoutAddingIt(t *testing.T) {
	r := newLiveRig(t, nil)
	ctx := context.Background()
	link := "vless://" + importUUID + "@203.0.113.5:443?encryption=none&security=reality&sni=ya.ru&fp=chrome&pbk=" +
		importPBK + "&sid=ab&type=tcp#Mine"

	for _, text := range []string{"", "hello there", "example.com", "http://example.com/sub", strings.Repeat("a", maxKindInput+1)} {
		if kind, known := r.svc.InputKind(text); kind != "" || known {
			t.Fatalf("%.40q: %q %v, want nothing", text, kind, known)
		}
	}
	if kind, known := r.svc.InputKind(link); kind != InputRoutes || known {
		t.Fatalf("a new link: %q %v", kind, known)
	}
	if kind, known := r.svc.InputKind(singBoxInput); kind != InputRoutes || known {
		t.Fatalf("a new config: %q %v", kind, known)
	}
	if n := len(r.svc.Settings().ExtraRoutes); n != 0 {
		t.Fatalf("asking added %d routes", n)
	}

	if _, err := r.svc.AddRoutes(ctx, link); err != nil {
		t.Fatal(err)
	}
	if kind, known := r.svc.InputKind("  " + link + "\n"); kind != InputRoutes || !known {
		t.Fatalf("a stored link: %q %v", kind, known)
	}
	// One stored link and one new one: there is something to add.
	if _, known := r.svc.InputKind(link + "\n" + strings.Replace(link, "203.0.113.5", "203.0.113.6", 1)); known {
		t.Fatal("a list with a new link must not count as stored")
	}

	sub := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		_, _ = w.Write([]byte(clashInput))
	}))
	defer sub.Close()
	prev := subscriptionClient
	subscriptionClient = sub.Client()
	defer func() { subscriptionClient = prev }()
	if kind, known := r.svc.InputKind(sub.URL); kind != InputSubscription || known {
		t.Fatalf("a new subscription: %q %v", kind, known)
	}
	if _, err := r.svc.AddRoutes(ctx, sub.URL); err != nil {
		t.Fatal(err)
	}
	if kind, known := r.svc.InputKind(sub.URL); kind != InputSubscription || !known {
		t.Fatalf("a stored subscription: %q %v", kind, known)
	}
	// A proxy's address is a route, not a subscription.
	if kind, _ := r.svc.InputKind("https://user:pass@proxy.example.com:8443"); kind != InputRoutes {
		t.Fatalf("an https proxy: %q", kind)
	}
}

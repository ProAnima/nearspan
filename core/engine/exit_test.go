package engine

import (
	"context"
	"io"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"
)

// Exit reads the address and the country from the trace a route's traffic
// gets back, falls through to the next URL, and fails on a dead route.
func TestExit(t *testing.T) {
	trace := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/broken" {
			http.Error(w, "no", http.StatusBadGateway)
			return
		}
		_, _ = io.WriteString(w, "fl=1f1\nh=example\nip=203.0.113.77\nts=1.0\nloc=us\ntls=off\n")
	}))
	defer trace.Close()
	prev := exitURLs
	exitURLs = []string{trace.URL + "/broken", trace.URL + "/cdn-cgi/trace"}
	defer func() { exitURLs = prev }()

	e, _, _ := start(t, nil)
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	exit, err := e.Exit(ctx, "good")
	if err != nil || exit.IP != "203.0.113.77" || exit.Country != "US" {
		t.Fatalf("exit: %+v %v", exit, err)
	}
	if _, err := e.Exit(ctx, "proxy"); err != nil {
		t.Fatalf("the VPN's own route (the selector) can be asked too: %v", err)
	}
	if _, err := e.Exit(ctx, "dead"); err == nil {
		t.Fatal("a route that does not answer has no exit")
	}
	if _, err := e.Exit(ctx, "nope"); err == nil {
		t.Fatal("an unknown route is an error")
	}
}

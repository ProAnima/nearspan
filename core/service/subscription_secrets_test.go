package service

import (
	"context"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/ProAnima/nearspan/core/links"
)

// A subscription's URL holds a token and a route's link a key: neither is in
// the error of a download or of a link that does not read, which go into the
// settings, the status and the log.
func TestErrorsHideAddressesAndLinks(t *testing.T) {
	const token, key = "SUBTOKEN-41c7", "route-key-93"
	sub := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch {
		case strings.HasSuffix(r.URL.Path, "/badlink"):
			_, _ = w.Write([]byte("trojan://" + key + "@203.0.113.5:44x3#One\n"))
		case strings.HasSuffix(r.URL.Path, "/badredirect"):
			w.Header().Set("Location", "/sub/"+token+"/%zz")
			w.WriteHeader(http.StatusFound)
		default:
			http.Redirect(w, r, r.URL.Path, http.StatusFound)
		}
	}))
	prev := subscriptionClient
	subscriptionClient = sub.Client()
	subscriptionClient.CheckRedirect = keepTLS
	defer func() { subscriptionClient = prev }()

	check := func(name, want string, err error) {
		t.Helper()
		if err == nil || !strings.Contains(err.Error(), want) {
			t.Errorf("%s: %v; want an error with %q", name, err, want)
			return
		}
		if strings.Contains(err.Error(), token) || strings.Contains(err.Error(), key) {
			t.Errorf("%s: the error tells a secret: %v", name, err)
		}
	}
	for path, want := range map[string]string{
		"/loop": "too many redirects", "/badredirect": "unreachable", "/badlink": "invalid link",
	} {
		_, _, err := fetchSubscription(context.Background(), sub.URL+"/sub/"+token+path)
		check(path, want, err)
	}
	sub.Close()
	_, _, err := fetchSubscription(context.Background(), sub.URL+"/sub/"+token)
	check("a server that is down", "unreachable", err)

	for _, link := range []string{
		"trojan://" + key + "@203.0.113.5:44x3", "vless://a:" + key + "/x@203.0.113.5:443",
		"wireguard://" + key + "@203.0.113.5:5x?publickey=a", "hysteria2://" + key + "@[203.0.113.5:443",
	} {
		_, err := links.Parse(link)
		check(link, "invalid link", err)
	}
}

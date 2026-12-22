package engine

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/internal/systemdns"
)

// The engine says why a sign-in failed in words only. A refusal makes a
// server ask for a new key, so nothing else may look like one.
func TestARefusedKeyIsToldFromAServerNotReached(t *testing.T) {
	for text, refused := range map[string]bool{
		"": false,
		`fetch control key: Get "https://hs.example.com/key?v=138": lookup hs.example.com: no such host`: false,
		"fetch control key: 502 Bad Gateway":                                                 false,
		`register request: Post "https://hs.example.com/machine/register": context canceled`: false,
		"register request: http 500: ":                                                       false,
		"register request: http 503: starting":                                               false,
		"register request: http 429: slow down":                                              false,
		"register request: http 408: ":                                                       false,
		"getNoiseClient: dial tcp: i/o timeout":                                              false,
		"node registration rate limited; will retry after 1m0s":                              false,
		"context deadline exceeded":                                                          false,
		"Internal Server Error":                                                              false,
		"register request: http 401: AuthKey not found":                                      true,
		"register request: http 403: ":                                                       true,
		"invalid pre auth key":                                                               true,
		"authkey expired":                                                                    true,
		"auth-key not found":                                                                 true,
		"authkey already used":                                                               true,
		"invalid key: unable to validate API key":                                            true,
		"node has expired":                                                                   true,
		"machine is not authorized":                                                          true,
		"requested tags [tag:x] are invalid or not permitted":                                true,
		// The server's word as well, about its own trouble.
		"control server is too old; no noise key":                     false,
		"json: cannot unmarshal string into Go value of type int":     false,
		"registration timed out":                                      false,
		"rate limited: try again in 5s":                               false,
		"database is locked":                                          false,
		"failed to connect to `host=/var/run user=hs database=hs`":    false,
		"looking up machine: context deadline exceeded":               false,
		"register request: http 500: loading auth key: database gone": false,
	} {
		if got := signIn(text); got.Refused != refused || got.Error != strings.TrimSpace(text) {
			t.Errorf("%q: %+v, want refused %v", text, got, refused)
		}
	}
}

// The reason is said once.
func TestSignInSaysTheReasonOnce(t *testing.T) {
	const want = `fetch control key: Get "https://hs.example.com/key?v=1": lookup hs.example.com: no such host`
	got := signIn(`fetch control key: Get "https://hs.example.com/key?v=1": lookup hs.example.com: ` +
		`(exchange6: no such host | exchange4: no such host)`)
	if got.Error != want || got.Refused {
		t.Errorf("%+v", got)
	}
}

// A server's engine finds the private network's server by the machine's own
// DNS though the config's DNS server is out of reach, and says that signing
// in failed without calling the key refused.
func TestMeshFindsItsServerByTheMachinesDNS(t *testing.T) {
	var asked atomic.Int32
	hs := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/key" {
			asked.Add(1)
		}
		w.WriteHeader(http.StatusInternalServerError)
	}))
	defer hs.Close()
	config, err := json.Marshal(map[string]any{
		"log": map[string]any{"disabled": true},
		"dns": map[string]any{"servers": []any{
			map[string]any{"type": "https", "tag": configgen.TagDNSDirect, "server": "127.0.0.1", "server_port": freePort(t)},
			map[string]any{"type": systemdns.Type, "tag": configgen.TagDNSSystem, "upstream": configgen.TagDNSDirect},
		}},
		"endpoints": []any{map[string]any{
			"type": "tailscale", "tag": configgen.TagMesh, "state_directory": t.TempDir(), "taildrop_directory": t.TempDir(),
			"control_url": strings.Replace(hs.URL, "127.0.0.1", "localhost", 1), "hostname": "test", "auth_key": "hskey-auth-test",
			"domain_resolver": configgen.TagDNSSystem,
		}},
		"outbounds": []any{map[string]any{"type": "direct", "tag": configgen.TagDirect}},
		"route":     map[string]any{"final": configgen.TagDirect, "default_domain_resolver": configgen.TagDNSSystem},
	})
	if err != nil {
		t.Fatal(err)
	}
	e, err := StartMesh(context.Background(), config)
	if err != nil {
		t.Fatal(err)
	}
	defer e.Close()
	deadline := time.Now().Add(30 * time.Second)
	for {
		last := MeshSignIn(e.Mesh())
		if asked.Load() > 0 && last.Error != "" {
			if last.Refused || !strings.Contains(last.Error, "500") {
				t.Errorf("the server is in trouble, and the sign-in says %+v", last)
			}
			return
		}
		if time.Now().After(deadline) {
			t.Fatalf("asked %d times, the sign-in: %+v", asked.Load(), last)
		}
		time.Sleep(50 * time.Millisecond)
	}
}

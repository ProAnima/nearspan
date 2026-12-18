package engine

import (
	"context"
	"fmt"
	"reflect"
	"testing"
	"time"
)

func TestCheckHosts(t *testing.T) {
	got := checkHosts([]string{
		"https://www.gstatic.com/generate_204", "http://127.0.0.1:8080/x", "https://[::1]/y",
		"https://cp.cloudflare.com/generate_204", "https://www.gstatic.com/other", "::bad",
	})
	want := []string{"www.gstatic.com", "cp.cloudflare.com"}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("checkHosts = %v, want %v", got, want)
	}
}

// dnsConfig resolves probe.test from a fixed table when known is set and
// sends every other name to a DNS server that does not exist.
func dnsConfig(mixedPort, deadDNS int, known bool) []byte {
	final := "dead"
	if known {
		final = "table"
	}
	return []byte(fmt.Sprintf(`{
  "log": {"level": "error"},
  "dns": {"servers": [
    {"type": "hosts", "tag": "table", "predefined": {"probe.test": "127.0.0.1"}},
    {"type": "udp", "tag": "dead", "server": "127.0.0.1", "server_port": %d}
  ], "final": %q},
  "inbounds": [{"type": "mixed", "tag": "mixed-in", "listen": "127.0.0.1", "listen_port": %d}],
  "outbounds": [
    {"type": "selector", "tag": "proxy", "outbounds": ["good"], "default": "good"},
    {"type": "direct", "tag": "good"}
  ],
  "route": {"final": "proxy"}
}`, deadDNS, final, mixedPort))
}

func TestCheckDNSSaysWhetherNamesResolve(t *testing.T) {
	for _, known := range []bool{true, false} {
		e, err := Start(context.Background(), dnsConfig(freePort(t), freePort(t), known),
			[]string{"http://probe.test/generate_204"}, nil)
		if err != nil {
			t.Fatal(err)
		}
		ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
		err = e.CheckDNS(ctx)
		cancel()
		_ = e.Close()
		if known && err != nil {
			t.Errorf("a name the DNS knows: %v", err)
		}
		if !known && err == nil {
			t.Error("names resolve through a DNS server that does not exist")
		}
	}
}

func TestCheckDNSWithAddressesOnly(t *testing.T) {
	e, _, _ := start(t, nil)
	if err := e.CheckDNS(context.Background()); err != nil {
		t.Fatalf("targets given as addresses: %v", err)
	}
}

//go:build windows

package wifi

import (
	"encoding/binary"
	"testing"
)

// attributes builds WLAN_CONNECTION_ATTRIBUTES with an SSID and security.
func attributes(ssid string, enabled bool, auth uint32) []byte {
	b := make([]byte, attributesSize)
	binary.LittleEndian.PutUint32(b[ssidOffset:], uint32(len(ssid)))
	copy(b[ssidOffset+4:], ssid)
	if enabled {
		binary.LittleEndian.PutUint32(b[securityOffset:], 1)
	}
	binary.LittleEndian.PutUint32(b[securityOffset+8:], auth)
	return b
}

// Only a network with a password counts as secured: open, WEP and OWE are
// open to anyone who comes near.
func TestParseAttributes(t *testing.T) {
	for _, c := range []struct {
		name    string
		enabled bool
		auth    uint32
		want    Security
	}{
		{"open", false, 1, SecurityOpen},
		{"WEP", true, 2, SecurityOpen},
		{"WPA2-PSK", true, 7, SecuritySecured},
		{"WPA2-Enterprise", true, 6, SecuritySecured},
		{"WPA3-SAE", true, 9, SecuritySecured},
		{"OWE", true, 10, SecurityOpen},
		{"security off whatever the algorithm", false, 7, SecurityOpen},
	} {
		n, err := parseAttributes(attributes("Home", c.enabled, c.auth))
		if err != nil || n.SSID != "Home" || n.Security != c.want {
			t.Errorf("%s: %+v %v, want %q", c.name, n, err, c.want)
		}
	}
	if _, err := parseAttributes(make([]byte, attributesSize-1)); err == nil {
		t.Error("short attributes must be refused")
	}
	long := attributes("x", true, 7)
	binary.LittleEndian.PutUint32(long[ssidOffset:], 33)
	if _, err := parseAttributes(long); err == nil {
		t.Error("an SSID length past 32 must be refused")
	}
}

// Reading this machine's network never fails without Wi-Fi, and a network
// it is on always comes with its security. Read only.
func TestCurrentReads(t *testing.T) {
	n, err := current()
	if err != nil {
		// A WLAN service that refuses (a locked-down machine) says so; the
		// service then trusts nothing.
		t.Skipf("the WLAN service refused: %v", err)
	}
	if n.SSID == "" {
		if n.Security != SecurityUnknown {
			t.Fatalf("no network, but a security: %+v", n)
		}
		return
	}
	if len(n.SSID) > 4+64 || (n.Security != SecurityOpen && n.Security != SecuritySecured) {
		t.Fatalf("connected, but %d bytes of name and security %q", len(n.SSID), n.Security)
	}
}

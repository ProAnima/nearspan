// Package wifi names the Wi-Fi network the computer is on, for the trusted
// networks (service/trusted.go). Windows asks the WLAN service, Linux
// NetworkManager; elsewhere the platform reports the network itself
// (Android: the app, which needs the location permission for it).
package wifi

import (
	"encoding/hex"
	"strings"
	"unicode"
	"unicode/utf8"

	"github.com/ProAnima/nearspan/core/configgen"
)

// Security says how the device joined the network: only a network with a
// password (WPA2, WPA3, enterprise) can be trusted. Anyone can open a
// network named "Home" next to a café; nobody can give it the password of
// the real one.
type Security string

const (
	// SecurityUnknown: the platform could not say (old Android).
	SecurityUnknown Security = ""
	// SecurityOpen: no password, WEP, or OWE (encrypted, but anyone joins).
	SecurityOpen Security = "open"
	// SecuritySecured: WPA, WPA2, WPA3, personal or enterprise.
	SecuritySecured Security = "secured"
)

// ParseSecurity reads a platform's report; anything unknown is Unknown.
func ParseSecurity(s string) Security {
	switch Security(s) {
	case SecurityOpen, SecuritySecured:
		return Security(s)
	}
	return SecurityUnknown
}

// Network is the Wi-Fi network the device is on: SSID "" for none.
type Network struct {
	SSID     string
	Security Security
}

// ForPlatform is the reader of the platform, or nil where the core is told.
func ForPlatform(p configgen.Platform) func() (Network, error) {
	if !configgen.IsDesktop(p) {
		return nil
	}
	return current
}

// hexPrefix marks an SSID that is not text (SSIDFromBytes).
const hexPrefix = "hex:"

// SSIDFromBytes is the name the core keeps for an SSID as the radio sends
// it: the text when it is UTF-8 without control characters, otherwise
// "hex:" and its bytes, so a network with a name in another encoding can
// still be told apart and trusted.
func SSIDFromBytes(b []byte) string {
	if len(b) == 0 || len(b) > 32 {
		return ""
	}
	if utf8.Valid(b) && !strings.ContainsFunc(string(b), unicode.IsControl) {
		s := string(b)
		if !strings.HasPrefix(s, hexPrefix) {
			return s
		}
	}
	return hexPrefix + hex.EncodeToString(b)
}

// SSIDFromHex is SSIDFromBytes for the hex digits Android gives for a name
// that is not UTF-8; "" when they are not hex.
func SSIDFromHex(digits string) string {
	b, err := hex.DecodeString(strings.TrimPrefix(strings.ToLower(digits), "0x"))
	if err != nil {
		return ""
	}
	return SSIDFromBytes(b)
}

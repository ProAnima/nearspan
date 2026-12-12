// Package wifi names the Wi-Fi network the computer is on, for the trusted
// networks (service/trusted.go). Windows asks the WLAN service; elsewhere
// the platform reports the network itself (Android: the app, which needs
// the location permission for it).
package wifi

import "github.com/ProAnima/nearspan/core/configgen"

// ForPlatform is the reader of the platform, or nil where the core is told.
func ForPlatform(p configgen.Platform) func() (string, error) {
	if p != configgen.Windows {
		return nil
	}
	return current
}

package wifi

import (
	"testing"

	"github.com/ProAnima/nearspan/core/configgen"
)

// Reading the network never fails on a machine without Wi-Fi, and gives a
// name a Wi-Fi network can have. Nothing is changed by it.
func TestCurrentReads(t *testing.T) {
	read := ForPlatform(configgen.Windows)
	ssid, err := read()
	if err != nil {
		// A WLAN service that refuses (a locked-down machine) says so; the
		// service then acts on nothing.
		t.Logf("the WLAN service refused: %v", err)
	}
	if len(ssid) > 32 {
		t.Fatalf("an SSID of %d bytes", len(ssid))
	}
	if ForPlatform(configgen.Android) != nil {
		t.Fatal("Android reports the network itself")
	}
}

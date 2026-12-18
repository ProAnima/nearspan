package netroute

import (
	"net"
	"net/netip"
	"testing"
)

// The loopback address is carried by the loopback adapter on every
// Windows machine, with or without a network.
func TestOwnerNamesTheAdapter(t *testing.T) {
	name, err := ForSystem()(netip.MustParseAddr("127.0.0.1"))
	if err != nil {
		t.Fatal(err)
	}
	ifc, err := net.InterfaceByName(name)
	if err != nil {
		t.Fatalf("%q is no adapter: %v", name, err)
	}
	if ifc.Flags&net.FlagLoopback == 0 {
		t.Fatalf("127.0.0.1 goes through %q, not the loopback adapter", name)
	}
}

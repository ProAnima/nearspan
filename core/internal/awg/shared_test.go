package awg_test

import (
	"testing"
	"time"
)

// Two sing-box instances of this process with the same route: the VPN's and
// the private network's on Windows and Linux. The server has one session for
// a key, the one of the last handshake. With a tunnel each they took it from
// one another: a request through the first was answered with the keys of the
// second, and the checks of the route failed about every third minute.
func TestTwoEnginesDoNotTakeTheSessionFromEachOther(t *testing.T) {
	server, client := newKeys(t), newKeys(t)
	port := startServer(t, server, client)
	vpn, stopVPN := startEngine(t, client, server, port, "1234567")
	reach := func(proxy, who string) {
		t.Helper()
		// Shorter than the handshake a tunnel makes 15 s after an answer
		// that did not come, which would hide the lost one.
		if body, err := get(proxy, 4*time.Second); err != nil || body != "hello through amneziawg" {
			t.Fatalf("%s: %q %v", who, body, err)
		}
	}
	reach(vpn, "the VPN alone")
	mesh, stopMesh := startEngine(t, client, server, port, "1234567")
	reach(mesh, "the private network after its start")
	for range 3 {
		reach(vpn, "the VPN next to the private network")
		reach(mesh, "the private network next to the VPN")
	}

	// The engine that opened the tunnel stops: the other one carries it on.
	stopVPN()
	reach(mesh, "the private network after the VPN stopped")
	again, _ := startEngine(t, client, server, port, "1234567")
	reach(again, "the VPN started again")
	stopMesh()
	reach(again, "the VPN after the private network stopped")
}

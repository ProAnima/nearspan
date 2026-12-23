package awg_test

import (
	"bytes"
	"runtime/pprof"
	"strings"
	"testing"
	"time"
)

// devices counts the AmneziaWG devices with a peer in this process, the
// test's own server among them.
func devices() int {
	var b bytes.Buffer
	_ = pprof.Lookup("goroutine").WriteTo(&b, 2)
	return strings.Count(b.String(), "device.(*Peer).RoutineSequentialSender(")
}

// A sing-box that stops takes its tunnel down. sing-box closes only what a
// component adds to its scope at Start: without that every reconnection of
// the VPN left a device behind, and a tunnel that is shared would stay with
// an engine that is gone.
func TestStoppedEngineLeavesNoTunnel(t *testing.T) {
	server, client := newKeys(t), newKeys(t)
	port := startServer(t, server, client)
	for range 3 {
		proxy, stop := startEngine(t, client, server, port, "1234567")
		if _, err := get(proxy, 8*time.Second); err != nil {
			t.Fatal(err)
		}
		stop()
		// The server drops a handshake that comes within 20 ms of the last
		// one, and the next try is 5 s later.
		time.Sleep(50 * time.Millisecond)
	}
	// The one that stays is the server. It was not counted before the engines
	// started: its device comes up in the background, so a busy computer
	// counted none and took it for a tunnel later.
	const own = 1
	deadline := time.Now().Add(5 * time.Second)
	for devices() != own {
		if time.Now().After(deadline) {
			t.Fatalf("%d tunnels are left of engines that stopped", devices()-own)
		}
		time.Sleep(20 * time.Millisecond)
	}
}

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
	before := devices()
	for range 3 {
		proxy, stop := startEngine(t, client, server, port, "1234567")
		if _, err := get(proxy, 8*time.Second); err != nil {
			t.Fatal(err)
		}
		stop()
	}
	deadline := time.Now().Add(5 * time.Second)
	for devices() > before {
		if time.Now().After(deadline) {
			t.Fatalf("%d tunnels are left of engines that stopped", devices()-before)
		}
		time.Sleep(20 * time.Millisecond)
	}
}

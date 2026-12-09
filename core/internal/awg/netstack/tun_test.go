package netstack

import (
	"context"
	"net/netip"
	"testing"
	"time"
)

// Closing the device while the stack is handing it a packet (a connection
// still sending, nobody reading any more) must not crash: a send on a
// closed channel brings down the whole core, VPN and all.
func TestCloseWhilePacketsAreQueued(t *testing.T) {
	for range 20 {
		dev, tnet, err := CreateNetTUN([]netip.Addr{netip.MustParseAddr("10.66.0.2")}, nil, 1280)
		if err != nil {
			t.Fatal(err)
		}
		ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
		for range 4 {
			// Each dial sends a SYN that nobody reads from the device.
			go func() { _, _ = tnet.DialContextTCPAddrPort(ctx, netip.MustParseAddrPort("10.66.0.1:80")) }()
		}
		time.Sleep(50 * time.Millisecond)
		if err := dev.Close(); err != nil {
			t.Fatal(err)
		}
		if err := dev.Close(); err != nil {
			t.Fatal("a second close is harmless:", err)
		}
		buf := [][]byte{make([]byte, 1500)}
		if _, err := dev.Read(buf, []int{0}, 0); err == nil {
			t.Fatal("a closed device reads nothing")
		}
		time.Sleep(20 * time.Millisecond)
		cancel()
	}
}

// A UDP socket opened with no address at all (sing-box's ListenPacket for
// UDP routed through the tunnel) gets a protocol from its destination's
// family: gVisor panics on protocol number 0, and that took the whole
// core down on the first UDP packet through an AmneziaWG route.
func TestListenUDPWithoutAnAddress(t *testing.T) {
	dev, tnet, err := CreateNetTUN([]netip.Addr{netip.MustParseAddr("10.66.0.2"), netip.MustParseAddr("fd00::2")}, nil, 1280)
	if err != nil {
		t.Fatal(err)
	}
	defer dev.Close()
	for _, dst := range []netip.Addr{{}, netip.MustParseAddr("1.1.1.1"), netip.MustParseAddr("2606:4700::1111")} {
		c, err := tnet.ListenUDPFor(dst)
		if err != nil {
			t.Fatalf("%v: %v", dst, err)
		}
		c.Close()
	}
	c, err := tnet.ListenUDPAddrPort(netip.AddrPort{})
	if err != nil {
		t.Fatal(err)
	}
	c.Close()
}

package awg_test

import (
	"net"
	"net/netip"
	"sync"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/internal/awg"
)

// between passes packets between a tunnel and its server, and tells how many
// addresses the tunnel has sent from.
type between struct {
	port uint16
	// deaf stops passing anything on, for good.
	deaf func()
	mu   sync.Mutex
	from []netip.AddrPort
}

func (b *between) addresses() int {
	b.mu.Lock()
	defer b.mu.Unlock()
	return len(b.from)
}

func startBetween(t *testing.T, server uint16) *between {
	t.Helper()
	front, err := net.ListenUDP("udp4", &net.UDPAddr{IP: net.IPv4(127, 0, 0, 1)})
	if err != nil {
		t.Fatal(err)
	}
	back, err := net.DialUDP("udp4", nil, &net.UDPAddr{IP: net.IPv4(127, 0, 0, 1), Port: int(server)})
	if err != nil {
		t.Fatal(err)
	}
	deaf := func() { _ = front.Close(); _ = back.Close() }
	t.Cleanup(deaf)
	b := &between{port: front.LocalAddr().(*net.UDPAddr).AddrPort().Port(), deaf: deaf}
	go func() {
		buf := make([]byte, 65535)
		for {
			n, from, err := front.ReadFromUDPAddrPort(buf)
			if err != nil {
				return
			}
			b.mu.Lock()
			if len(b.from) == 0 || b.from[len(b.from)-1] != from {
				b.from = append(b.from, from)
			}
			b.mu.Unlock()
			_, _ = back.Write(buf[:n])
		}
	}()
	go func() {
		buf := make([]byte, 65535)
		for {
			n, err := back.Read(buf)
			if err != nil {
				return
			}
			b.mu.Lock()
			to := b.from[len(b.from)-1]
			b.mu.Unlock()
			_, _ = front.WriteToUDPAddrPort(buf[:n], to)
		}
	}()
	return b
}

// The server sends to the address of the last packet it had. After a change
// of network the tunnel tells it the new one by itself: a download that only
// waits for the server would stand still until the next keepalive.
func TestServerHearsTheNewAddressAfterAChangeOfNetwork(t *testing.T) {
	server, client := newKeys(t), newKeys(t)
	way := startBetween(t, startServer(t, server, client))
	vpn := startBox(t, client, server, way.port, "1234567", "")
	vpn.reach(t, "before the change")
	known := way.addresses()
	vpn.networkChanged()
	deadline := time.Now().Add(3 * time.Second)
	for way.addresses() == known {
		if time.Now().After(deadline) {
			t.Fatal("the server was not told the tunnel's new address")
		}
		time.Sleep(10 * time.Millisecond)
	}
}

// The server is found at another address (tunnel.seek, tunnel.follow), where
// it knows nothing of the old session: the tunnel works there at once.
func TestTunnelWorksAtTheServersNewAddress(t *testing.T) {
	server, client := newKeys(t), newKeys(t)
	old, now := startBetween(t, startServer(t, server, client)), startBetween(t, startServer(t, server, client))
	vpn := startBox(t, client, server, old.port, "1234567", "")
	vpn.reach(t, "at the first address")
	old.deaf()
	if _, err := get(vpn.proxy, time.Second); err == nil {
		t.Fatal("nothing passes at the first address any more")
	}
	o, _ := vpn.Outbound().Outbound("awg")
	o.(*awg.Outbound).Reach(netip.AddrPortFrom(netip.MustParseAddr("127.0.0.1"), now.port))
	// Shorter than the 5 s and 15 s a device waits before it asks again.
	if body, err := get(vpn.proxy, 3*time.Second); err != nil || body != "hello through amneziawg" {
		t.Fatalf("at the new address: %q %v", body, err)
	}
}

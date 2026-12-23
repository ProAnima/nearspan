package awg_test

import (
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/internal/awg"
)

func (s singBox) reach(t *testing.T, when string) {
	t.Helper()
	if body, err := get(s.proxy, 8*time.Second); err != nil || body != "hello through amneziawg" {
		t.Fatalf("%s: %q %v", when, body, err)
	}
}

// sing-box closes every socket and then says that the network changed. The
// rebind that follows met a closed socket, took that for a failure and left
// the tunnel without any: after a wake or a change of network the route
// failed every check until the change after that.
func TestTunnelOutlivesChangesOfNetwork(t *testing.T) {
	server, client := newKeys(t), newKeys(t)
	port := startServer(t, server, client)
	vpn := startBox(t, client, server, port, "1234567", "")
	vpn.reach(t, "before any change")
	for _, when := range []string{"after one change", "after two", "after three"} {
		vpn.networkChanged()
		vpn.reach(t, when)
	}
	// A wake: sleep, resume and the network's return come close together.
	for range 3 {
		vpn.networkChanged()
	}
	vpn.reach(t, "after a wake")
}

// The VPN and the private network each announce a change to the tunnel they
// share, in any order, and each closes only the sockets it opened itself.
func TestSharedTunnelOutlivesChangesOfNetwork(t *testing.T) {
	server, client := newKeys(t), newKeys(t)
	port := startServer(t, server, client)
	vpn := startBox(t, client, server, port, "1234567", "")
	vpn.reach(t, "the VPN alone")
	mesh := startBox(t, client, server, port, "1234567", "")
	mesh.reach(t, "the private network after its start")
	for _, order := range [][]singBox{{vpn, mesh}, {mesh, vpn}, {vpn}, {mesh}} {
		for _, s := range order {
			s.networkChanged()
		}
		vpn.reach(t, "the VPN after a change")
		mesh.reach(t, "the private network after a change")
	}
	go vpn.networkChanged()
	mesh.networkChanged()
	vpn.reach(t, "the VPN after both at once")
	mesh.reach(t, "the private network after both at once")
}

// The tunnel's socket is opened by a sing-box that binds to the physical
// network, when there is one (tunnel.pick): the outbound has to know.
func TestOutboundKnowsWhetherItsSocketsAreBound(t *testing.T) {
	server, client := newKeys(t), newKeys(t)
	port := startServer(t, server, client)
	for route, want := range map[string]bool{"": false, `, "auto_detect_interface": true`: true} {
		s := startBox(t, client, server, port, "1234567", route)
		o, _ := s.Outbound().Outbound("awg")
		if got := o.(*awg.Outbound).Bound(); got != want {
			t.Fatalf("route %q: bound = %v", route, got)
		}
		s.stop()
	}
}

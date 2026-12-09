package engine

import (
	"context"
	cryptotls "crypto/tls"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"sync"
	"testing"
	"time"

	M "github.com/sagernet/sing/common/metadata"
	"github.com/sagernet/tailscale/derp/derphttp"
	"github.com/sagernet/tailscale/derp/derpserver"
	"github.com/sagernet/tailscale/net/netmon"
	"github.com/sagernet/tailscale/tailcfg"
	"github.com/sagernet/tailscale/types/key"
	"github.com/sagernet/tailscale/util/eventbus"
)

// routeDialer stands for the private network's own dialer (its detour,
// mesh-path): whatever address it is asked for, the connection comes out at
// the relay, as it does through a VPN route. It remembers what it was asked.
type routeDialer struct {
	relay string
	delay time.Duration

	mu    sync.Mutex
	asked []string
}

func (d *routeDialer) DialContext(ctx context.Context, _ string, destination M.Socksaddr) (net.Conn, error) {
	d.mu.Lock()
	d.asked = append(d.asked, destination.String())
	d.mu.Unlock()
	select {
	case <-time.After(d.delay):
	case <-ctx.Done():
		return nil, ctx.Err()
	}
	var dialer net.Dialer
	return dialer.DialContext(ctx, "tcp", d.relay)
}

func (d *routeDialer) ListenPacket(context.Context, M.Socksaddr) (net.PacketConn, error) {
	return nil, os.ErrInvalid
}

func (d *routeDialer) dials() []string {
	d.mu.Lock()
	defer d.mu.Unlock()
	return append([]string{}, d.asked...)
}

// Two devices that cannot connect directly talk through the private
// network's relay (DERP). Its address in the DERP map here answers nobody,
// like the real one where a provider blocks it: the connection must be made
// by the private network's dialer, not from a socket of the client's own.
// Without that every device showed as online and none could reach another.
func TestTheRelayIsReachedThroughThePrivateNetworksDialer(t *testing.T) {
	relayKey := key.NewNode()
	relay := derpserver.New(relayKey, t.Logf)
	defer relay.Close()
	srv := httptest.NewUnstartedServer(derpserver.Handler(relay))
	// DERP is an HTTP/1.1 upgrade.
	srv.Config.TLSNextProto = map[string]func(*http.Server, *cryptotls.Conn, http.Handler){}
	srv.StartTLS()
	defer srv.Close()

	const blocked = "203.0.113.9" // TEST-NET-3
	region := &tailcfg.DERPRegion{
		RegionID:   901,
		RegionCode: "pa",
		Nodes: []*tailcfg.DERPNode{{
			Name: "901a", RegionID: 901, HostName: "relay.test",
			IPv4: blocked, IPv6: "none", DERPPort: 443, InsecureForTests: true,
		}},
	}

	for name, delay := range map[string]time.Duration{
		"at once": 0,
		// A route's own handshake comes first: upstream gave a node 1.5 s.
		"through a slow route": 2500 * time.Millisecond,
	} {
		t.Run(name, func(t *testing.T) {
			route := &routeDialer{relay: srv.Listener.Addr().String(), delay: delay}
			bus := eventbus.New()
			defer bus.Close()
			mon, err := netmon.New(bus, t.Logf, route)
			if err != nil {
				t.Fatal(err)
			}
			defer mon.Close()

			client := derphttp.NewRegionClient(key.NewNode(), t.Logf, mon, func() *tailcfg.DERPRegion { return region })
			defer client.Close()
			ctx, cancel := context.WithTimeout(context.Background(), 9*time.Second)
			defer cancel()
			if err := client.Connect(ctx); err != nil {
				t.Fatalf("the relay was not reached (asked the dialer for %v): %v", route.dials(), err)
			}
			if client.ServerPublicKey() != relayKey.Public() {
				t.Fatal("connected to something that is not the relay")
			}
			if got := route.dials(); len(got) != 1 || got[0] != blocked+":443" {
				t.Fatalf("the private network's dialer must be asked for the relay once, got %v", got)
			}
		})
	}
}

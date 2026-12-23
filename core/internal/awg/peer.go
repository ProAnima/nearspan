package awg

import (
	"context"
	"encoding/base64"
	"errors"
	"fmt"
	"net/netip"
	"slices"
	"strconv"
	"strings"
	"time"

	"github.com/amnezia-vpn/amneziawg-go/device"
	"github.com/sagernet/sing-box/adapter"
	M "github.com/sagernet/sing/common/metadata"
)

// lookup is the server's address, or all of them when it is given by name.
func (t *tunnel) lookup(ctx context.Context, host *Outbound) ([]netip.AddrPort, error) {
	port := t.options.ServerPort
	if addr := M.ParseAddr(t.options.Server); addr.IsValid() {
		return []netip.AddrPort{netip.AddrPortFrom(addr, port)}, nil
	}
	if host.dnsRouter == nil {
		return nil, errors.New("amneziawg: no DNS to resolve " + t.options.Server)
	}
	addrs, err := host.dnsRouter.Lookup(ctx, t.options.Server, adapter.DNSQueryOptions{})
	if err != nil || len(addrs) == 0 {
		return nil, fmt.Errorf("amneziawg: resolve %s: %v", t.options.Server, err)
	}
	peers := make([]netip.AddrPort, len(addrs))
	for i, a := range addrs {
		peers[i] = netip.AddrPortFrom(a, port)
	}
	return peers, nil
}

// watch notices a server that no longer answers. A tunnel used to look its
// server's name up when its engine started, so turning the VPN off and on
// found a server that had moved. A shared one runs on through that, for weeks
// on a computer whose private network is always on.
type watch struct {
	// next is when the last handshake is looked at again, by the first
	// connection after it; busy: that is under way.
	next time.Time
	busy bool
	// asked is since when the tunnel has been in use without a handshake;
	// zero while the server answers.
	asked time.Time
}

const (
	// watchEvery spaces the looks at the last handshake.
	watchEvery = 30 * time.Second
	// answersWithin is how long a tunnel in use may be without a handshake
	// before its server counts as gone. A device asks for one every 5 s.
	answersWithin = 30 * time.Second
)

// look has the tunnel's last handshake looked at in the background, if it is
// time. Every connection through the tunnel comes by here, and so do the
// checks of a route, in use or not. Caller holds mu, and the tunnel runs.
func (t *tunnel) look() {
	now := t.now()
	if t.watch.busy || now.Before(t.watch.next) {
		return
	}
	t.watch.busy, t.watch.next = true, now.Add(watchEvery)
	dev, b := t.dev, t.bind
	go func() {
		if t.silent(now, lastHandshake(dev)) {
			t.seek(dev, b)
		}
		t.mu.Lock()
		t.watch.busy = false
		t.mu.Unlock()
	}()
}

// silent: the tunnel has been in use for a while, and its server has not
// answered. An old handshake alone says nothing: a tunnel that nobody used
// has one too, and the connection that is being made now renews it.
func (t *tunnel) silent(now, last time.Time) bool {
	t.mu.Lock()
	defer t.mu.Unlock()
	asked := t.watch.asked
	switch {
	case now.Sub(last) < device.RejectAfterTime, !asked.IsZero() && last.After(asked):
		t.watch.asked = time.Time{}
		return false
	case asked.IsZero():
		t.watch.asked = now
		return false
	case now.Sub(asked) < answersWithin:
		return false
	}
	t.watch.asked = now
	return true
}

// seek looks for a server that does not answer: at the next address of its
// name, or the same one, and from a new socket. Something between the two
// may have stopped passing the packets of the old one.
func (t *tunnel) seek(dev *device.Device, b *bind) {
	t.search.Lock()
	defer t.search.Unlock()
	host := t.host.Load()
	peers, err := t.lookup(host.ctx, host)
	if err != nil {
		peers = []netip.AddrPort{b.server()} // the new socket may be enough
	}
	// -1 for an address that the name has no more: then the first.
	next := peers[(slices.Index(peers, b.server())+1)%len(peers)]
	host.logger.Debug("amneziawg: the server does not answer, trying ", next)
	t.reach(dev, b, next)
}

// follow looks the server's name up again, and goes where it leads now
// unless the present address is still among its answers.
func (t *tunnel) follow(dev *device.Device, b *bind) {
	if M.ParseAddr(t.options.Server).IsValid() {
		return
	}
	t.search.Lock()
	defer t.search.Unlock()
	host := t.host.Load()
	peers, err := t.lookup(host.ctx, host)
	if err != nil || slices.Contains(peers, b.server()) {
		return
	}
	host.logger.Debug("amneziawg: the server moved to ", peers[0])
	t.reach(dev, b, peers[0])
}

// reach takes the running tunnel to the server at addr, with a new socket
// and a handshake at once.
func (t *tunnel) reach(dev *device.Device, b *bind, addr netip.AddrPort) {
	b.toward(addr)
	b.move()
	var key device.NoisePublicKey
	raw, _ := base64.StdEncoding.DecodeString(t.options.PeerPublicKey) // checked in New
	copy(key[:], raw)
	peer := dev.LookupPeer(key)
	if peer == nil {
		return // closed meanwhile
	}
	peer.SetEndpointFromPacket(endpoint(addr))
	peer.ExpireCurrentKeypairs()
	_ = peer.SendHandshakeInitiation(false)
}

// lastHandshake is when the device's last handshake ended, zero for never.
func lastHandshake(dev *device.Device) time.Time {
	state, err := dev.IpcGet()
	if err != nil {
		return time.Time{}
	}
	for line := range strings.Lines(state) {
		if v, ok := strings.CutPrefix(line, "last_handshake_time_sec="); ok {
			if sec, _ := strconv.ParseInt(strings.TrimSpace(v), 10, 64); sec > 0 {
				return time.Unix(sec, 0)
			}
		}
	}
	return time.Time{}
}

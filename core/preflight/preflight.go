// Package preflight looks at a server before it joins the private network
// for what would get in the network's way there (docs/server.md): another
// network of the same kind, addresses of the same range next to the
// machine, a way out with packets too small. It only reads what the system
// says of its network adapters and sends nothing.
package preflight

import (
	"fmt"
	"net"
	"net/netip"
	"strings"
)

// Problem is one thing found.
type Problem struct {
	Code string `json:"code"`
	Text string `json:"text"`
	// Blocks: the network would come up and not work, so joining waits for
	// the administrator's word.
	Blocks bool `json:"blocks"`
}

// The codes of a Problem.
const (
	Tailscale    = "tailscale"
	AddressRange = "address_range"
	SmallMTU     = "small_mtu"
)

// The private network's ranges (configgen.MeshPrefixes): the first is the
// one providers use behind their own NAT, the second is Tailscale's alone.
var (
	range4 = netip.MustParsePrefix("100.64.0.0/10")
	range6 = netip.MustParsePrefix("fd7a:115c:a1e0::/48")
)

// needMTU carries the private network's packets whole: 1280 bytes of theirs
// and the 60 of WireGuard over IPv4.
const needMTU = 1280 + 60

// adapter is a network adapter of the machine.
type adapter struct {
	name      string
	mtu       int
	addresses []netip.Prefix
	// wayOut: the machine's traffic to the internet leaves through it.
	wayOut bool
}

// Check looks at this machine. own is the private network's own adapter.
func Check(own string) []Problem {
	list, err := net.Interfaces()
	if err != nil {
		return nil
	}
	out := wayOut()
	var adapters []adapter
	for _, i := range list {
		if i.Flags&net.FlagUp == 0 || i.Flags&net.FlagLoopback != 0 {
			continue
		}
		a := adapter{name: i.Name, mtu: i.MTU}
		addrs, _ := i.Addrs()
		for _, addr := range addrs {
			p, err := netip.ParsePrefix(addr.String())
			if err != nil {
				continue
			}
			p = netip.PrefixFrom(p.Addr().Unmap(), p.Bits())
			a.addresses = append(a.addresses, p)
			a.wayOut = a.wayOut || p.Addr() == out
		}
		adapters = append(adapters, a)
	}
	return find(adapters, own)
}

// wayOut is this machine's address towards the internet. Connecting a UDP
// socket makes the system choose it; no packet leaves.
func wayOut() netip.Addr {
	conn, err := net.Dial("udp4", "1.1.1.1:53")
	if err != nil {
		return netip.Addr{}
	}
	defer conn.Close()
	if a, ok := conn.LocalAddr().(*net.UDPAddr); ok {
		return a.AddrPort().Addr().Unmap()
	}
	return netip.Addr{}
}

func find(adapters []adapter, own string) []Problem {
	var found []Problem
	for _, a := range adapters {
		if a.name == own {
			continue
		}
		var in4, in6 string
		for _, p := range a.addresses {
			switch {
			case range4.Contains(p.Addr()):
				in4 = p.String()
			case range6.Contains(p.Addr()):
				in6 = p.String()
			}
		}
		switch {
		case in6 != "" || (in4 != "" && strings.HasPrefix(a.name, "tailscale")):
			found = append(found, Problem{Code: Tailscale, Blocks: true, Text: fmt.Sprintf(
				"Tailscale runs on this machine (%s, %s). Its firewall rules drop what comes from the addresses of "+
					"the private network through any other adapter, so nothing would reach this machine. Stop Tailscale first",
				a.name, first(in4, in6))})
		case in4 != "":
			found = append(found, Problem{Code: AddressRange, Text: fmt.Sprintf(
				"%s has the address %s, from the range the private network uses too (%s). Joining works; a machine next "+
					"to this one with the same address as a device of the private network cannot be reached while both are there",
				a.name, in4, range4)})
		}
		if a.wayOut && a.mtu > 0 && a.mtu < needMTU {
			found = append(found, Problem{Code: SmallMTU, Text: fmt.Sprintf(
				"%s, this machine's way out, carries packets of %d bytes, and the private network needs %d: its larger "+
					"packets are split, which is slower, or lost where the network drops parts", a.name, a.mtu, needMTU)})
		}
	}
	return found
}

func first(a, b string) string {
	if a != "" {
		return a
	}
	return b
}

// Package killswitch keeps traffic from leaving outside the VPN while the
// user wants the VPN on: during a failed start, a retry, a reconnect after a
// settings change, a network change. sing-box's strict_route only guards a
// running tunnel; once its adapter is gone, Windows routes everything
// straight to the internet again.
package killswitch

import (
	"net/netip"

	"github.com/ProAnima/nearspan/core/configgen"
)

// Func sets the blocker. on=false removes it. vpnInterfaces name the running
// VPN adapters, whose traffic stays allowed (none while the VPN is down; two
// while a restart hands over from one to the other).
type Func func(on bool, vpnInterfaces []string) error

// Permitted are the ranges that stay reachable while the blocker is on: the
// local network (printers, the router, LAN RDP) and the private network's
// addresses, so this PC stays reachable over RDP with the VPN down.
func Permitted() []netip.Prefix {
	ranges := []string{
		"10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "169.254.0.0/16",
		"224.0.0.0/4", "255.255.255.255/32",
		"fc00::/7", "fe80::/10", "ff00::/8",
	}
	ranges = append(ranges, configgen.MeshPrefixes...)
	out := make([]netip.Prefix, 0, len(ranges))
	for _, r := range ranges {
		out = append(out, netip.MustParsePrefix(r))
	}
	return out
}

// PermittedDNS are the only DNS servers (port 53) reachable outside the VPN
// adapter while the blocker is on: the private network's own resolver
// (MagicDNS), so device names keep working with the VPN down. Any other DNS,
// the router's included, would carry every name looked up to the ISP.
func PermittedDNS() []netip.Addr {
	return []netip.Addr{netip.MustParseAddr("100.100.100.100"), netip.MustParseAddr("fd7a:115c:a1e0::53")}
}

// ForPlatform returns the platform's blocker, or nil where there is none
// (Android: the system's "Block connections without VPN" does this).
// Windows filters with WFP, Linux with nftables.
func ForPlatform(p configgen.Platform) Func {
	if !configgen.IsDesktop(p) {
		return nil
	}
	return platformFunc()
}

// HeldFor returns how to tell that the blocker is still in place, where
// other programs can remove it (Linux: anyone with root can flush the
// ruleset); nil where they cannot.
func HeldFor(p configgen.Platform) func() bool {
	if !configgen.IsDesktop(p) {
		return nil
	}
	return platformHeld()
}

// Package netroute asks the system which network adapter carries traffic
// to an address. The service uses it to notice another VPN that took the
// device's route from Nearspan's adapter: the tunnel and its probes still
// work then, but the device's own traffic never reaches it.
package netroute

import "net/netip"

// Owner names the adapter the system sends traffic for dst through.
type Owner func(dst netip.Addr) (string, error)

// ForSystem is the check of this system, or nil where it says nothing
// useful. Windows only: there the VPN adapter takes the route by its
// metric, and another VPN with routes as good can take it back. Linux
// routes the VPN through rules of its own table, which the main table
// does not show; the phones and the Mac hand the route to the system.
func ForSystem() Owner { return systemOwner() }

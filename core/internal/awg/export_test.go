package awg

import "net/netip"

// Bound tells the tests of package awg_test whether the outbound's sing-box
// binds its sockets to the physical network.
func (o *Outbound) Bound() bool { return o.bound }

// Reach takes the outbound's running tunnel to its server at addr.
func (o *Outbound) Reach(addr netip.AddrPort) {
	o.mu.Lock()
	t := o.tunnel
	o.mu.Unlock()
	t.mu.Lock()
	dev, b := t.dev, t.bind
	t.mu.Unlock()
	t.reach(dev, b, addr)
}

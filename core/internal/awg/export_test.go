package awg

// Bound tells the tests of package awg_test whether the outbound's sing-box
// binds its sockets to the physical network.
func (o *Outbound) Bound() bool { return o.bound }

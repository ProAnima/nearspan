//go:build linux && !android

package killswitch

import (
	"errors"
	"fmt"
	"log"
	"net/netip"
	"os"
	"path/filepath"
	"strings"
	"sync/atomic"

	"github.com/google/nftables"
	"github.com/google/nftables/binaryutil"
	"github.com/google/nftables/expr"
	"golang.org/x/sys/unix"
)

// On Linux the blocker is an nftables table of its own, inet "nearspan",
// with one chain on the output hook whose policy is drop. It lets through
// what the Windows blocker lets through (internal/wfp): loopback, the VPN
// interfaces, the core's own process (by its cgroup: the service's
// nearspan.service; by its user, root, where the kernel cannot match a
// cgroup), DNS only to PermittedDNS, and the Permitted ranges (the local
// network, DHCP, neighbour discovery, the private network).
//
// Unlike Windows' filters the table does not go with the process by
// itself: the core removes it when it stops, and the unit's ExecStopPost
// (`nearspan-core service release`) removes it after a crash too, so a
// crash never leaves the computer without internet. The package's prerm
// removes it as well.
const tableName = "nearspan"

// byUser is set once the core's cgroup proved unusable: a kernel without
// nft_socket (WSL2's, some custom ones), cgroup v1, or a core in the root
// cgroup. The core's own traffic is then matched by its user, root: wider
// (every process of root gets out), but root can drop any firewall anyway.
var byUser atomic.Bool

func platformFunc() Func {
	return func(on bool, vpnInterfaces []string) error {
		if !on {
			return Release()
		}
		var cgErr error
		if !byUser.Load() {
			cg, err := ownCgroup("/proc/self/cgroup", "/sys/fs/cgroup")
			if err == nil {
				err = apply(vpnInterfaces, cgroupMatch(cg))
			}
			if err == nil {
				return nil
			}
			cgErr = err
		}
		if err := apply(vpnInterfaces, userMatch(uint32(os.Geteuid()))); err != nil {
			if cgErr != nil {
				return fmt.Errorf("kill switch: %w (by cgroup: %v)", err, cgErr)
			}
			return fmt.Errorf("kill switch: %w", err)
		}
		// Only now: nftables works, the cgroup was the problem.
		if cgErr != nil && !byUser.Swap(true) {
			log.Printf("kill switch: the core's cgroup cannot be matched (%v); its user is matched instead", cgErr)
		}
		return nil
	}
}

// Release removes the blocker; nothing happens when there is none.
func Release() error {
	c, err := nftables.New()
	if err != nil {
		return fmt.Errorf("kill switch: %w", err)
	}
	t := &nftables.Table{Family: nftables.TableFamilyINet, Name: tableName}
	// Added first so that the delete finds it: one batch, no error either way.
	c.AddTable(t)
	c.DelTable(t)
	if err := c.Flush(); err != nil {
		return fmt.Errorf("kill switch: remove the nftables table: %w", err)
	}
	return nil
}

// apply puts the table in place in one batch: the old one, if any, goes in
// the same step, so there is no moment without rules.
func apply(vpnInterfaces []string, self []expr.Any) error {
	c, err := nftables.New()
	if err != nil {
		return err
	}
	t := &nftables.Table{Family: nftables.TableFamilyINet, Name: tableName}
	c.AddTable(t)
	c.DelTable(t)
	c.AddTable(t)
	drop := nftables.ChainPolicyDrop
	ch := c.AddChain(&nftables.Chain{
		Name:     "output",
		Table:    t,
		Type:     nftables.ChainTypeFilter,
		Hooknum:  nftables.ChainHookOutput,
		Priority: nftables.ChainPriorityFilter,
		Policy:   &drop,
	})
	for _, r := range rules(vpnInterfaces, self) {
		c.AddRule(&nftables.Rule{Table: t, Chain: ch, Exprs: r})
	}
	return c.Flush()
}

// cgroupMatch matches the sockets of the core's own cgroup (nft_socket).
func cgroupMatch(cg cgroup) []expr.Any {
	return []expr.Any{
		&expr.Socket{Key: expr.SocketKeyCgroupv2, Level: cg.level, Register: 1},
		&expr.Cmp{Op: expr.CmpOpEq, Register: 1, Data: binaryutil.NativeEndian.PutUint64(cg.id)},
	}
}

// userMatch matches the packets of the processes of user uid.
func userMatch(uid uint32) []expr.Any {
	return []expr.Any{
		&expr.Meta{Key: expr.MetaKeySKUID, Register: 1},
		&expr.Cmp{Op: expr.CmpOpEq, Register: 1, Data: binaryutil.NativeEndian.PutUint32(uid)},
	}
}

// rules are the chain's rules in order; whatever none of them accepts is
// dropped by the chain's policy. self matches the core's own traffic.
func rules(vpnInterfaces []string, self []expr.Any) [][]expr.Any {
	accept := &expr.Verdict{Kind: expr.VerdictAccept}
	reject := &expr.Verdict{Kind: expr.VerdictDrop}
	var out [][]expr.Any
	add := func(e ...expr.Any) { out = append(out, e) }

	add(append(outInterface("lo"), accept)...)
	for _, name := range vpnInterfaces {
		add(append(outInterface(name), accept)...)
	}
	// The core itself: it must reach its relay, the hub and the routes
	// while the internet is held for everything else.
	add(append(append([]expr.Any{}, self...), accept)...)
	// DNS outside the VPN only to the private network's resolver; any other
	// server, the router's included, would see every name looked up.
	for _, proto := range []byte{unix.IPPROTO_UDP, unix.IPPROTO_TCP} {
		for _, a := range PermittedDNS() {
			e := append(l4Proto(proto), destPort(53)...)
			e = append(e, destPrefix(netip.PrefixFrom(a, a.BitLen()))...)
			add(append(e, accept)...)
		}
	}
	for _, proto := range []byte{unix.IPPROTO_UDP, unix.IPPROTO_TCP} {
		add(append(append(l4Proto(proto), destPort(53)...), reject)...)
	}
	for _, p := range Permitted() {
		add(append(destPrefix(p), accept)...)
	}
	return out
}

func outInterface(name string) []expr.Any {
	ifname := make([]byte, unix.IFNAMSIZ)
	copy(ifname, name)
	return []expr.Any{
		&expr.Meta{Key: expr.MetaKeyOIFNAME, Register: 1},
		&expr.Cmp{Op: expr.CmpOpEq, Register: 1, Data: ifname},
	}
}

func l4Proto(proto byte) []expr.Any {
	return []expr.Any{
		&expr.Meta{Key: expr.MetaKeyL4PROTO, Register: 1},
		&expr.Cmp{Op: expr.CmpOpEq, Register: 1, Data: []byte{proto}},
	}
}

func destPort(port uint16) []expr.Any {
	return []expr.Any{
		&expr.Payload{DestRegister: 1, Base: expr.PayloadBaseTransportHeader, Offset: 2, Len: 2},
		&expr.Cmp{Op: expr.CmpOpEq, Register: 1, Data: binaryutil.BigEndian.PutUint16(port)},
	}
}

// destPrefix matches the destination address against p, for the address
// family of p only.
func destPrefix(p netip.Prefix) []expr.Any {
	family, offset := byte(unix.NFPROTO_IPV4), uint32(16)
	if p.Addr().Is6() {
		family, offset = unix.NFPROTO_IPV6, 24
	}
	n := uint32(p.Addr().BitLen() / 8)
	mask := make([]byte, n)
	for i := 0; i < p.Bits(); i++ {
		mask[i/8] |= 0x80 >> (i % 8)
	}
	addr := p.Masked().Addr().AsSlice()
	return []expr.Any{
		&expr.Meta{Key: expr.MetaKeyNFPROTO, Register: 1},
		&expr.Cmp{Op: expr.CmpOpEq, Register: 1, Data: []byte{family}},
		&expr.Payload{DestRegister: 1, Base: expr.PayloadBaseNetworkHeader, Offset: offset, Len: n},
		&expr.Bitwise{SourceRegister: 1, DestRegister: 1, Len: n, Mask: mask, Xor: make([]byte, n)},
		&expr.Cmp{Op: expr.CmpOpEq, Register: 1, Data: addr},
	}
}

// cgroup is a cgroup v2 as nftables' socket expression knows it: the id
// (the inode of its folder) and its depth.
type cgroup struct {
	id    uint64
	level uint32
}

// ownCgroup finds the cgroup this process runs in (the service's own,
// system.slice/nearspan.service, under systemd). The root cgroup is
// refused: matching it would let every program through.
func ownCgroup(procFile, mount string) (cgroup, error) {
	data, err := os.ReadFile(procFile)
	if err != nil {
		return cgroup{}, err
	}
	path := ""
	for _, line := range strings.Split(string(data), "\n") {
		if p, ok := strings.CutPrefix(line, "0::"); ok {
			path = p
			break
		}
	}
	if path == "" {
		return cgroup{}, errors.New("this system has no unified cgroup hierarchy (cgroup v2), which the kill switch needs")
	}
	var level uint32
	for _, part := range strings.Split(path, "/") {
		if part != "" {
			level++
		}
	}
	if level == 0 {
		return cgroup{}, errors.New("the core runs in the root cgroup: it cannot be told apart from other programs")
	}
	var st unix.Stat_t
	if err := unix.Stat(filepath.Join(mount, path), &st); err != nil {
		return cgroup{}, err
	}
	return cgroup{id: st.Ino, level: level}, nil
}

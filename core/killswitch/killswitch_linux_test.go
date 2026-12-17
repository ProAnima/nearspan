//go:build linux && !android

package killswitch

import (
	"bytes"
	"errors"
	"fmt"
	"net/netip"
	"os"
	"path/filepath"
	"testing"

	"github.com/google/nftables/expr"
	"golang.org/x/sys/unix"
)

func TestOwnCgroupIsTheServicesOwn(t *testing.T) {
	dir := t.TempDir()
	mount := filepath.Join(dir, "cgroup")
	if err := os.MkdirAll(filepath.Join(mount, "system.slice", "nearspan.service"), 0o755); err != nil {
		t.Fatal(err)
	}
	proc := filepath.Join(dir, "cgroup.proc")
	if err := os.WriteFile(proc, []byte("0::/system.slice/nearspan.service\n"), 0o600); err != nil {
		t.Fatal(err)
	}
	cg, err := ownCgroup(proc, mount)
	if err != nil {
		t.Fatal(err)
	}
	var st unix.Stat_t
	if err := unix.Stat(filepath.Join(mount, "system.slice", "nearspan.service"), &st); err != nil {
		t.Fatal(err)
	}
	if cg.level != 2 || cg.id != st.Ino {
		t.Fatalf("got %+v, want level 2 and id %d", cg, st.Ino)
	}
}

func TestTheRootCgroupAndCgroupV1AreRefused(t *testing.T) {
	dir := t.TempDir()
	for name, body := range map[string]string{
		"root": "0::/\n",
		"v1":   "12:cpu,cpuacct:/system.slice/nearspan.service\n1:name=systemd:/system.slice/nearspan.service\n",
	} {
		proc := filepath.Join(dir, name)
		if err := os.WriteFile(proc, []byte(body), 0o600); err != nil {
			t.Fatal(err)
		}
		if _, err := ownCgroup(proc, dir); err == nil {
			t.Errorf("%s: want an error", name)
		}
	}
}

// accepts reports whether a rule ends in accept, drops whether in drop.
func verdict(r []expr.Any) expr.VerdictKind {
	v, ok := r[len(r)-1].(*expr.Verdict)
	if !ok {
		return -100
	}
	return v.Kind
}

func TestRulesLetThroughWhatWindowsLetsThrough(t *testing.T) {
	rs := rules([]string{"nearspan-tun"}, cgroupMatch(cgroup{id: 42, level: 2}))
	// Loopback, then the VPN interface, then the core.
	if verdict(rs[0]) != expr.VerdictAccept || !bytes.HasPrefix(rs[0][1].(*expr.Cmp).Data, []byte("lo\x00")) {
		t.Fatalf("rule 0: %+v", rs[0])
	}
	if !bytes.HasPrefix(rs[1][1].(*expr.Cmp).Data, []byte("nearspan-tun\x00")) || len(rs[1][1].(*expr.Cmp).Data) != unix.IFNAMSIZ {
		t.Fatalf("rule 1: %+v", rs[1])
	}
	sock, ok := rs[2][0].(*expr.Socket)
	if !ok || sock.Key != expr.SocketKeyCgroupv2 || sock.Level != 2 || verdict(rs[2]) != expr.VerdictAccept {
		t.Fatalf("rule 2: %+v", rs[2])
	}
	// DNS: the permitted resolvers (two, over UDP and TCP) are accepted
	// before any other port 53 is dropped, and that before the local
	// ranges, so the router's DNS stays closed.
	dnsAccept, dnsDrop, ranges := 0, 0, 0
	sawRange := false
	for _, r := range rs[3:] {
		isDNS := false
		for _, e := range r {
			if p, ok := e.(*expr.Payload); ok && p.Base == expr.PayloadBaseTransportHeader {
				isDNS = true
			}
		}
		switch {
		case isDNS && verdict(r) == expr.VerdictAccept:
			if sawRange || dnsDrop > 0 {
				t.Fatal("a permitted DNS rule comes too late")
			}
			dnsAccept++
		case isDNS && verdict(r) == expr.VerdictDrop:
			if sawRange {
				t.Fatal("the DNS drop comes after the local ranges")
			}
			dnsDrop++
		default:
			sawRange = true
			ranges++
		}
	}
	if dnsAccept != 2*len(PermittedDNS()) || dnsDrop != 2 || ranges != len(Permitted()) {
		t.Fatalf("dns accept %d, dns drop %d, ranges %d", dnsAccept, dnsDrop, ranges)
	}
}

func TestDestPrefixMasksTheAddress(t *testing.T) {
	e := destPrefix(netip.MustParsePrefix("172.16.0.0/12"))
	bw := e[3].(*expr.Bitwise)
	cmp := e[4].(*expr.Cmp)
	if !bytes.Equal(bw.Mask, []byte{255, 240, 0, 0}) || !bytes.Equal(cmp.Data, []byte{172, 16, 0, 0}) {
		t.Fatalf("mask %v data %v", bw.Mask, cmp.Data)
	}
	if fam := e[1].(*expr.Cmp).Data; !bytes.Equal(fam, []byte{unix.NFPROTO_IPV4}) {
		t.Fatalf("family %v", fam)
	}
	e6 := destPrefix(netip.MustParsePrefix("fe80::/10"))
	if p := e6[2].(*expr.Payload); p.Offset != 24 || p.Len != 16 {
		t.Fatalf("ipv6 payload %+v", p)
	}
	if m := e6[3].(*expr.Bitwise).Mask; m[0] != 255 || m[1] != 0xc0 || m[2] != 0 {
		t.Fatalf("ipv6 mask %v", m)
	}
}

// The forward chain (containers, virtual machines, a shared hotspot) lets
// through the same as the output chain but nothing by the core's match.
func TestForwardRulesHaveNoCoreRule(t *testing.T) {
	out := rules([]string{"nearspan-tun"}, userMatch(0))
	fwd := rules([]string{"nearspan-tun"}, nil)
	if len(fwd) != len(out)-1 {
		t.Fatalf("forward %d rules, output %d", len(fwd), len(out))
	}
	for _, r := range fwd {
		for _, e := range r {
			if m, ok := e.(*expr.Meta); ok && m.Key == expr.MetaKeySKUID {
				t.Fatal("the forward chain matches the core's user")
			}
			if _, ok := e.(*expr.Socket); ok {
				t.Fatal("the forward chain matches the core's cgroup")
			}
		}
	}
}

func TestOnlyAMissingFeatureLatchesTheUserMatch(t *testing.T) {
	for _, err := range []error{unix.ENOENT, unix.EOPNOTSUPP, fmt.Errorf("receive: %w", unix.EINVAL)} {
		if !unsupported(err) {
			t.Fatalf("%v: the kernel cannot match a cgroup", err)
		}
	}
	for _, err := range []error{unix.ENOBUFS, unix.EBUSY, errors.New("timeout")} {
		if unsupported(err) {
			t.Fatalf("%v is a passing failure", err)
		}
	}
}

func TestUserMatch(t *testing.T) {
	rs := rules([]string{"nearspan-tun"}, userMatch(0))
	meta, ok := rs[2][0].(*expr.Meta)
	if !ok || meta.Key != expr.MetaKeySKUID || verdict(rs[2]) != expr.VerdictAccept {
		t.Fatalf("third rule: want the core's user accepted, got %#v", rs[2])
	}
	cmp := rs[2][1].(*expr.Cmp)
	if len(cmp.Data) != 4 || cmp.Data[0] != 0 {
		t.Fatalf("uid 0 as 4 bytes, got %v", cmp.Data)
	}
}

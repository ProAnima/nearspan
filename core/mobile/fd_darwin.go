//go:build darwin

package mobile

import "golang.org/x/sys/unix"

// iOS and macOS (GOOS ios also builds darwin files): the core runs in the
// packet tunnel provider of a Network Extension (docs/apple.md). Which of
// the two: kind_iphone.go, kind_macos.go.

// On Apple the provider's own sockets stay outside its tunnel, there is no
// owner of a connection to ask for, and Go reads the interfaces itself.
const (
	platformInterfaces = false
	platformOwners     = false
)

const utunControlName = "com.apple.net.utun_control"

// TunnelFileDescriptor finds the utun socket the Network Extension made for
// this process after setTunnelNetworkSettings, or -1. NEPacketTunnelFlow
// does not hand it out; the provider calls this from OpenTun (the way
// WireGuard and sing-box find it).
func TunnelFileDescriptor() int32 {
	info := &unix.CtlInfo{}
	copy(info.Name[:], utunControlName)
	for fd := range 1024 {
		addr, err := unix.Getpeername(fd)
		if err != nil {
			continue
		}
		ctl, ok := addr.(*unix.SockaddrCtl)
		if !ok {
			continue
		}
		if info.Id == 0 {
			if err := unix.IoctlCtlInfo(fd, info); err != nil {
				continue
			}
		}
		if ctl.ID == info.Id {
			return int32(fd)
		}
	}
	return -1
}

// tunnelName asks the kernel for the name of the utun device behind fd.
func tunnelName(fd int32) (string, error) {
	// SYSPROTO_CONTROL, UTUN_OPT_IFNAME.
	return unix.GetsockoptString(int(fd), 2, 2)
}

// ownTunnel gives the engine its own copy of the descriptor: the Network
// Extension keeps the original and closes it when the tunnel stops.
func ownTunnel(fd int32) (int, error) {
	return unix.Dup(int(fd))
}

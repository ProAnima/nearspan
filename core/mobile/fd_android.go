//go:build android

package mobile

import (
	"fmt"
	"unsafe"

	"golang.org/x/sys/unix"

	"github.com/ProAnima/nearspan/core/configgen"
)

const platformKind = configgen.Android

// Android: VpnService.protect keeps a socket out of the VPN, the system
// names the app behind a connection, and the app lists the interfaces (Go
// cannot read them there since Android 11).
const (
	platformInterfaces = true
	platformOwners     = true
)

// tunnelName asks the kernel for the name of the TUN device behind fd.
func tunnelName(fd int32) (string, error) {
	var ifr [unix.IFNAMSIZ + 64]byte
	_, _, errno := unix.Syscall(unix.SYS_IOCTL, uintptr(fd), uintptr(unix.TUNGETIFF), uintptr(unsafe.Pointer(&ifr[0])))
	if errno != 0 {
		return "", fmt.Errorf("mobile: name of the TUN device: %w", errno)
	}
	return unix.ByteSliceToString(ifr[:]), nil
}

// ownTunnel: the app detaches the descriptor and hands it over, so the core
// owns it, and closing the engine closes the VPN interface.
func ownTunnel(fd int32) (int, error) { return int(fd), nil }

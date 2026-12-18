package netroute

import (
	"fmt"
	"net"
	"net/netip"

	"golang.org/x/sys/windows"
)

func systemOwner() Owner { return owner }

func owner(dst netip.Addr) (string, error) {
	var sa windows.Sockaddr
	if dst.Is4() {
		sa = &windows.SockaddrInet4{Addr: dst.As4()}
	} else {
		sa = &windows.SockaddrInet6{Addr: dst.As16()}
	}
	var index uint32
	if err := windows.GetBestInterfaceEx(sa, &index); err != nil {
		return "", fmt.Errorf("netroute: GetBestInterfaceEx: %w", err)
	}
	ifc, err := net.InterfaceByIndex(int(index))
	if err != nil {
		return "", fmt.Errorf("netroute: interface %d: %w", index, err)
	}
	return ifc.Name, nil
}

//go:build windows

package wifi

import (
	"encoding/binary"
	"errors"
	"fmt"
	"unsafe"

	"golang.org/x/sys/windows"
)

var (
	wlanapi            = windows.NewLazySystemDLL("wlanapi.dll")
	procOpenHandle     = wlanapi.NewProc("WlanOpenHandle")
	procCloseHandle    = wlanapi.NewProc("WlanCloseHandle")
	procEnumInterfaces = wlanapi.NewProc("WlanEnumInterfaces")
	procQueryInterface = wlanapi.NewProc("WlanQueryInterface")
	procFreeMemory     = wlanapi.NewProc("WlanFreeMemory")
)

const (
	// wlan_intf_opcode_current_connection
	opcodeCurrentConnection = 7
	// wlan_interface_state_connected
	stateConnected = 1

	// WLAN_INTERFACE_INFO: a GUID, a description of 256 UTF-16 units, the
	// state.
	interfaceInfoSize = 16 + 512 + 4
	// WLAN_CONNECTION_ATTRIBUTES: state, mode, a profile name of 256 UTF-16
	// units, then WLAN_ASSOCIATION_ATTRIBUTES (68 bytes, starting with the
	// DOT11_SSID: a length, 32 bytes), then WLAN_SECURITY_ATTRIBUTES:
	// bSecurityEnabled, bOneXEnabled, dot11AuthAlgorithm, the cipher.
	ssidOffset     = 4 + 4 + 512
	securityOffset = ssidOffset + 68
	attributesSize = securityOffset + 16

	errorServiceNotActive = 1062
	errorInvalidState     = 5023
)

// securedAuth are the DOT11_AUTH_ALGORITHM values of a network with a
// password or a sign-in: WPA, WPA-PSK, RSNA (WPA2), RSNA-PSK, WPA3
// enterprise 192, WPA3-SAE, WPA3 enterprise. Open (1), shared-key WEP (2),
// WPA-None (5) and OWE (10, encrypted but anyone joins) are not.
var securedAuth = map[uint32]bool{3: true, 4: true, 6: true, 7: true, 8: true, 9: true, 11: true}

// current asks the WLAN service for the network of the first connected
// Wi-Fi interface; SSID "" when there is none (no Wi-Fi adapter, the
// service off, not connected). Read only: nothing is changed.
func current() (Network, error) {
	if err := wlanapi.Load(); err != nil {
		// Windows without the WLAN service's library (a server): no Wi-Fi.
		return Network{}, nil
	}
	var version uint32
	var handle windows.Handle
	if r, _, _ := procOpenHandle.Call(2, 0, uintptr(unsafe.Pointer(&version)), uintptr(unsafe.Pointer(&handle))); r != 0 {
		if r == errorServiceNotActive {
			return Network{}, nil
		}
		return Network{}, fmt.Errorf("wifi: WlanOpenHandle: %w", windows.Errno(r))
	}
	defer procCloseHandle.Call(uintptr(handle), 0)

	var list unsafe.Pointer
	if r, _, _ := procEnumInterfaces.Call(uintptr(handle), 0, uintptr(unsafe.Pointer(&list))); r != 0 {
		return Network{}, fmt.Errorf("wifi: WlanEnumInterfaces: %w", windows.Errno(r))
	}
	defer procFreeMemory.Call(uintptr(list))
	count := *(*uint32)(list)
	for i := uint32(0); i < count && i < 64; i++ {
		info := unsafe.Add(list, 8+int(i)*interfaceInfoSize)
		if *(*uint32)(unsafe.Add(info, 16+512)) != stateConnected {
			continue
		}
		var size uint32
		var data unsafe.Pointer
		r, _, _ := procQueryInterface.Call(uintptr(handle), uintptr(info), opcodeCurrentConnection, 0,
			uintptr(unsafe.Pointer(&size)), uintptr(unsafe.Pointer(&data)), 0)
		if r == errorInvalidState {
			continue
		}
		if r != 0 {
			return Network{}, fmt.Errorf("wifi: WlanQueryInterface: %w", windows.Errno(r))
		}
		n, err := networkAt(data, size)
		procFreeMemory.Call(uintptr(data))
		if err != nil {
			return Network{}, err
		}
		if n.SSID != "" {
			return n, nil
		}
	}
	return Network{}, nil
}

// networkAt reads the SSID and the security of WLAN_CONNECTION_ATTRIBUTES
// at data.
func networkAt(data unsafe.Pointer, size uint32) (Network, error) {
	if data == nil || size < attributesSize {
		return Network{}, errors.New("wifi: the connection attributes are too short")
	}
	return parseAttributes(unsafe.Slice((*byte)(data), attributesSize))
}

// parseAttributes reads WLAN_CONNECTION_ATTRIBUTES from its bytes.
func parseAttributes(b []byte) (Network, error) {
	if len(b) < attributesSize {
		return Network{}, errors.New("wifi: the connection attributes are too short")
	}
	u32 := func(at int) uint32 { return binary.LittleEndian.Uint32(b[at:]) }
	n := u32(ssidOffset)
	if n > 32 {
		return Network{}, errors.New("wifi: an SSID longer than 32 bytes")
	}
	net := Network{SSID: SSIDFromBytes(b[ssidOffset+4 : ssidOffset+4+int(n)]), Security: SecurityOpen}
	if u32(securityOffset) != 0 && securedAuth[u32(securityOffset+8)] {
		net.Security = SecuritySecured
	}
	return net, nil
}

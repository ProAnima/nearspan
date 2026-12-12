//go:build windows

package wifi

import (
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
	// units, then the association's DOT11_SSID (a length, 32 bytes).
	ssidOffset = 4 + 4 + 512

	errorServiceNotActive = 1062
	errorInvalidState     = 5023
)

// current asks the WLAN service for the SSID of the first connected Wi-Fi
// interface; "" when there is none (no Wi-Fi adapter, the service off, not
// connected). Read only: nothing is changed.
func current() (string, error) {
	if err := wlanapi.Load(); err != nil {
		// Windows without the WLAN service's library (a server): no Wi-Fi.
		return "", nil
	}
	var version uint32
	var handle windows.Handle
	if r, _, _ := procOpenHandle.Call(2, 0, uintptr(unsafe.Pointer(&version)), uintptr(unsafe.Pointer(&handle))); r != 0 {
		if r == errorServiceNotActive {
			return "", nil
		}
		return "", fmt.Errorf("wifi: WlanOpenHandle: %w", windows.Errno(r))
	}
	defer procCloseHandle.Call(uintptr(handle), 0)

	var list unsafe.Pointer
	if r, _, _ := procEnumInterfaces.Call(uintptr(handle), 0, uintptr(unsafe.Pointer(&list))); r != 0 {
		return "", fmt.Errorf("wifi: WlanEnumInterfaces: %w", windows.Errno(r))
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
			return "", fmt.Errorf("wifi: WlanQueryInterface: %w", windows.Errno(r))
		}
		ssid, err := ssidAt(data, size)
		procFreeMemory.Call(uintptr(data))
		if err != nil {
			return "", err
		}
		if ssid != "" {
			return ssid, nil
		}
	}
	return "", nil
}

// ssidAt reads the DOT11_SSID of WLAN_CONNECTION_ATTRIBUTES at data.
func ssidAt(data unsafe.Pointer, size uint32) (string, error) {
	if data == nil || size < ssidOffset+4+32 {
		return "", errors.New("wifi: the connection attributes are too short")
	}
	n := *(*uint32)(unsafe.Add(data, ssidOffset))
	if n > 32 {
		return "", errors.New("wifi: an SSID longer than 32 bytes")
	}
	return string(unsafe.Slice((*byte)(unsafe.Add(data, ssidOffset+4)), n)), nil
}

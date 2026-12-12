//go:build windows

/* SPDX-License-Identifier: MIT
 *
 * Based on wireguard-windows tunnel/firewall/blocker.go,
 * Copyright (C) 2019-2021 WireGuard LLC. All Rights Reserved.
 */

// Package wfp is the kill switch's Windows Filtering Platform blocker: it
// blocks all traffic except this process, loopback, DHCP/NDP, the given
// interfaces and the given remote prefixes. Its session is dynamic: Windows
// removes the filters when the process exits, so a crash never leaves the
// PC without internet. The rules are wireguard-windows' (see COPYING).
package wfp

import (
	"encoding/binary"
	"net/netip"
	"runtime"
	"sync"
	"unsafe"

	"golang.org/x/sys/windows"
)

type wfpObjectInstaller func(uintptr) error

type baseObjects struct {
	provider windows.GUID
	filters  windows.GUID
}

var (
	mu         sync.Mutex
	wfpSession uintptr
)

func createWfpSession() (uintptr, error) {
	sessionDisplayData, err := createWtFwpmDisplayData0("Nearspan", "Nearspan kill switch")
	if err != nil {
		return 0, wrapErr(err)
	}
	session := wtFwpmSession0{
		displayData:          *sessionDisplayData,
		flags:                cFWPM_SESSION_FLAG_DYNAMIC,
		txnWaitTimeoutInMSec: windows.INFINITE,
	}
	sessionHandle := uintptr(0)
	err = fwpmEngineOpen0(nil, cRPC_C_AUTHN_WINNT, nil, &session, unsafe.Pointer(&sessionHandle))
	if err != nil {
		return 0, wrapErr(err)
	}
	return sessionHandle, nil
}

func registerBaseObjects(session uintptr) (*baseObjects, error) {
	bo := &baseObjects{}
	var err error
	if bo.provider, err = windows.GenerateGUID(); err != nil {
		return nil, wrapErr(err)
	}
	if bo.filters, err = windows.GenerateGUID(); err != nil {
		return nil, wrapErr(err)
	}
	displayData, err := createWtFwpmDisplayData0("Nearspan", "Nearspan provider")
	if err != nil {
		return nil, wrapErr(err)
	}
	provider := wtFwpmProvider0{providerKey: bo.provider, displayData: *displayData}
	if err = fwpmProviderAdd0(session, &provider, 0); err != nil {
		return nil, wrapErr(err)
	}
	displayData, err = createWtFwpmDisplayData0("Nearspan filters", "Kill switch")
	if err != nil {
		return nil, wrapErr(err)
	}
	sublayer := wtFwpmSublayer0{
		subLayerKey: bo.filters,
		displayData: *displayData,
		providerKey: &bo.provider,
		weight:      ^uint16(0),
	}
	if err = fwpmSubLayerAdd0(session, &sublayer, 0); err != nil {
		return nil, wrapErr(err)
	}
	return bo, nil
}

// Enable installs (or replaces) the blocker. The new filters go in before
// the old session closes, so there is no moment without them.
//
// Weights, highest first (the first match decides): this process 15,
// loopback 14, the VPN adapters 13 and the DNS servers in dnsPermit 13, any
// other DNS (port 53) blocked at 12, the permitted ranges, DHCP and NDP 11,
// everything else blocked at 0. DNS sits above the permitted ranges: the
// router is on the local network, and Windows would otherwise send every
// name an app looks up to it (and so to the ISP) while the VPN is down.
func Enable(interfaces []uint64, permit []netip.Prefix, dnsPermit []netip.Addr) error {
	mu.Lock()
	defer mu.Unlock()
	session, err := createWfpSession()
	if err != nil {
		return err
	}
	install := func(session uintptr) error {
		bo, err := registerBaseObjects(session)
		if err != nil {
			return err
		}
		if err = permitWireGuardService(session, bo, 15); err != nil {
			return err
		}
		if err = permitLoopback(session, bo, 14); err != nil {
			return err
		}
		for _, luid := range interfaces {
			if err = permitTunInterface(session, bo, 13, luid); err != nil {
				return err
			}
		}
		if err = blockDNS(dnsPermit, session, bo, 13, 12); err != nil {
			return err
		}
		for _, p := range permit {
			if err = permitRemotePrefix(session, bo, 11, p); err != nil {
				return err
			}
		}
		if err = permitDHCPIPv4(session, bo, 11); err != nil {
			return err
		}
		if err = permitDHCPIPv6(session, bo, 11); err != nil {
			return err
		}
		if err = permitNdp(session, bo, 11); err != nil {
			return err
		}
		return blockAll(session, bo, 0)
	}
	if err = runTransaction(session, install); err != nil {
		fwpmEngineClose0(session)
		return wrapErr(err)
	}
	if wfpSession != 0 {
		fwpmEngineClose0(wfpSession)
	}
	wfpSession = session
	return nil
}

// Disable removes the blocker.
func Disable() {
	mu.Lock()
	defer mu.Unlock()
	if wfpSession != 0 {
		fwpmEngineClose0(wfpSession)
		wfpSession = 0
	}
}

// permitRemotePrefix permits traffic to and from one remote range in both
// directions (the local network, the private network's addresses).
func permitRemotePrefix(session uintptr, bo *baseObjects, weight uint8, p netip.Prefix) error {
	p = p.Masked()
	var (
		v4         wtFwpV4AddrAndMask
		v6         wtFwpV6AddrAndMask
		cond       wtFwpmFilterCondition0
		out, in    windows.GUID
		familyName string
	)
	cond.fieldKey = cFWPM_CONDITION_IP_REMOTE_ADDRESS
	cond.matchType = cFWP_MATCH_EQUAL
	if p.Addr().Is4() {
		v4.addr = binary.BigEndian.Uint32(p.Addr().AsSlice())
		if p.Bits() > 0 {
			v4.mask = ^uint32(0) << (32 - p.Bits())
		}
		cond.conditionValue._type = cFWP_V4_ADDR_MASK
		cond.conditionValue.value = uintptr(unsafe.Pointer(&v4))
		out, in, familyName = cFWPM_LAYER_ALE_AUTH_CONNECT_V4, cFWPM_LAYER_ALE_AUTH_RECV_ACCEPT_V4, "IPv4"
	} else {
		v6.addr = p.Addr().As16()
		v6.prefixLength = uint8(p.Bits())
		cond.conditionValue._type = cFWP_V6_ADDR_MASK
		cond.conditionValue.value = uintptr(unsafe.Pointer(&v6))
		out, in, familyName = cFWPM_LAYER_ALE_AUTH_CONNECT_V6, cFWPM_LAYER_ALE_AUTH_RECV_ACCEPT_V6, "IPv6"
	}
	filter := wtFwpmFilter0{
		providerKey:         &bo.provider,
		subLayerKey:         bo.filters,
		weight:              filterWeight(weight),
		numFilterConditions: 1,
		filterCondition:     &cond,
		action:              wtFwpmAction0{_type: cFWP_ACTION_PERMIT},
	}
	filterID := uint64(0)
	for _, layer := range []struct {
		key  windows.GUID
		name string
	}{{out, "outbound"}, {in, "inbound"}} {
		displayData, err := createWtFwpmDisplayData0("Permit "+layer.name+" "+familyName+" to "+p.String(), "")
		if err != nil {
			return wrapErr(err)
		}
		filter.displayData = *displayData
		filter.layerKey = layer.key
		if err = fwpmFilterAdd0(session, &filter, 0, &filterID); err != nil {
			return wrapErr(err)
		}
	}
	runtime.KeepAlive(&v4)
	runtime.KeepAlive(&v6)
	return nil
}

package mobile

import (
	"context"
	"encoding/json"
	"errors"
	"net"
	"net/netip"
	"strings"
	"sync"

	"github.com/sagernet/sing-box/adapter"
	C "github.com/sagernet/sing-box/constant"
	"github.com/sagernet/sing-box/option"
	tun "github.com/sagernet/sing-tun"
	"github.com/sagernet/sing/common/control"
	"github.com/sagernet/sing/common/logger"
)

// platformWrapper adapts Platform to sing-box, like libbox does for the
// official client, with only what Nearspan needs: the VPN interface,
// socket protection, the default-network monitor, interfaces and app
// owners for package rules (the last two on Android only).
type platformWrapper struct {
	p              Platform
	networkManager adapter.NetworkManager

	access           sync.Mutex
	myTunName        string
	myTunAddress     []netip.Addr
	defaultInterface *control.Interface
	expensive        bool
}

var _ adapter.PlatformInterface = (*platformWrapper)(nil)

var errUnsupported = errors.New("mobile: not supported on this platform")

func (w *platformWrapper) Initialize(networkManager adapter.NetworkManager) error {
	w.networkManager = networkManager
	return nil
}

func (w *platformWrapper) UsePlatformAutoDetectInterfaceControl() bool { return true }

func (w *platformWrapper) AutoDetectInterfaceControl(fd int) error {
	return w.p.Protect(int32(fd))
}

func (w *platformWrapper) UsePlatformInterface() bool { return true }

func (w *platformWrapper) OpenInterface(options *tun.Options, _ option.TunPlatformOptions) (tun.Tun, error) {
	if len(options.IncludeUID) > 0 || len(options.ExcludeUID) > 0 || len(options.IncludeAndroidUser) > 0 {
		return nil, errors.New("mobile: uid and user filters are not supported")
	}
	ranges, err := options.BuildAutoRouteRanges(true)
	if err != nil {
		return nil, err
	}
	dns, err := options.DNSServerAddress()
	if err != nil {
		return nil, err
	}
	var routes4, routes6 []netip.Prefix
	for _, r := range ranges {
		if r.Addr().Is4() {
			routes4 = append(routes4, r)
		} else {
			routes6 = append(routes6, r)
		}
	}
	fd, err := w.p.OpenTun(&TunOptions{
		MTU:          int32(options.MTU),
		Inet4Address: joinPrefixes(options.Inet4Address),
		Inet6Address: joinPrefixes(options.Inet6Address),
		Inet4Routes:  joinPrefixes(routes4),
		Inet6Routes:  joinPrefixes(routes6),
		DNSServers:   joinAddrs(dns),
		// Our own list format (configgen.ExcludedPackages); the app expands it.
		ExcludePackages: strings.Join(options.ExcludePackage, ","),
	})
	if err != nil {
		return nil, err
	}
	name, err := tunnelName(fd)
	if err != nil {
		return nil, err
	}
	options.Name = name
	if options.InterfaceMonitor != nil {
		options.InterfaceMonitor.RegisterMyInterface(name)
	}
	// Android: the core owns the descriptor; Apple: a copy (ownTunnel).
	own, err := ownTunnel(fd)
	if err != nil {
		return nil, err
	}
	options.FileDescriptor = own
	addrs := make([]netip.Addr, 0, len(options.Inet4Address)+len(options.Inet6Address))
	for _, p := range append(append([]netip.Prefix{}, options.Inet4Address...), options.Inet6Address...) {
		addrs = append(addrs, p.Addr())
	}
	w.access.Lock()
	w.myTunName, w.myTunAddress = name, addrs
	w.access.Unlock()
	return tun.New(*options)
}

func (w *platformWrapper) ProcessPlatformOptions(option.TunPlatformOptions) error { return nil }

func (w *platformWrapper) MyInterfaceAddress() []netip.Addr {
	w.access.Lock()
	defer w.access.Unlock()
	return w.myTunAddress
}

func (w *platformWrapper) UsePlatformDefaultInterfaceMonitor() bool { return true }

func (w *platformWrapper) CreateDefaultInterfaceMonitor(l logger.Logger) tun.DefaultInterfaceMonitor {
	return &defaultMonitor{w: w, logger: l}
}

func (w *platformWrapper) UsePlatformNetworkInterfaces() bool { return platformInterfaces }

// jsonInterface is one entry of Platform.InterfacesJSON.
type jsonInterface struct {
	Name      string   `json:"name"`
	Index     int      `json:"index"`
	MTU       int      `json:"mtu"`
	Flags     uint32   `json:"flags"`
	Type      string   `json:"type"`
	Addresses []string `json:"addresses"`
	DNS       []string `json:"dns"`
	Gateways  []string `json:"gateways"`
	Metered   bool     `json:"metered"`
}

func (w *platformWrapper) NetworkInterfaces() ([]adapter.NetworkInterface, error) {
	raw, err := w.p.InterfacesJSON()
	if err != nil {
		return nil, err
	}
	var list []jsonInterface
	if err := json.Unmarshal([]byte(raw), &list); err != nil {
		return nil, err
	}
	w.access.Lock()
	def, myTun, expensive := w.defaultInterface, w.myTunName, w.expensive
	w.access.Unlock()
	seen := map[string]bool{}
	var out []adapter.NetworkInterface
	for _, it := range list {
		if seen[it.Name] {
			continue
		}
		seen[it.Name] = true
		var prefixes []netip.Prefix
		for _, a := range it.Addresses {
			if p, err := netip.ParsePrefix(a); err == nil {
				prefixes = append(prefixes, p)
			}
		}
		var gateways []netip.Addr
		for _, g := range it.Gateways {
			if a, err := netip.ParseAddr(g); err == nil {
				gateways = append(gateways, a.Unmap().WithZone(""))
			}
		}
		isDefault := it.Name != myTun && def != nil && it.Index == def.Index
		out = append(out, adapter.NetworkInterface{
			Interface: control.Interface{
				Index: it.Index, MTU: it.MTU, Name: it.Name, Addresses: prefixes, Flags: linkFlags(it.Flags),
			},
			Type:       interfaceType(it.Type),
			DNSServers: it.DNS,
			Gateways:   gateways,
			Expensive:  it.Metered || isDefault && expensive,
		})
	}
	return out, nil
}

func interfaceType(t string) C.InterfaceType {
	switch t {
	case "wifi":
		return C.InterfaceTypeWIFI
	case "cellular":
		return C.InterfaceTypeCellular
	case "ethernet":
		return C.InterfaceTypeEthernet
	}
	return C.InterfaceTypeOther
}

// Linux interface flags as Android's NetworkInterface reports them.
const (
	iffUp        = 0x1
	iffBroadcast = 0x2
	iffLoopback  = 0x8
	iffPointPt   = 0x10
	iffRunning   = 0x40
	iffMulticast = 0x1000
)

func linkFlags(raw uint32) net.Flags {
	var f net.Flags
	if raw&iffUp != 0 {
		f |= net.FlagUp
	}
	if raw&iffRunning != 0 {
		f |= net.FlagRunning
	}
	if raw&iffBroadcast != 0 {
		f |= net.FlagBroadcast
	}
	if raw&iffLoopback != 0 {
		f |= net.FlagLoopback
	}
	if raw&iffPointPt != 0 {
		f |= net.FlagPointToPoint
	}
	if raw&iffMulticast != 0 {
		f |= net.FlagMulticast
	}
	return f
}

func (w *platformWrapper) UnderNetworkExtension() bool              { return networkExtension.Load() }
func (w *platformWrapper) NetworkExtensionIncludeAllNetworks() bool { return false }
func (w *platformWrapper) ClearDNSCache()                           {}
func (w *platformWrapper) RequestPermissionForWIFIState() error     { return nil }
func (w *platformWrapper) UsePlatformWIFIMonitor() bool             { return false }
func (w *platformWrapper) ReadWIFIState(context.Context) adapter.WIFIState {
	return adapter.WIFIState{}
}

func (w *platformWrapper) UsePlatformConnectionOwnerFinder() bool { return platformOwners }

func (w *platformWrapper) FindConnectionOwner(r *adapter.FindConnectionOwnerRequest) (*adapter.ConnectionOwner, error) {
	pkg, err := w.p.FindOwnerPackage(r.IpProtocol, r.SourceAddress, r.SourcePort, r.DestinationAddress, r.DestinationPort)
	if err != nil {
		return nil, err
	}
	if pkg == "" {
		return nil, errors.New("mobile: connection owner not found")
	}
	return &adapter.ConnectionOwner{AndroidPackageNames: strings.Split(pkg, ",")}, nil
}

func (w *platformWrapper) UsePlatformNotification() bool                { return false }
func (w *platformWrapper) SendNotification(*adapter.Notification) error { return nil }
func (w *platformWrapper) CancelNotification(string, int32) error       { return nil }
func (w *platformWrapper) UsePlatformNeighborResolver() bool            { return false }
func (w *platformWrapper) StartNeighborMonitor(adapter.NeighborUpdateListener) error {
	return errUnsupported
}
func (w *platformWrapper) CloseNeighborMonitor(adapter.NeighborUpdateListener) error { return nil }
func (w *platformWrapper) UsePlatformShell() bool                                    { return false }
func (w *platformWrapper) CheckPlatformShell() error                                 { return errUnsupported }
func (w *platformWrapper) OpenShellSession(*adapter.PlatformUser, string, []string, string, int32, int32) (adapter.ShellSession, error) {
	return nil, errUnsupported
}
func (w *platformWrapper) LookupUser(string) (*adapter.PlatformUser, error) {
	return nil, errUnsupported
}
func (w *platformWrapper) LookupSFTPServer() (string, error)     { return "", errUnsupported }
func (w *platformWrapper) ReadSystemSSHHostKey() ([]byte, error) { return nil, errUnsupported }
func (w *platformWrapper) TailscaleHostname() string             { return "" }
func (w *platformWrapper) UsePlatformBridge() bool               { return false }
func (w *platformWrapper) CreateBridge(adapter.BridgeOptions) (adapter.BridgeSession, error) {
	return nil, errUnsupported
}

func joinPrefixes(ps []netip.Prefix) string {
	s := make([]string, len(ps))
	for i, p := range ps {
		s[i] = p.String()
	}
	return strings.Join(s, ",")
}

func joinAddrs(as []netip.Addr) string {
	s := make([]string, len(as))
	for i, a := range as {
		s[i] = a.String()
	}
	return strings.Join(s, ",")
}

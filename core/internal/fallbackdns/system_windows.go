package fallbackdns

import "net"

// windowsClient asks Windows' own DNS client, as every other program does
// (Go calls GetAddrInfoExW when PreferGo is false).
var windowsClient = &net.Resolver{}

// systemResolvers is the system's DNS, asked two ways at once: Windows' own
// client, which follows another VPN on the computer, and Go's own resolver
// (the Windows service sets net.DefaultResolver.PreferGo), which keeps
// working while the kill switch lets only the core's DNS out. When Go's
// resolver is not in use the two are the same and it is asked once.
func systemResolvers() []*net.Resolver {
	if !net.DefaultResolver.PreferGo {
		return []*net.Resolver{net.DefaultResolver}
	}
	return []*net.Resolver{windowsClient, net.DefaultResolver}
}

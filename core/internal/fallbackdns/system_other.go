//go:build !windows

package fallbackdns

import "net"

// systemResolvers is the system's DNS: the default resolver.
func systemResolvers() []*net.Resolver { return []*net.Resolver{net.DefaultResolver} }

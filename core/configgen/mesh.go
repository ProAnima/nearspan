package configgen

import (
	"encoding/json"
	"errors"
	"fmt"
)

// BuildMesh renders a configuration with only the private network: no VPN
// tunnel, no routes, everything else goes out directly. The service runs it
// whenever the VPN is off or cannot start, so the user's devices can still
// reach this one over RDP.
func BuildMesh(in Input) ([]byte, error) {
	if in.Server == nil {
		return nil, errors.New("configgen: server config is required")
	}
	if err := in.Server.Validate(); err != nil {
		return nil, err
	}
	if !supported(in.Platform) {
		return nil, fmt.Errorf("configgen: unsupported platform %q", in.Platform)
	}
	if in.StateDir == "" {
		return nil, errors.New("configgen: state directory is required")
	}
	if in.Server.Mesh.ControlURL == "" {
		return nil, errors.New("configgen: the server config has no private network")
	}

	servers := []any{object{"type": "https", "tag": TagDNSDirect, "server": in.Server.DNS.Direct}}
	if in.SystemDNS {
		servers = append(servers, object{"type": systemDNSType, "tag": TagDNSSystem, "upstream": TagDNSDirect})
	}
	// The routes below are the VPN's, with their resolvers.
	if own, ok := ownDNS(in); ok {
		servers = append(servers, own)
	}
	dns := object{"servers": servers, "final": in.resolver()}
	route := object{
		"final":                   TagDirect,
		"auto_detect_interface":   true,
		"default_domain_resolver": in.resolver(),
	}
	if err := in.Local.Validate(in.Server); err != nil {
		return nil, err
	}
	routes, err := routeOutbounds(in, false)
	if err != nil {
		return nil, err
	}
	cfg := object{
		"log":       buildLog(in),
		"dns":       dns,
		"endpoints": []any{buildMesh(in)},
		// Our routes are here only for the private network's own traffic
		// (mesh-path); everything else on the PC stays untouched.
		"outbounds": append(routes, meshPath(in, routes)),
		"route":     route,
	}
	if MeshInVPN(in.Platform) {
		// Android and Apple have no system interface for the mesh: one tunnel
		// (VpnService, packet tunnel) that carries the mesh ranges only, the
		// rest of the device untouched.
		tun := object{
			"type":          "tun",
			"tag":           TagTun,
			"address":       TunAddress,
			"auto_route":    true,
			"route_address": MeshPrefixes,
			"stack":         TunStack(in.Platform),
		}
		// Even this tunnel makes Android report "VPN" to the apps in it.
		if ex := ExcludedPackages(in); len(ex) > 0 {
			tun["exclude_package"] = ex
		}
		cfg["inbounds"] = []any{tun}
		rules := []any{
			object{"action": "sniff"},
			object{"protocol": "dns", "action": "hijack-dns"},
			object{"ip_cidr": MeshPrefixes, "outbound": TagMesh},
		}
		route["rules"] = rules
		if in.Platform == IOS {
			cfg["services"] = iosServices()
		}
		if base := in.Server.Mesh.BaseDomain; base != "" {
			dns["servers"] = append(servers,
				object{"type": "tailscale", "tag": TagDNSMesh, "endpoint": TagMesh, "accept_search_domain": true})
			dns["rules"] = []any{object{"domain_suffix": []string{base}, "server": TagDNSMesh}}
		}
	}
	return json.MarshalIndent(cfg, "", "  ")
}

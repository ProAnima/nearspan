package configgen

import (
	"encoding/json"
	"errors"
)

// BuildProbe renders a config that only measures routes (the speed test
// while the VPN is off): every route of the ladder as an outbound behind
// the "proxy" selector the engine expects, and nothing that takes traffic -
// no VPN interface, no inbound, no private network. The engine's probe then
// times a real request through each route, as it does for the VPN.
func BuildProbe(in Input) ([]byte, error) {
	if in.Server == nil {
		return nil, errors.New("configgen: server config is required")
	}
	if err := in.Server.Validate(); err != nil {
		return nil, err
	}
	if err := in.Local.Validate(in.Server); err != nil {
		return nil, err
	}
	ids := in.Local.LadderIDs(in.Server)
	if len(ids) == 0 {
		return nil, errors.New("configgen: no routes: add a server first")
	}
	routes, err := routeOutbounds(in, false)
	if err != nil {
		return nil, err
	}
	outbounds := append([]any{object{
		"type":      "selector",
		"tag":       TagProxy,
		"outbounds": append(append([]string(nil), ids...), TagDirect),
		"default":   ids[0],
	}}, routes...)
	servers := []any{object{"type": "https", "tag": TagDNSDirect, "server": in.Server.DNS.Direct}}
	if own, ok := ownDNS(in); ok {
		servers = append(servers, own)
	}
	return json.MarshalIndent(object{
		"log":       object{"disabled": true},
		"dns":       object{"servers": servers, "final": TagDNSDirect},
		"outbounds": outbounds,
		"route":     object{"final": TagDirect, "default_domain_resolver": TagDNSDirect},
	}, "", "  ")
}

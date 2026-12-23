package service

import (
	"encoding/json"
	"slices"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/internal/awg"
)

// meshRouteChanged reports whether the private network runs, in an engine of
// its own, with an AmneziaWG route that now has other settings and the same
// keys. A server keeps one session for a key: with the VPN on the new
// settings and the private network on the old ones there would be two
// tunnels with one key, which take the session from each other, and every
// third check of the route would fail (docs/failure-modes.md).
func (s *Service) meshRouteChanged() bool {
	s.mu.Lock()
	on, running := s.meshEng != nil, s.meshConfig
	s.mu.Unlock()
	if !on || configgen.MeshInVPN(s.opts.Platform) {
		return false
	}
	next, err := s.meshConfigNow()
	return err == nil && awgRouteChanged(running, next)
}

// awgRouteChanged reports whether some keys lead to other AmneziaWG routes in
// next than in running. Keys that only one of them has do no harm.
func awgRouteChanged(running, next []byte) bool {
	before, after := awgRoutes(running), awgRoutes(next)
	for keys, routes := range before {
		if now, ok := after[keys]; ok && !slices.Equal(routes, now) {
			return true
		}
	}
	return false
}

// awgRoutes are the AmneziaWG routes of a config, by their keys: the settings
// of each as text, without its name, which no server sees.
func awgRoutes(config []byte) map[[2]string][]string {
	var parsed struct {
		Outbounds []map[string]any `json:"outbounds"`
	}
	if json.Unmarshal(config, &parsed) != nil {
		return nil
	}
	routes := map[[2]string][]string{}
	for _, o := range parsed.Outbounds {
		if o["type"] != awg.Type {
			continue
		}
		private, _ := o["private_key"].(string)
		public, _ := o["peer_public_key"].(string)
		delete(o, "tag")
		text, _ := json.Marshal(o)
		keys := [2]string{private, public}
		routes[keys] = append(routes[keys], string(text))
	}
	for _, same := range routes {
		slices.Sort(same)
	}
	return routes
}

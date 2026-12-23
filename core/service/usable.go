package service

import (
	"bytes"
	"encoding/json"
	"log"
	"strings"
	"sync"

	"github.com/ProAnima/nearspan/core/contract"
)

// One own route that sing-box cannot build must not cost the user the VPN:
// sing-box refuses a whole config for one bad outbound, and with the kill
// switch on that is no internet at all. A route is checked when it is added
// (routes.go); this is the same check for the routes already in the
// settings - saved by an older version, edited by hand, or acceptable to an
// older sing-box - made before every start. A route that fails is left out
// of the config and of the ladder, and its reason is shown with it.

// routeChecks remembers what the check said about a route as it is stored,
// so it is paid for once.
type routeChecks struct {
	mu   sync.Mutex
	seen map[string]string
}

func checkKey(r contract.ExtraRoute) string {
	return r.ID + "\n" + r.Link + "\n" + string(r.Outbound)
}

// known is what is already known about a stored route, without building
// anything: for callers that hold the service's lock.
func (c *routeChecks) known(r contract.ExtraRoute) (string, bool) {
	c.mu.Lock()
	defer c.mu.Unlock()
	text, ok := c.seen[checkKey(r)]
	return text, ok
}

// problem is why a stored route cannot be used ("" when it can). The first
// call for a route builds it; never call it with the service's lock held.
func (c *routeChecks) problem(r contract.ExtraRoute) string {
	if text, ok := c.known(r); ok {
		return text
	}
	text := ""
	if route, err := r.Route(); err != nil {
		text = err.Error()
	} else if err := checkOutbound(route.Outbound); err != nil {
		text = scrub(err.Error(), route.Outbound)
	}
	c.mu.Lock()
	defer c.mu.Unlock()
	if c.seen == nil || len(c.seen) > 4*contract.MaxExtraRoutes {
		c.seen = map[string]string{}
	}
	if _, raced := c.seen[checkKey(r)]; !raced && text != "" {
		log.Printf("service: own route %s (%q) is left out: %s", r.ID, r.Label, text)
	}
	c.seen[checkKey(r)] = text
	return text
}

// secretFields are the outbound fields whose values must not show up in a
// log, in the status or in a subscription's error: sing-box quotes what it
// could not parse.
var secretFields = map[string]bool{
	"uuid": true, "password": true, "private_key": true, "pre_shared_key": true, "auth_str": true, "auth": true,
	"username": true, "obfs": true,
}

// scrub removes a route's secrets from a message about it.
func scrub(text string, outbound map[string]any) string {
	var walk func(v any, secret bool)
	walk = func(v any, secret bool) {
		switch x := v.(type) {
		case string:
			if secret && len(x) >= 4 {
				text = strings.ReplaceAll(text, x, "***")
				// As sing-box prints a string inside JSON.
				if quoted, err := json.Marshal(x); err == nil {
					text = strings.ReplaceAll(text, strings.Trim(string(quoted), `"`), "***")
				}
			}
		case map[string]any:
			for key, item := range x {
				walk(item, secret || secretFields[key])
			}
		}
	}
	walk(outbound, false)
	return text
}

// withoutBrokenRoutes is local as the engine may be started with it: the
// own routes sing-box cannot build are left out, and nothing points at one
// (the pinned route, the route to start from).
func (s *Service) withoutBrokenRoutes(local contract.LocalSettings, startRoute string) (contract.LocalSettings, string) {
	kept := make([]contract.ExtraRoute, 0, len(local.ExtraRoutes))
	for _, r := range local.ExtraRoutes {
		if s.checks.problem(r) == "" {
			kept = append(kept, r)
			continue
		}
		if local.PinnedRoute == r.ID {
			local.PinnedRoute = ""
		}
		if startRoute == r.ID {
			startRoute = ""
		}
	}
	local.ExtraRoutes = kept
	return local, startRoute
}

// withoutBrokenRelayRoutes is a server's relay config as its private network
// may be started with it. There the relay's routes only carry the private
// network's own traffic, and the way without them is one of the ways: a
// route sing-box cannot build must not cost the administrator the server.
func withoutBrokenRelayRoutes(server *contract.ServerConfig) *contract.ServerConfig {
	var kept []contract.Route
	for _, r := range server.Routes {
		outbound := map[string]any{}
		err := json.Unmarshal(r.Outbound, &outbound)
		if err == nil {
			err = checkOutbound(outbound)
		}
		if err != nil {
			log.Printf("service: the relay's route %s is left out: %s", r.ID, scrub(err.Error(), outbound))
			continue
		}
		kept = append(kept, r)
	}
	if len(kept) == len(server.Routes) {
		return server
	}
	next := *server
	// With none left the config is still good for the direct way.
	next.Routes, next.Local = kept, next.Local || len(kept) == 0
	return &next
}

// unpinBroken takes the pin off the settings when the pinned route was
// left out of a start: the engine runs unpinned, and the settings must not
// say otherwise.
func (s *Service) unpinBroken(routeID string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.local.PinnedRoute != routeID {
		return
	}
	next := s.local
	next.PinnedRoute = ""
	data, err := json.MarshalIndent(next, "", "  ")
	if err == nil {
		err = writeFile(s.path(localFile), data)
	}
	if err != nil {
		log.Printf("service: the pin on the left-out route %s stays in the settings: %v", routeID, err)
		return
	}
	s.local = next
}

// validateLocked validates settings against the server config (nil: the
// current one) as every change of them is validated: a route that is already
// stored, unchanged, and no longer reads is not a reason to refuse an
// unrelated change - of a setting, of the pin, of the relay's config. It
// stays stored, left out at each start, until the user removes it. Caller
// holds s.mu.
func (s *Service) validateLocked(next contract.LocalSettings, server *contract.ServerConfig) error {
	stored := map[string]contract.ExtraRoute{}
	for _, r := range s.local.ExtraRoutes {
		stored[r.ID] = r
	}
	kept := make([]contract.ExtraRoute, 0, len(next.ExtraRoutes))
	for _, r := range next.ExtraRoutes {
		old, was := stored[r.ID]
		if was && old.Link == r.Link && bytes.Equal(old.Outbound, r.Outbound) && old.Source == r.Source {
			if _, err := r.Route(); err != nil {
				if next.PinnedRoute == r.ID {
					next.PinnedRoute = ""
				}
				continue
			}
		}
		kept = append(kept, r)
	}
	next.ExtraRoutes = kept
	if server == nil {
		server = contract.Effective(s.relayLocked(), next, s.deviceName())
	}
	return next.Validate(server)
}

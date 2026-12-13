package contract

import (
	"errors"
	"fmt"
	"regexp"
	"slices"
	"sort"
	"strings"
	"unicode/utf8"
)

// RouteGroup is a set of routes the user treats as one choice, a country
// say: the VPN (LocalSettings.SelectedGroup) or a rule (LocalRule.Group,
// LocalSettings.RuleSetGroups) uses the group, and the failover controller
// moves between its routes in their order. See docs/route-groups.md.
type RouteGroup struct {
	ID    string `json:"id"`
	Label string `json:"label"`
	// Country is the ISO 3166 code of a group made by country ("PL"); ""
	// for one the user made.
	Country string `json:"country,omitempty"`
	// Auto: routes of Country that appear later (a subscription refresh)
	// join this group. Only a group made by country is Auto.
	Auto bool `json:"auto,omitempty"`
	// Routes are route ids in priority order. A route that has gone (a
	// subscription dropped it) is skipped, never an error: the stored
	// settings must stay valid whatever the relay or a subscription does.
	Routes []string `json:"routes"`
	// WhenDown is what happens when no route of the group answers:
	// WhenDownNext ("", the default) goes on to the next groups in their
	// order and comes back once the group is stable again; WhenDownWait
	// keeps to the group (with the kill switch on, the internet is held).
	WhenDown string `json:"when_down,omitempty"`
}

// What a group does when none of its routes answers (RouteGroup.WhenDown).
const (
	WhenDownNext = ""
	WhenDownWait = "wait"
)

// MaxRouteGroups is how many groups the settings hold.
const MaxRouteGroups = 32

var (
	groupIDPattern = regexp.MustCompile(`^g-[0-9a-f]{10}$`)
	countryPattern = regexp.MustCompile(`^[A-Z]{2}$`)
)

// IsGroupID reports whether id has the form of a group's id.
func IsGroupID(id string) bool { return groupIDPattern.MatchString(id) }

// Group returns the group with this id, or nil.
func (l *LocalSettings) Group(id string) *RouteGroup {
	for i := range l.RouteGroups {
		if l.RouteGroups[i].ID == id {
			return &l.RouteGroups[i]
		}
	}
	return nil
}

// GroupOf returns the group a route is in, or nil.
func (l *LocalSettings) GroupOf(routeID string) *RouteGroup {
	for i := range l.RouteGroups {
		if slices.Contains(l.RouteGroups[i].Routes, routeID) {
			return &l.RouteGroups[i]
		}
	}
	return nil
}

// ladderRoutes are the routes the failover ladder may hold: the server's,
// then the user's own that are not kept for chosen services.
func (l *LocalSettings) ladderRoutes(server *ServerConfig) []string {
	ids := server.RouteIDs()
	for _, r := range l.ExtraRoutes {
		if !r.Services {
			ids = append(ids, r.ID)
		}
	}
	return ids
}

// orderedLadder is the full ladder in the user's order: the groups in their
// order, each with its routes in their order, then the routes in no group as
// RouteOrder puts them.
func (l *LocalSettings) orderedLadder(server *ServerConfig) []string {
	ids := l.ladderRoutes(server)
	if len(l.RouteGroups) == 0 {
		return ApplyOrder(ids, l.RouteOrder)
	}
	present := make(map[string]bool, len(ids))
	for _, id := range ids {
		present[id] = true
	}
	out := make([]string, 0, len(ids))
	used := make(map[string]bool, len(ids))
	for _, g := range l.RouteGroups {
		for _, id := range g.Routes {
			if present[id] && !used[id] {
				out = append(out, id)
				used[id] = true
			}
		}
	}
	var rest []string
	for _, id := range ids {
		if !used[id] {
			rest = append(rest, id)
		}
	}
	return append(out, ApplyOrder(rest, l.RouteOrder)...)
}

// groupLadder is the ladder for a choice of group: the group's routes in
// their order, then (WhenDownNext) the rest of the full ladder in its order.
// A group with none of its routes left is no choice at all: the full ladder.
func (l *LocalSettings) groupLadder(server *ServerConfig, groupID string) []string {
	full := l.orderedLadder(server)
	g := l.Group(groupID)
	if g == nil {
		return full
	}
	var own, rest []string
	for _, id := range full {
		if slices.Contains(g.Routes, id) {
			own = append(own, id)
		} else {
			rest = append(rest, id)
		}
	}
	// The group's own order, not the full ladder's (they agree, but the
	// group is what the user arranged).
	sort.SliceStable(own, func(i, j int) bool {
		return slices.Index(g.Routes, own[i]) < slices.Index(g.Routes, own[j])
	})
	if len(own) == 0 {
		return full
	}
	if g.WhenDown == WhenDownWait {
		return own
	}
	return append(own, rest...)
}

// ActiveLadder is the ladder the VPN's failover controller runs on: the
// selected group's (see groupLadder), or the full one.
func (l *LocalSettings) ActiveLadder(server *ServerConfig) []string {
	return l.groupLadder(server, l.SelectedGroup)
}

// GroupLadder is the ladder of a rule that sends its traffic to a group.
func (l *LocalSettings) GroupLadder(server *ServerConfig, groupID string) []string {
	return l.groupLadder(server, groupID)
}

// SyncRouteOrder writes the order the groups give into RouteOrder, which a
// version before groups reads: going back to one keeps the priorities.
func (l *LocalSettings) SyncRouteOrder(server *ServerConfig) {
	if len(l.RouteGroups) == 0 {
		return
	}
	order := l.orderedLadder(server)
	if len(order) > 64 {
		order = order[:64]
	}
	l.RouteOrder = order
}

// ForgetGroup takes a group that is being removed out of everything that
// names it: the VPN goes back to the automatic choice, rules to the VPN's
// own route. The group itself is not removed here.
func (l *LocalSettings) ForgetGroup(id string) {
	if l.SelectedGroup == id {
		l.SelectedGroup = ""
	}
	rules := make([]LocalRule, len(l.Rules))
	copy(rules, l.Rules)
	for i := range rules {
		if rules[i].Group == id {
			rules[i].Group = ""
		}
	}
	l.Rules = rules
	if len(l.RuleSetGroups) > 0 {
		groups := make(map[string]string, len(l.RuleSetGroups))
		for set, g := range l.RuleSetGroups {
			if g != id {
				groups[set] = g
			}
		}
		l.RuleSetGroups = groups
	}
}

// forgetRouteInGroups takes a removed route out of its group.
func (l *LocalSettings) forgetRouteInGroups(id string) {
	if len(l.RouteGroups) == 0 {
		return
	}
	groups := make([]RouteGroup, len(l.RouteGroups))
	for i, g := range l.RouteGroups {
		g.Routes = slices.DeleteFunc(slices.Clone(g.Routes), func(r string) bool { return r == id })
		groups[i] = g
	}
	l.RouteGroups = groups
}

// RuleGroup is the group a rule names, or "" for none.
func (r LocalRule) RuleGroup() string {
	if r.Action != ActionProxy {
		return ""
	}
	return r.Group
}

// SetGroup is the group the user gave a rule set, or "" for none.
func (l *LocalSettings) SetGroup(s RuleSet) string {
	if s.Action != ActionProxy {
		return ""
	}
	return l.RuleSetGroups[s.ID]
}

// UsedGroups are the groups rules and rule sets send traffic to, in the
// order of the groups, each once. A group that has gone is left out.
func (l *LocalSettings) UsedGroups() []string {
	named := map[string]bool{}
	for _, r := range l.Rules {
		if g := r.RuleGroup(); g != "" {
			named[g] = true
		}
	}
	for _, g := range l.RuleSetGroups {
		named[g] = true
	}
	var out []string
	for _, g := range l.RouteGroups {
		if named[g.ID] {
			out = append(out, g.ID)
		}
	}
	return out
}

// validateGroups checks the groups and what names them. Route ids are not
// checked against the routes there are (see RouteGroup.Routes).
func (l *LocalSettings) validateGroups() []error {
	var errs []error
	if len(l.RouteGroups) > MaxRouteGroups {
		errs = append(errs, fmt.Errorf("route_groups: at most %d", MaxRouteGroups))
	}
	ids := map[string]bool{}
	inGroup := map[string]string{}
	for i, g := range l.RouteGroups {
		if !groupIDPattern.MatchString(g.ID) || ids[g.ID] {
			errs = append(errs, fmt.Errorf("route_groups[%d]: invalid or duplicate id %q", i, g.ID))
		}
		ids[g.ID] = true
		label := strings.TrimSpace(g.Label)
		if label == "" || label != g.Label || utf8.RuneCountInString(g.Label) > 48 || !utf8.ValidString(g.Label) ||
			strings.ContainsAny(g.Label, "\r\n\t") {
			errs = append(errs, fmt.Errorf("route_groups[%d]: invalid label %q", i, g.Label))
		}
		if g.Country != "" && !countryPattern.MatchString(g.Country) {
			errs = append(errs, fmt.Errorf("route_groups[%d]: invalid country %q", i, g.Country))
		}
		if g.Auto && g.Country == "" {
			errs = append(errs, fmt.Errorf("route_groups[%d]: only a group of a country takes new routes", i))
		}
		if g.WhenDown != WhenDownNext && g.WhenDown != WhenDownWait {
			errs = append(errs, fmt.Errorf("route_groups[%d]: when_down %q is not \"\" or %q", i, g.WhenDown, WhenDownWait))
		}
		if len(g.Routes) > 64 {
			errs = append(errs, fmt.Errorf("route_groups[%d]: at most 64 routes", i))
		}
		for _, r := range g.Routes {
			if !idPattern.MatchString(r) {
				errs = append(errs, fmt.Errorf("route_groups[%d]: invalid route id %q", i, r))
				continue
			}
			if other, ok := inGroup[r]; ok {
				errs = append(errs, fmt.Errorf("route_groups[%d]: route %q is already in group %q", i, r, other))
			}
			inGroup[r] = g.ID
		}
	}
	if l.SelectedGroup != "" {
		if !ids[l.SelectedGroup] {
			errs = append(errs, fmt.Errorf("selected_group %q is not a group", l.SelectedGroup))
		}
		if l.PinnedRoute != "" {
			errs = append(errs, errors.New("selected_group and pinned_route: one choice at a time"))
		}
	}
	for i, r := range l.Rules {
		if r.Group == "" {
			continue
		}
		// Like a route, a group that has gone leaves the rule an ordinary
		// "proxy" one: only the form is checked.
		if r.Action != ActionProxy || !groupIDPattern.MatchString(r.Group) {
			errs = append(errs, fmt.Errorf("rules[%d]: a group (%q) goes with the proxy action only", i, r.Group))
		}
		if r.Route != "" {
			errs = append(errs, fmt.Errorf("rules[%d]: a route and a group: one at a time", i))
		}
	}
	if len(l.RuleSetGroups) > 64+MaxOwnRuleSets {
		errs = append(errs, fmt.Errorf("rule_set_groups: at most %d", 64+MaxOwnRuleSets))
	}
	for set, g := range l.RuleSetGroups {
		if !(idPattern.MatchString(set) || IsOwnRuleSetID(set)) || !groupIDPattern.MatchString(g) {
			errs = append(errs, fmt.Errorf("rule_set_groups: invalid entry %q: %q", set, g))
		}
		if _, routed := l.RuleSetRoutes[set]; routed {
			errs = append(errs, fmt.Errorf("rule_set_groups: set %q has a route and a group", set))
		}
	}
	if len(l.RouteCountries) > 512 {
		errs = append(errs, errors.New("route_countries: at most 512"))
	}
	for route, c := range l.RouteCountries {
		if !idPattern.MatchString(route) || !countryPattern.MatchString(c) {
			errs = append(errs, fmt.Errorf("route_countries: invalid entry %q: %q", route, c))
		}
	}
	return errs
}

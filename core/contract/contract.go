// Package contract defines the server-issued client configuration
// (proanima.client-config/v1) and the device-local settings, with validation.
// See docs/contracts/client-config-v1.md.
package contract

import (
	"encoding/json"
	"errors"
	"fmt"
	"maps"
	"net"
	"net/netip"
	"net/url"
	"regexp"
	"slices"
	"strconv"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"

	"github.com/ProAnima/nearspan/core/links"
)

const SchemaV1 = "proanima.client-config/v1"

var (
	idPattern       = regexp.MustCompile(`^[a-z0-9][a-z0-9-]{0,31}$`)
	allowedOutbound = map[string]bool{"vless": true, "trojan": true, "hysteria2": true, "amneziawg": true}
)

// OutboundTypes are the route types this client takes from a relay, in the
// order the client tells the panel (X-ProAnima-Outbounds): a panel leaves
// out routes of other types, so an older client never gets one it cannot
// run. "amneziawg" is the client's own outbound (core/internal/awg).
var OutboundTypes = []string{"vless", "trojan", "hysteria2", "amneziawg"}

// Action says where matching traffic goes.
type Action string

const (
	ActionDirect Action = "direct"
	ActionProxy  Action = "proxy"
	ActionBlock  Action = "block"
)

func (a Action) valid() bool {
	return a == ActionDirect || a == ActionProxy || a == ActionBlock
}

// ServerConfig is what the panel returns from GET /client/v1/config.
type ServerConfig struct {
	Schema   string    `json:"schema"`
	Revision string    `json:"revision"`
	IssuedAt string    `json:"issued_at"`
	Device   Device    `json:"device"`
	Routes   []Route   `json:"routes"`
	Probe    Probe     `json:"probe"`
	RuleSets []RuleSet `json:"rule_sets"`
	Mesh     Mesh      `json:"mesh"`
	DNS      DNS       `json:"dns"`
	// DeviceFolders group the private network's devices; every client of
	// the relay shows the same folders (optional).
	DeviceFolders []Folder `json:"device_folders,omitempty"`
	// RouteReports: the panel asks for route reports (nearspan-relay,
	// docs/route-reports.md). nil: collect nothing, send nothing.
	RouteReports *RouteReportsOffer `json:"route_reports,omitempty"`
	// Panel: other ways to reach the panel (nearspan-relay,
	// docs/client-api.md "Panel endpoints"). nil: only the address the
	// device enrolled with.
	Panel *PanelEndpoints `json:"panel,omitempty"`
	// Local marks a config the device built itself (no relay): it may have
	// no routes of its own and no private network.
	Local bool `json:"-"`
}

// Bounds of RouteReportsOffer.IntervalS.
const (
	RouteReportsMinInterval = 300
	RouteReportsMaxInterval = 3600
)

// RouteReportsOffer is the panel's offer of route reports: the window
// length in seconds.
type RouteReportsOffer struct {
	IntervalS int `json:"interval_s"`
}

// UnmarshalJSON reads the offer leniently: a field this client does not know
// is ignored and an interval that is not a whole number is taken as no
// offer. A reporting detail must never make the whole config, and with it
// the VPN, unusable (Parse refuses unknown fields everywhere else).
func (o *RouteReportsOffer) UnmarshalJSON(data []byte) error {
	var raw map[string]any
	if err := json.Unmarshal(data, &raw); err != nil {
		return err
	}
	*o = RouteReportsOffer{}
	if v, ok := raw["interval_s"].(float64); ok && v == float64(int(v)) {
		o.IntervalS = int(v)
	}
	return nil
}

// MaxPanelEndpoints bounds each list of PanelEndpoints.
const MaxPanelEndpoints = 8

// PanelEndpoints are the panel's other addresses. Mirrors are https base
// URLs serving the same panel, tried in order after the address the device
// enrolled with. Ingress are TCP forwarders ("host:port", "[IPv6]:port")
// to the panel's host, used when it cannot be reached directly; TLS through
// them still names the panel's host, never the forwarder's.
type PanelEndpoints struct {
	Mirrors []string `json:"mirrors,omitempty"`
	Ingress []string `json:"ingress,omitempty"`
}

// UnmarshalJSON reads the endpoints leniently, like RouteReportsOffer: a
// field this client does not know is ignored, an entry that is not valid is
// dropped (as are repeats and entries past MaxPanelEndpoints), and a value
// that is not an object counts as no endpoints. A way to reach the panel
// must never make the config, and with it the VPN, unusable.
func (p *PanelEndpoints) UnmarshalJSON(data []byte) error {
	*p = PanelEndpoints{}
	var raw map[string]json.RawMessage
	if json.Unmarshal(data, &raw) != nil {
		return nil
	}
	p.Mirrors = lenientList(raw["mirrors"], NormalizePanelMirror)
	p.Ingress = lenientList(raw["ingress"], NormalizeIngress)
	return nil
}

func lenientList(data json.RawMessage, normalize func(string) (string, bool)) []string {
	var items []any
	if json.Unmarshal(data, &items) != nil {
		return nil
	}
	var out []string
	for _, item := range items {
		s, ok := item.(string)
		if !ok {
			continue
		}
		if s, ok = normalize(s); ok && !slices.Contains(out, s) && len(out) < MaxPanelEndpoints {
			out = append(out, s)
		}
	}
	return out
}

// NormalizePanelMirror checks a mirror of the panel: an https base URL
// (no user name, path, query or fragment), returned as https://host[:port]
// with the host lower-cased.
func NormalizePanelMirror(s string) (string, bool) {
	u, err := url.Parse(strings.TrimSpace(s))
	if err != nil || !strings.EqualFold(u.Scheme, "https") || u.User != nil || u.Opaque != "" ||
		(u.Path != "" && u.Path != "/") || u.RawQuery != "" || u.Fragment != "" || u.ForceQuery {
		return "", false
	}
	host := strings.ToLower(u.Hostname())
	if !ValidHost(host) || strings.HasSuffix(u.Host, ":") {
		return "", false
	}
	if p := u.Port(); p != "" {
		if !ValidPort(p) {
			return "", false
		}
		return "https://" + net.JoinHostPort(host, p), true
	}
	if strings.Contains(host, ":") {
		return "https://[" + host + "]", true
	}
	return "https://" + host, true
}

// NormalizeIngress checks an ingress address: "host:port" or
// "[IPv6]:port", returned with the host lower-cased. The host follows
// ValidHost, so a one-word name ("ingress:443") is not an ingress address.
// The app reads the via addresses of an enrollment link by the same rule
// (app/lib/core/enroll_input.dart, normalizeIngress); both are tested on the
// examples in testdata/addresses.json.
func NormalizeIngress(s string) (string, bool) {
	host, port, err := net.SplitHostPort(strings.TrimSpace(s))
	if err != nil || !ValidPort(port) {
		return "", false
	}
	host = strings.ToLower(host)
	if !ValidHost(host) {
		return "", false
	}
	return net.JoinHostPort(host, port), true
}

// ValidPort: a decimal TCP port, 1-65535.
func ValidPort(p string) bool {
	n, err := strconv.Atoi(p)
	return err == nil && n >= 1 && n <= 65535 && strconv.Itoa(n) == p
}

// ValidHost: an IP address (without a zone), "localhost" (for development)
// or a dotted host name of letters, digits and hyphens. The host of a
// relay's server address, mirror or ingress address must be one.
func ValidHost(h string) bool {
	if addr, err := netip.ParseAddr(h); err == nil {
		return addr.Zone() == ""
	}
	return h == "localhost" || validDomain(h)
}

// RouteReportsInterval is the window length the panel asked for; false when
// it asks for no reports, or for an interval outside 300-3600 s (then
// nothing is collected either: a window the panel would refuse is no use).
func (c *ServerConfig) RouteReportsInterval() (time.Duration, bool) {
	if c == nil || c.RouteReports == nil {
		return 0, false
	}
	s := c.RouteReports.IntervalS
	if s < RouteReportsMinInterval || s > RouteReportsMaxInterval {
		return 0, false
	}
	return time.Duration(s) * time.Second, true
}

// Folder groups devices of the private network by their names.
type Folder struct {
	Name    string   `json:"name"`
	Devices []string `json:"devices"`
}

// Network kinds: which control server the private network uses.
const (
	NetworkRelay     = "relay"     // the relay's Headscale (enrollment by code)
	NetworkHeadscale = "headscale" // the user's own Headscale
	NetworkTailscale = "tailscale" // the official Tailscale service
	NetworkNone      = "none"      // no private network
)

// TailscaleControlURL is the official Tailscale control server.
const TailscaleControlURL = "https://controlplane.tailscale.com"

// Network is the private network this device joins.
type Network struct {
	Kind       string `json:"kind"`
	ControlURL string `json:"control_url,omitempty"`
	BaseDomain string `json:"base_domain,omitempty"`
}

// DefaultProbeTargets check routes when no relay says otherwise.
var DefaultProbeTargets = []string{"https://www.gstatic.com/generate_204", "https://cp.cloudflare.com/generate_204"}

// DefaultDNS serves a device without a relay: public resolvers of no
// country's own, both asked over HTTPS. Remote goes through the VPN's route;
// Direct, for direct traffic, from this device: Google Public DNS passes on
// the client's network (EDNS Client Subnet), so a site sent direct gets the
// servers nearest to the device. Not the system's resolver: the core cannot
// read it on Android, and next to another VPN it may be out of reach. A
// relay names its own (ServerConfig.DNS).
var DefaultDNS = DNS{Remote: "1.1.1.1", Direct: "8.8.8.8"}

type Device struct {
	ID   string `json:"id"`
	Name string `json:"name"`
	// Kind is DeviceServer for a device that joined with a server key; the
	// panel sends it only to a server install (panel.ServerFeature). It can
	// make an install a server and never makes a server anything else
	// (service, servermode.go); a kind not known here means nothing.
	Kind string `json:"kind,omitempty"`
}

// DeviceServer is the Kind of a server: the private network only.
const DeviceServer = "server"

// Route is one rung of the priority ladder; Routes[0] is the primary.
type Route struct {
	ID       string          `json:"id"`
	Label    string          `json:"label"`
	Outbound json.RawMessage `json:"outbound"`
}

type Probe struct {
	Targets []string `json:"targets"`
}

// RuleSet is a relay's set of domains and addresses with one action; the
// effective config also holds the user's own sets as RuleSets (Own).
type RuleSet struct {
	ID             string   `json:"id"`
	Label          string   `json:"label"`
	Action         Action   `json:"action"`
	DefaultEnabled bool     `json:"default_enabled"`
	DomainSuffixes []string `json:"domain_suffixes"`
	IPCIDRs        []string `json:"ip_cidrs"`
	// Apps are the set's programs (Windows) and packages (Android), as
	// NormalizeSetApp reads them. A relay sends them only to a client that
	// names the "rule-set-apps" feature (panel.Features).
	Apps []string `json:"apps,omitempty"`
	// Own marks one of the user's own sets (OwnRuleSet.RuleSet); a relay
	// cannot set it.
	Own bool `json:"-"`
}

type Mesh struct {
	ControlURL string `json:"control_url"`
	BaseDomain string `json:"base_domain"`
}

type DNS struct {
	Remote string `json:"remote"`
	Direct string `json:"direct"`
}

// Parse decodes and validates a server configuration.
func Parse(data []byte) (*ServerConfig, error) {
	var cfg ServerConfig
	dec := json.NewDecoder(strings.NewReader(string(data)))
	dec.DisallowUnknownFields()
	if err := dec.Decode(&cfg); err != nil {
		return nil, fmt.Errorf("client config: %w", err)
	}
	if err := cfg.Validate(); err != nil {
		return nil, err
	}
	return &cfg, nil
}

// Validate checks every field the client relies on.
func (c *ServerConfig) Validate() error {
	var errs []error
	fail := func(format string, args ...any) { errs = append(errs, fmt.Errorf(format, args...)) }

	if c.Schema != SchemaV1 {
		fail("schema %q is not %q", c.Schema, SchemaV1)
	}
	if c.Revision == "" {
		fail("revision is required")
	}
	if (len(c.Routes) == 0 && !c.Local) || len(c.Routes) > 16 {
		fail("routes: need 1-16 entries, got %d", len(c.Routes))
	}
	seen := map[string]bool{}
	for i, r := range c.Routes {
		if !idPattern.MatchString(r.ID) {
			fail("routes[%d]: invalid id %q", i, r.ID)
		}
		if seen[r.ID] {
			fail("routes[%d]: duplicate id %q", i, r.ID)
		}
		seen[r.ID] = true
		var head struct {
			Type string `json:"type"`
			Tag  string `json:"tag"`
		}
		if err := json.Unmarshal(r.Outbound, &head); err != nil {
			fail("routes[%d] %s: outbound is not an object", i, r.ID)
			continue
		}
		if !allowedOutbound[head.Type] {
			fail("routes[%d] %s: outbound type %q is not allowed", i, r.ID, head.Type)
		}
		if head.Tag != "" {
			fail("routes[%d] %s: outbound must not carry a tag", i, r.ID)
		}
	}
	if n := len(c.Probe.Targets); n < 1 || n > 4 {
		fail("probe.targets: need 1-4 entries, got %d", n)
	}
	for i, t := range c.Probe.Targets {
		if u, err := url.Parse(t); err != nil || u.Scheme != "https" || u.Host == "" {
			fail("probe.targets[%d]: %q is not an https URL", i, t)
		}
	}
	setIDs := map[string]bool{}
	for i, s := range c.RuleSets {
		validID := idPattern.MatchString(s.ID) || (s.Own && IsOwnRuleSetID(s.ID))
		if !validID || setIDs[s.ID] {
			fail("rule_sets[%d]: invalid or duplicate id %q", i, s.ID)
		}
		setIDs[s.ID] = true
		if !s.Action.valid() {
			fail("rule_sets[%d] %s: invalid action %q", i, s.ID, s.Action)
		}
		for _, d := range s.DomainSuffixes {
			// A whole zone ("ru") is a valid suffix too.
			if !validDomain(d) && !domainLabel.MatchString(strings.ToLower(d)) {
				fail("rule_sets[%d] %s: invalid domain %q", i, s.ID, d)
			}
		}
		for _, p := range s.IPCIDRs {
			if _, err := netip.ParsePrefix(p); err != nil {
				fail("rule_sets[%d] %s: invalid CIDR %q", i, s.ID, p)
			}
		}
		for _, app := range s.Apps {
			if n, ok := NormalizeSetApp(app); !ok || n != app {
				fail("rule_sets[%d] %s: invalid app %q", i, s.ID, app)
			}
		}
	}
	if c.Mesh.ControlURL != "" || !c.Local {
		if u, err := url.Parse(c.Mesh.ControlURL); err != nil || u.Scheme != "https" || u.Host == "" {
			fail("mesh.control_url %q is not an https URL", c.Mesh.ControlURL)
		}
	}
	for i, f := range c.DeviceFolders {
		if strings.TrimSpace(f.Name) == "" || len(f.Name) > 64 {
			fail("device_folders[%d]: invalid name %q", i, f.Name)
		}
	}
	if c.Mesh.BaseDomain != "" && !validDomain(c.Mesh.BaseDomain) {
		fail("mesh.base_domain %q is invalid", c.Mesh.BaseDomain)
	}
	for name, addr := range map[string]string{"dns.remote": c.DNS.Remote, "dns.direct": c.DNS.Direct} {
		if _, err := netip.ParseAddr(addr); err != nil {
			fail("%s %q must be an IP address", name, addr)
		}
	}
	return errors.Join(errs...)
}

// RouteIDs returns the ladder in priority order.
func (c *ServerConfig) RouteIDs() []string {
	ids := make([]string, len(c.Routes))
	for i, r := range c.Routes {
		ids[i] = r.ID
	}
	return ids
}

// RuleKind is what a local rule matches.
type RuleKind string

const (
	KindDomain RuleKind = "domain"
	KindIP     RuleKind = "ip"
	KindApp    RuleKind = "app"
)

// LocalRule is a user's own exception; it outranks server rule sets.
type LocalRule struct {
	Kind   RuleKind `json:"kind"`
	Value  string   `json:"value"`
	Action Action   `json:"action"`
	// Route, with the "proxy" action, is the one route this traffic takes
	// (a route's id) instead of whichever route the VPN is on. A route that
	// is gone leaves the rule an ordinary "proxy" one.
	Route string `json:"route,omitempty"`
	// Group, with the "proxy" action, sends this traffic to a route group
	// (RouteGroup.ID), with failover inside it; never together with Route.
	Group string `json:"group,omitempty"`
}

// LocalSettings live only on the device.
type LocalSettings struct {
	Rules    []LocalRule     `json:"rules"`
	RuleSets map[string]bool `json:"rule_sets"`
	// RuleSetRoutes gives a "proxy" rule set a route of its own (set id ->
	// route id), like LocalRule.Route. RuleSets and RuleSetRoutes hold the
	// relay's sets and the own ones alike: their ids never meet
	// (OwnRuleSetPrefix).
	RuleSetRoutes map[string]string `json:"rule_set_routes,omitempty"`
	// RuleSetGroups sends a "proxy" rule set to a route group (set id ->
	// group id), like LocalRule.Group; a set has a route or a group.
	RuleSetGroups map[string]string `json:"rule_set_groups,omitempty"`
	// OwnRuleSets are the user's own sets, in the order they apply (see
	// rulesets.go). They change only through their own API endpoints.
	OwnRuleSets []OwnRuleSet `json:"own_rule_sets,omitempty"`
	PinnedRoute string       `json:"pinned_route"`
	KillSwitch  bool         `json:"kill_switch"`
	// AutoConnect connects when the core starts (system start-up).
	AutoConnect bool `json:"auto_connect"`
	// MeshAlways keeps the private network up while the VPN is off or cannot
	// start, so the user's devices can still reach this one over RDP.
	MeshAlways bool `json:"mesh_always"`
	// ExtraRoutes are the user's own routes; they follow the server's ladder.
	ExtraRoutes []ExtraRoute `json:"extra_routes"`
	// Subscriptions are URLs whose links become ExtraRoutes (Source = URL).
	Subscriptions []Subscription `json:"subscriptions"`
	// UpdateChannel is the ProAnima Hub channel: "" or "stable", or "beta".
	UpdateChannel string `json:"update_channel,omitempty"`
	// StatisticsEnabled is ProAnima Brand's `statistics.enabled`: the person
	// agreed to send ProAnima Hub the anonymous usage statistics. See StatsOn.
	StatisticsEnabled bool `json:"statistics.enabled"`
	// StatisticsAsked is `statistics.asked`: the day the person answered the
	// statistics question (ISO 8601, "2026-12-16"); empty until then, and
	// until then the app asks. Cores up to 0.7 kept the answer as no_stats and
	// stats_asked: UnmarshalJSON reads them.
	StatisticsAsked string `json:"statistics.asked,omitempty"`
	// SetupHandoff is the brand's `setup.handoff`: the time stamp of the
	// installer's choice taken last (service.TakeSetupChoice; Windows).
	SetupHandoff int64 `json:"setup.handoff,omitempty"`
	// ServerReports sends route reports to the relay that issued the config
	// (ProAnima Brand shared setting "server_reports", on by default): nil
	// means on. See ServerReportsOn.
	ServerReports *bool `json:"server_reports,omitempty"`
	// Network chooses the private network; nil: the relay's when enrolled,
	// none otherwise.
	Network *Network `json:"network,omitempty"`
	// RouteOrder is the user's failover priority (route ids, first is
	// tried first). Routes it does not name follow in their own order. With
	// RouteGroups the groups give the order, and RouteOrder is written from
	// them (SyncRouteOrder) for a version before groups.
	RouteOrder []string `json:"route_order,omitempty"`
	// RouteGroups are the user's groups of routes, in priority order (see
	// groups.go).
	RouteGroups []RouteGroup `json:"route_groups,omitempty"`
	// SelectedGroup is the group the VPN keeps to (its routes first, see
	// RouteGroup.WhenDown); "" for the automatic choice over all of them.
	// Never together with PinnedRoute.
	SelectedGroup string `json:"selected_group,omitempty"`
	// RouteCountries are the countries of routes (route id -> ISO 3166
	// code) the user gave or the exit check found; they win over what a
	// route's label says (RouteCountry).
	RouteCountries map[string]string `json:"route_countries,omitempty"`
	// FolderSource picks the device folders: "relay" (the relay's, the
	// default when it has some) or "local" (Folders below).
	FolderSource string `json:"folder_source,omitempty"`
	// Folders are this device's own device folders.
	Folders []Folder `json:"folders,omitempty"`
	// DeviceMarks are what the user keeps about devices of the private
	// network, by device name: their own name, a note, a star and groups.
	// They stay on this device; the relay never gets them. At most
	// MaxDeviceMarks.
	DeviceMarks map[string]DeviceMark `json:"device_marks,omitempty"`
	// DeviceGroups are the names of the user's device groups, in their
	// order. A device may be in several (DeviceMark.Groups); a group named
	// there must be here. At most MaxDeviceGroups.
	DeviceGroups []string `json:"device_groups,omitempty"`
	// TrustedWiFi are the names (SSIDs) of Wi-Fi networks where the VPN is
	// not needed: on one of them the VPN turns off, on any other network it
	// turns on (service/trusted.go). At most MaxTrustedWiFi.
	TrustedWiFi []string `json:"trusted_wifi,omitempty"`
}

// MaxTrustedWiFi bounds LocalSettings.TrustedWiFi.
const MaxTrustedWiFi = 32

// DeviceMark is what the user keeps about one device of the private
// network (LocalSettings.DeviceMarks). Nothing here changes the network:
// it only shapes the app's list of devices.
type DeviceMark struct {
	// Label is the user's own name for the device, shown instead of its
	// network name.
	Label string `json:"label,omitempty"`
	// Note is a free text: who uses it, where it stands.
	Note string `json:"note,omitempty"`
	// Favorite puts the device in Favourites, above the folders.
	Favorite bool `json:"favorite,omitempty"`
	// Groups are names of LocalSettings.DeviceGroups.
	Groups []string `json:"groups,omitempty"`
}

// Bounds of the device marks (LocalSettings.DeviceMarks, DeviceGroups) and
// of the folders' names. The texts are counted in bytes, 16 for each
// character the app's field takes: what a person sees as one character is up
// to a dozen bytes in Hindi and more in an emoji.
const (
	MaxDeviceMarks     = 1024
	MaxDeviceGroups    = 64
	MaxDeviceLabel     = 64 * 16
	MaxDeviceNote      = 500 * 16
	MaxDeviceGroupName = 32 * 16
	MaxFolderName      = 64 * 16
	maxDeviceName      = 255
)

// validDeviceMarks checks the device marks and groups.
func (l *LocalSettings) validDeviceMarks() []error {
	var errs []error
	if len(l.DeviceGroups) > MaxDeviceGroups {
		errs = append(errs, fmt.Errorf("device_groups: at most %d", MaxDeviceGroups))
	}
	groups := map[string]bool{}
	for i, g := range l.DeviceGroups {
		if strings.TrimSpace(g) == "" || len(g) > MaxDeviceGroupName || groups[g] {
			errs = append(errs, fmt.Errorf("device_groups[%d]: invalid or repeated group %q", i, g))
		}
		groups[g] = true
	}
	if len(l.DeviceMarks) > MaxDeviceMarks {
		errs = append(errs, fmt.Errorf("device_marks: at most %d", MaxDeviceMarks))
	}
	for name, m := range l.DeviceMarks {
		if strings.TrimSpace(name) == "" || len(name) > maxDeviceName {
			errs = append(errs, fmt.Errorf("device_marks: invalid device name %q", name))
			continue
		}
		if len(m.Label) > MaxDeviceLabel || len(m.Note) > MaxDeviceNote || len(m.Groups) > MaxDeviceGroups {
			errs = append(errs, fmt.Errorf("device_marks[%q]: too long", name))
		}
		for _, g := range m.Groups {
			if !groups[g] {
				errs = append(errs, fmt.Errorf("device_marks[%q]: group %q is not in device_groups", name, g))
			}
		}
	}
	return errs
}

// Clone returns settings that share no map or slice with l: a caller may
// change its copy (or decode JSON over it, which writes into the maps it
// finds) without touching the settings it was copied from.
func (l LocalSettings) Clone() LocalSettings {
	l.Rules = slices.Clone(l.Rules)
	l.RuleSets = maps.Clone(l.RuleSets)
	l.RuleSetRoutes = maps.Clone(l.RuleSetRoutes)
	l.RuleSetGroups = maps.Clone(l.RuleSetGroups)
	l.RouteCountries = maps.Clone(l.RouteCountries)
	l.RouteGroups = slices.Clone(l.RouteGroups)
	for i := range l.RouteGroups {
		l.RouteGroups[i].Routes = slices.Clone(l.RouteGroups[i].Routes)
	}
	l.OwnRuleSets = slices.Clone(l.OwnRuleSets)
	for i := range l.OwnRuleSets {
		l.OwnRuleSets[i].Domains = slices.Clone(l.OwnRuleSets[i].Domains)
		l.OwnRuleSets[i].IPs = slices.Clone(l.OwnRuleSets[i].IPs)
		l.OwnRuleSets[i].Apps = slices.Clone(l.OwnRuleSets[i].Apps)
	}
	l.ExtraRoutes = slices.Clone(l.ExtraRoutes)
	l.Subscriptions = slices.Clone(l.Subscriptions)
	l.RouteOrder = slices.Clone(l.RouteOrder)
	l.Folders = slices.Clone(l.Folders)
	l.TrustedWiFi = slices.Clone(l.TrustedWiFi)
	for i := range l.Folders {
		l.Folders[i].Devices = slices.Clone(l.Folders[i].Devices)
	}
	l.DeviceGroups = slices.Clone(l.DeviceGroups)
	if l.DeviceMarks != nil {
		marks := make(map[string]DeviceMark, len(l.DeviceMarks))
		for name, m := range l.DeviceMarks {
			m.Groups = slices.Clone(m.Groups)
			marks[name] = m
		}
		l.DeviceMarks = marks
	}
	if l.Network != nil {
		network := *l.Network
		l.Network = &network
	}
	if l.ServerReports != nil {
		on := *l.ServerReports
		l.ServerReports = &on
	}
	return l
}

// StatsOn reports whether usage statistics may go to ProAnima Hub: only
// after the person was asked and agreed (statistics are off by default).
func (l LocalSettings) StatsOn() bool {
	return l.StatisticsAsked != "" && l.StatisticsEnabled
}

// UnmarshalJSON reads the settings, the statistics answer of a core or an
// app up to 0.7 too (no_stats, stats_asked; ProAnima Brand rule set-keys
// moved it to statistics.*). The day of that answer is not known: it counts
// as given on the day it is read, and the next save keeps it so.
func (l *LocalSettings) UnmarshalJSON(b []byte) error {
	type plain LocalSettings
	var v struct {
		plain
		NoStats    *bool `json:"no_stats"`
		StatsAsked *bool `json:"stats_asked"`
	}
	// Decoded over what l holds, as encoding/json does: a partial document
	// (PUT /v1/settings) changes only the fields it names.
	v.plain = plain(*l)
	if err := json.Unmarshal(b, &v); err != nil {
		return err
	}
	*l = LocalSettings(v.plain)
	if v.StatsAsked == nil {
		return nil
	}
	// The old keys count only in a document without the new ones.
	var current struct {
		Enabled *bool   `json:"statistics.enabled"`
		Asked   *string `json:"statistics.asked"`
	}
	if json.Unmarshal(b, &current) != nil || current.Enabled != nil || current.Asked != nil {
		return nil
	}
	if !*v.StatsAsked {
		l.StatisticsAsked, l.StatisticsEnabled = "", false
		return nil
	}
	if l.StatisticsAsked == "" {
		l.StatisticsAsked = time.Now().UTC().Format(time.DateOnly)
	}
	l.StatisticsEnabled = v.NoStats == nil || !*v.NoStats
	return nil
}

// ServerReportsOn reports whether route reports may go to the relay (the
// setting is on unless it was turned off).
func (l LocalSettings) ServerReportsOn() bool {
	return l.ServerReports == nil || *l.ServerReports
}

// NetworkKind is the effective kind for a device enrolled or not.
func (l *LocalSettings) NetworkKind(enrolled bool) string {
	if l.Network != nil && l.Network.Kind != "" {
		if l.Network.Kind == NetworkRelay && !enrolled {
			return NetworkNone
		}
		return l.Network.Kind
	}
	if enrolled {
		return NetworkRelay
	}
	return NetworkNone
}

// Effective is the config the device runs: the relay's (with the user's
// choice of private network), or one built locally when there is no relay.
func Effective(server *ServerConfig, local LocalSettings, deviceName string) *ServerConfig {
	var eff ServerConfig
	if server != nil {
		eff = *server
	} else {
		eff = ServerConfig{
			Schema: SchemaV1, Revision: "local", Device: Device{ID: "local", Name: deviceName},
			Probe: Probe{Targets: append([]string(nil), DefaultProbeTargets...)}, DNS: DefaultDNS, Local: true,
		}
	}
	switch local.NetworkKind(server != nil) {
	case NetworkRelay:
	case NetworkHeadscale:
		eff.Mesh = Mesh{ControlURL: local.Network.ControlURL, BaseDomain: local.Network.BaseDomain}
		eff.Local = eff.Local || server == nil
	case NetworkTailscale:
		eff.Mesh = Mesh{ControlURL: TailscaleControlURL}
	default:
		eff.Mesh = Mesh{}
		eff.Local = true
	}
	// The user's own sets, in their order, ahead of the relay's (a new
	// slice: the relay's is never changed). Rules are matched in this order
	// after the user's single rules, so for the same domain a single rule
	// wins over an own set, and an own set over a relay's.
	sets := make([]RuleSet, 0, len(local.OwnRuleSets)+len(eff.RuleSets))
	for _, s := range local.OwnRuleSets {
		sets = append(sets, s.RuleSet())
	}
	eff.RuleSets = append(sets, eff.RuleSets...)
	return &eff
}

// ApplyOrder puts ids in the order the user chose; ids it does not name
// keep their own order after them, and names of gone routes are dropped.
func ApplyOrder(ids, order []string) []string {
	present := make(map[string]bool, len(ids))
	for _, id := range ids {
		present[id] = true
	}
	out := make([]string, 0, len(ids))
	used := make(map[string]bool, len(ids))
	for _, id := range order {
		if present[id] && !used[id] {
			out = append(out, id)
			used[id] = true
		}
	}
	for _, id := range ids {
		if !used[id] {
			out = append(out, id)
		}
	}
	return out
}

// ExtraRoute is a user-added route: a share link, or an outbound found in
// another app's config.
type ExtraRoute struct {
	ID    string `json:"id"`
	Label string `json:"label"`
	// Link is the share link (or WireGuard .conf) the route was added as.
	// For a route with an Outbound it is written from that outbound: it is
	// what "share" gives out and what a version before Outbound reads.
	Link string `json:"link"`
	// Outbound is set for a route imported from a config (sing-box or Xray
	// JSON, Clash YAML): the sing-box outbound, without a tag, as
	// links.Sanitize left it. It wins over Link, which can say less.
	Outbound json.RawMessage `json:"outbound,omitempty"`
	Source   string          `json:"source,omitempty"`
	// Services keeps the route out of the failover ladder: it carries only
	// what rules send to it (LocalRule.Route, RuleSetRoutes). That is what
	// a bought proxy is for: an address Google accepts, paid for by the
	// gigabyte, which must not end up carrying everything when the VPN's
	// own routes fail.
	Services bool `json:"services,omitempty"`
	// Direct: a Services route's server is reached straight from this
	// device. By default it is reached through the VPN: a plain proxy
	// speaks in the clear (its password, the names of the sites), and the
	// way to it from here may be blocked.
	Direct bool `json:"direct,omitempty"`
	// UDP is what a probe of a SOCKS5 proxy said about UDP through it (UDPYes,
	// UDPNo), "" while nothing is known. Only a proxy found to carry none is
	// TCP-only (TCPOnly); one not known yet (stored by a version before the
	// probe, or not reachable when it was asked) is given UDP as before.
	UDP string `json:"udp,omitempty"`
}

// What is known about UDP through a SOCKS5 proxy (ExtraRoute.UDP).
const (
	UDPYes = "yes"
	UDPNo  = "no"
)

// TCPOnly reports whether the route, with this outbound, cannot carry UDP
// (links.TCPOnly): the VPN then refuses an application's UDP at once while
// the route is in use, and the route is kept out of the private network's
// ways out.
func (r ExtraRoute) TCPOnly(outbound map[string]any) bool {
	return links.TCPOnly(outbound, r.UDP == UDPNo)
}

// Route is the route's outbound: the stored one, checked again (the file
// and the API are not trusted to hold only what Sanitize lets through), or
// the link's.
func (r ExtraRoute) Route() (*links.Route, error) {
	if len(r.Outbound) == 0 {
		return links.Parse(r.Link)
	}
	var raw map[string]any
	if err := json.Unmarshal(r.Outbound, &raw); err != nil {
		return nil, fmt.Errorf("outbound: %w", err)
	}
	ob, err := links.Sanitize(raw)
	if err != nil {
		return nil, err
	}
	return &links.Route{Label: r.Label, Outbound: ob}, nil
}

// MaxExtraRoutes is how many own routes (manual and from subscriptions
// together) the settings hold.
const MaxExtraRoutes = 32

// Subscription is a URL with share links, refreshed with the config.
type Subscription struct {
	URL       string `json:"url"`
	UpdatedAt int64  `json:"updated_at,omitempty"`
	Error     string `json:"error,omitempty"`
	SubscriptionUsage
}

// SubscriptionUsage is what a provider says of a subscription in its
// "subscription-userinfo" header: the traffic used (bytes up and down), the
// plan's total and when it ends (Unix time). Zero is "not said"; a fetch
// that says nothing of it clears it.
type SubscriptionUsage struct {
	Upload   int64 `json:"upload,omitempty"`
	Download int64 `json:"download,omitempty"`
	Total    int64 `json:"total,omitempty"`
	Expire   int64 `json:"expire,omitempty"`
}

var extraIDPattern = regexp.MustCompile(`^[us]-[0-9a-f]{10}$`)

// LadderIDs is the full failover ladder: the server's routes, then the
// user's own, in the order the user gave them (the groups', or RouteOrder).
// The VPN runs on ActiveLadder, which a selected group narrows or reorders.
func (l *LocalSettings) LadderIDs(server *ServerConfig) []string {
	return l.orderedLadder(server)
}

// RuleRoute is the route a rule names, or "" for none.
func (r LocalRule) RuleRoute() string {
	if r.Action != ActionProxy {
		return ""
	}
	return r.Route
}

// SetRoute is the route the user gave a rule set, or "" for none.
func (l *LocalSettings) SetRoute(s RuleSet) string {
	if s.Action != ActionProxy {
		return ""
	}
	return l.RuleSetRoutes[s.ID]
}

// ForgetRoute takes a route that is being removed out of everything that
// names it: rules and rule sets go back to the VPN's own route.
func (l *LocalSettings) ForgetRoute(id string) {
	if l.PinnedRoute == id {
		l.PinnedRoute = ""
	}
	rules := make([]LocalRule, len(l.Rules))
	copy(rules, l.Rules)
	for i := range rules {
		if rules[i].Route == id {
			rules[i].Route = ""
		}
	}
	l.Rules = rules
	if len(l.RuleSetRoutes) > 0 {
		routes := make(map[string]string, len(l.RuleSetRoutes))
		for set, route := range l.RuleSetRoutes {
			if route != id {
				routes[set] = route
			}
		}
		l.RuleSetRoutes = routes
	}
	l.forgetRouteInGroups(id)
	if _, ok := l.RouteCountries[id]; ok {
		l.RouteCountries = maps.Clone(l.RouteCountries)
		delete(l.RouteCountries, id)
	}
}

// DefaultLocalSettings is the state of a freshly enrolled device.
func DefaultLocalSettings() LocalSettings {
	return LocalSettings{RuleSets: map[string]bool{}, KillSwitch: true, AutoConnect: true, MeshAlways: true}
}

// ValidSSID reports whether name can be a Wi-Fi network's name as the
// system reports it: 1 to 32 bytes of UTF-8 without control characters, or
// "hex:" and the 1 to 32 bytes of a name that is not text (wifi.SSIDFromBytes).
func ValidSSID(name string) bool {
	if digits, ok := strings.CutPrefix(name, "hex:"); ok {
		if len(digits) < 2 || len(digits) > 64 || len(digits)%2 != 0 {
			return false
		}
		return !strings.ContainsFunc(digits, func(r rune) bool { return !(r >= '0' && r <= '9' || r >= 'a' && r <= 'f') })
	}
	if name == "" || len(name) > 32 || !utf8.ValidString(name) {
		return false
	}
	for _, r := range name {
		if unicode.IsControl(r) {
			return false
		}
	}
	return true
}

// Validate checks local settings against the server config they apply to.
func (l *LocalSettings) Validate(server *ServerConfig) error {
	var errs []error
	switch l.UpdateChannel {
	case "", "stable", "beta":
	default:
		errs = append(errs, fmt.Errorf("update_channel: %q is not stable or beta", l.UpdateChannel))
	}
	for i, r := range l.Rules {
		if !r.Action.valid() {
			errs = append(errs, fmt.Errorf("rules[%d]: invalid action %q", i, r.Action))
		}
		// Whether the route exists is not checked: a route that has gone (a
		// subscription dropped it, the relay renamed it) must not make the
		// stored settings invalid, and with them the whole VPN.
		if r.Route != "" && (r.Action != ActionProxy || !idPattern.MatchString(r.Route)) {
			errs = append(errs, fmt.Errorf("rules[%d]: a route (%q) goes with the proxy action only", i, r.Route))
		}
		switch r.Kind {
		case KindDomain:
			if !validDomain(r.Value) {
				errs = append(errs, fmt.Errorf("rules[%d]: invalid domain %q", i, r.Value))
			}
		case KindIP:
			if _, err := parsePrefixOrAddr(r.Value); err != nil {
				errs = append(errs, fmt.Errorf("rules[%d]: invalid IP or CIDR %q", i, r.Value))
			}
		case KindApp:
			if !validAppName(r.Value) {
				errs = append(errs, fmt.Errorf("rules[%d]: invalid app name %q", i, r.Value))
			}
		default:
			errs = append(errs, fmt.Errorf("rules[%d]: invalid kind %q", i, r.Kind))
		}
	}
	if len(l.RuleSetRoutes) > 64+MaxOwnRuleSets {
		errs = append(errs, fmt.Errorf("rule_set_routes: at most %d", 64+MaxOwnRuleSets))
	}
	for set, route := range l.RuleSetRoutes {
		if !(idPattern.MatchString(set) || IsOwnRuleSetID(set)) || !idPattern.MatchString(route) {
			errs = append(errs, fmt.Errorf("rule_set_routes: invalid entry %q: %q", set, route))
		}
	}
	errs = append(errs, validateOwnRuleSets(l.OwnRuleSets)...)
	errs = append(errs, l.validateGroups()...)
	if len(l.TrustedWiFi) > MaxTrustedWiFi {
		errs = append(errs, fmt.Errorf("trusted_wifi: at most %d", MaxTrustedWiFi))
	}
	for i, name := range l.TrustedWiFi {
		if !ValidSSID(name) {
			errs = append(errs, fmt.Errorf("trusted_wifi[%d]: not a Wi-Fi network name", i))
		}
	}
	seen := map[string]bool{}
	for _, r := range server.Routes {
		seen[r.ID] = true
	}
	if len(l.ExtraRoutes) > MaxExtraRoutes {
		errs = append(errs, fmt.Errorf("extra_routes: at most %d", MaxExtraRoutes))
	}
	for i, r := range l.ExtraRoutes {
		if !extraIDPattern.MatchString(r.ID) || seen[r.ID] {
			errs = append(errs, fmt.Errorf("extra_routes[%d]: invalid or duplicate id %q", i, r.ID))
		}
		seen[r.ID] = true
		if _, err := r.Route(); err != nil {
			errs = append(errs, fmt.Errorf("extra_routes[%d]: %w", i, err))
		}
		if r.UDP != "" && r.UDP != UDPYes && r.UDP != UDPNo {
			errs = append(errs, fmt.Errorf("extra_routes[%d]: udp %q is not yes or no", i, r.UDP))
		}
	}
	if len(l.RouteOrder) > 64 {
		errs = append(errs, errors.New("route_order: at most 64"))
	}
	if n := l.Network; n != nil {
		switch n.Kind {
		case NetworkRelay, NetworkTailscale, NetworkNone, "":
		case NetworkHeadscale:
			if u, err := url.Parse(n.ControlURL); err != nil || u.Scheme != "https" || u.Host == "" {
				errs = append(errs, fmt.Errorf("network.control_url %q is not an https URL", n.ControlURL))
			}
		default:
			errs = append(errs, fmt.Errorf("network.kind %q is unknown", n.Kind))
		}
		if n.BaseDomain != "" && !validDomain(n.BaseDomain) {
			errs = append(errs, fmt.Errorf("network.base_domain %q is invalid", n.BaseDomain))
		}
	}
	switch l.FolderSource {
	case "", "relay", "local":
	default:
		errs = append(errs, fmt.Errorf("folder_source %q is not relay or local", l.FolderSource))
	}
	if len(l.Folders) > 64 {
		errs = append(errs, errors.New("folders: at most 64"))
	}
	for i, f := range l.Folders {
		if strings.TrimSpace(f.Name) == "" || len(f.Name) > MaxFolderName || len(f.Devices) > 512 {
			errs = append(errs, fmt.Errorf("folders[%d]: invalid folder %q", i, f.Name))
		}
	}
	errs = append(errs, l.validDeviceMarks()...)
	for i, sub := range l.Subscriptions {
		if u, err := url.Parse(sub.URL); err != nil || u.Scheme != "https" || u.Host == "" {
			errs = append(errs, fmt.Errorf("subscriptions[%d]: %q is not an https URL", i, sub.URL))
		}
	}
	if l.PinnedRoute != "" {
		found := seen[l.PinnedRoute]
		for _, r := range server.Routes {
			found = found || r.ID == l.PinnedRoute
		}
		for _, r := range l.ExtraRoutes {
			// A route kept for chosen services is not in the ladder.
			found = found && !(r.ID == l.PinnedRoute && r.Services)
		}
		if !found {
			errs = append(errs, fmt.Errorf("pinned_route %q is not in the route ladder", l.PinnedRoute))
		}
	}
	return errors.Join(errs...)
}

// RuleSetEnabled applies the user's choice over the server default.
func (l *LocalSettings) RuleSetEnabled(s RuleSet) bool {
	if v, ok := l.RuleSets[s.ID]; ok {
		return v
	}
	return s.DefaultEnabled
}

func parsePrefixOrAddr(v string) (netip.Prefix, error) {
	if strings.Contains(v, "/") {
		return netip.ParsePrefix(v)
	}
	a, err := netip.ParseAddr(v)
	if err != nil {
		return netip.Prefix{}, err
	}
	return netip.PrefixFrom(a, a.BitLen()), nil
}

// NormalizePrefix renders an IP or CIDR as a CIDR string.
func NormalizePrefix(v string) (string, error) {
	p, err := parsePrefixOrAddr(v)
	if err != nil {
		return "", err
	}
	return p.Masked().String(), nil
}

var domainLabel = regexp.MustCompile(`^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$`)

func validDomain(d string) bool {
	if len(d) == 0 || len(d) > 253 || strings.HasSuffix(d, ".") {
		return false
	}
	labels := strings.Split(strings.ToLower(d), ".")
	if len(labels) < 2 {
		return false
	}
	for _, l := range labels {
		if !domainLabel.MatchString(l) {
			return false
		}
	}
	return true
}

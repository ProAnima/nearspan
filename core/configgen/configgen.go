// Package configgen turns the server contract and the device's local
// settings into one sing-box configuration (docs/architecture.md, "The core
// and config generation").
//
// Rule order: DNS hijack → mesh addresses → the user's own rules → enabled
// rule sets (own, then the relay's) → private networks direct → the active
// route ("proxy"). A set's domains and addresses are one rule, its apps
// another, with the same action.
// The user's rules come first so they always win over server rule sets; mesh
// comes before them so a user rule can never cut the device off its mesh.
//
// A "proxy" rule or rule set may name a route of its own (a bought proxy
// for Google, say): that traffic goes to the route's outbound rather than
// to the "proxy" selector, and never falls back to another route. Routes
// kept for that only (contract.ExtraRoute.Services) are not in the selector.
//
// A plain proxy (HTTP, SOCKS) is a route like any other, in the ladder or
// kept for chosen services. What sets it apart is UDP: an HTTP proxy carries
// none, a SOCKS5 proxy only where its server allows it (a probe tells,
// contract.ExtraRoute.UDP). A route that carries none says so in its
// outbound ("http", or "network": "tcp"), and sing-box then refuses an
// application's UDP at once while that route is the one in use: the "proxy"
// selector reports the network of the route it is on, so the refusal comes
// and goes with every switch of route, with no rule to change (see
// engine/udp_test.go for what sing-box does in each case).
package configgen

import (
	"encoding/json"
	"errors"
	"fmt"
	"path/filepath"
	"regexp"
	"slices"
	"strings"

	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/links"
)

// publicDNSType is internal/publicdns.Type (named here so that building a
// config does not link sing-box in; a test holds the two together).
const publicDNSType = "public-only"

// systemDNSType is internal/systemdns.Type, named here for the same reason.
const systemDNSType = "system-first"

// Platform selects platform-specific parts of the configuration.
type Platform string

const (
	Windows Platform = "windows"
	Android Platform = "android"
	// IOS and MacOS run the core in a Network Extension (a packet tunnel
	// provider), which, like Android's VpnService, gives one tunnel for
	// everything (docs/apple.md). They differ in memory: iOS kills a packet
	// tunnel that grows past about 50 MB.
	IOS   Platform = "ios"
	MacOS Platform = "macos"
	// Linux runs the core as a system service (systemd), as Windows does:
	// a tunnel interface of its own, the private network on an interface of
	// its own, and a kill switch of its own (docs/linux.md).
	Linux Platform = "linux"
)

// supported reports whether Build and BuildMesh know the platform.
func supported(p Platform) bool { return p == Windows || p == Android || IsApple(p) || p == Linux }

// IsDesktop reports the computers whose core is a system service that
// outlives the app: Windows and Linux. The service keeps the user's intent
// across restarts, owns the kill switch and installs updates itself.
func IsDesktop(p Platform) bool { return p == Windows || p == Linux }

// IsApple reports iOS and macOS, whose packet tunnels behave alike.
func IsApple(p Platform) bool { return p == IOS || p == MacOS }

// Tags used across the generated configuration and by the engine.
const (
	TagProxy     = "proxy"
	TagDirect    = "direct"
	TagMesh      = "mesh"
	TagTun       = "tun-in"
	TagDNSRemote = "dns-remote"
	TagDNSDirect = "dns-direct"
	// TagDNSOwn resolves the servers of own routes that open with an HTTP
	// request: dns-direct's answers, minus the ones that lead to the local
	// network (internal/publicdns).
	TagDNSOwn  = "dns-own"
	TagDNSMesh = "dns-mesh"
	// TagDNSSystem asks the machine's own DNS first and dns-direct when that
	// does not help (internal/systemdns): a server install's (Input.SystemDNS).
	TagDNSSystem = "dns-system"
	// TagMeshPath carries the private network's own traffic (sign-in, relay,
	// peer packets): direct when the server is reachable, otherwise through
	// whichever of our routes works.
	TagMeshPath = "mesh-path"
)

// MeshAdapter names the private network's own adapter on the systems that
// have one.
const MeshAdapter = "nearspan-mesh"

// MeshPrefixes are the Headscale address ranges.
var MeshPrefixes = []string{"100.64.0.0/10", "fd7a:115c:a1e0::/48"}

// TunAddress is the VPN adapter's own address. Deliberately not sing-box's
// usual 172.19.0.1 / 172.18.0.1: other clients next to us (Throne, Hiddify)
// use those, and Windows refuses a second adapter with the same address.
var TunAddress = []string{"172.29.214.1/30", "fdfe:dcba:2914::1/126"}

// meshOn reports whether this VPN config carries a private network: on
// Android and Apple (MeshInVPN) when the device has one.
func meshOn(in Input) bool { return MeshInVPN(in.Platform) && in.Server.Mesh.ControlURL != "" }

// MeshInVPN reports whether the VPN config carries the private network.
// Android allows one VpnService, and Apple one packet tunnel, so the mesh
// lives inside it. On Windows and Linux the
// mesh runs in its own engine (BuildMesh) and is never restarted when the VPN
// connects or disconnects: stopping Tailscale while routes change can hang
// in winipcfg, and sessions over it should not drop on a VPN toggle anyway.
func MeshInVPN(p Platform) bool { return p == Android || IsApple(p) }

// Input is everything the generator needs.
type Input struct {
	Server   *contract.ServerConfig
	Local    contract.LocalSettings
	Platform Platform
	// StateDir holds the Tailscale node state (keys); must be private.
	StateDir string
	// MeshAuthKey is only set for the first start after enrollment.
	MeshAuthKey string
	// LogPath is a file path on Windows and Linux; empty logs to stderr.
	LogPath  string
	LogLevel string
	// SystemDNS: names are the machine's own DNS's to answer, before the
	// config's direct one (BuildMesh only; a server install). A server may
	// stand where that one is out of reach, or know its private network's
	// server by a name of its own. Anywhere else the machine's DNS may be
	// held by another VPN or the kill switch.
	SystemDNS bool
	// TunSlot picks the VPN adapter (0 or 1). On Windows a restart brings
	// the new engine up on the other one before the old one stops; Linux
	// uses slot 0 only.
	TunSlot int
	// StartRoute is the route new connections use until the failover
	// controller has checked them all (the one that worked last).
	StartRoute string
	// Mode is the quick mode of this session (ModeRules by default).
	Mode Mode
}

// Mode is how the VPN routes traffic for one session, chosen on the home
// screen; it is not stored, and the next session starts with the rules.
type Mode string

const (
	// ModeRules: the user's rules and rule sets decide (the default).
	ModeRules Mode = ""
	// ModeGlobal: everything through the VPN; rules and sets are set aside.
	// The local network and the private network stay as they are.
	ModeGlobal Mode = "global"
	// ModeDirect: everything goes straight out, but the private network,
	// which stays reachable (the VPN's interface keeps carrying it).
	ModeDirect Mode = "direct"
)

// Valid reports whether m is one of the modes.
func (m Mode) Valid() bool { return m == ModeRules || m == ModeGlobal || m == ModeDirect }

// Build renders the sing-box configuration as JSON.
func Build(in Input) ([]byte, error) {
	if in.Server == nil {
		return nil, errors.New("configgen: server config is required")
	}
	if err := in.Server.Validate(); err != nil {
		return nil, err
	}
	if err := in.Local.Validate(in.Server); err != nil {
		return nil, err
	}
	if !supported(in.Platform) {
		return nil, fmt.Errorf("configgen: unsupported platform %q", in.Platform)
	}
	if in.StateDir == "" {
		return nil, errors.New("configgen: state directory is required")
	}

	cfg := object{
		"log":      buildLog(in),
		"dns":      buildDNS(in),
		"inbounds": []any{buildTun(in)},
		"route":    nil,
	}
	if meshOn(in) {
		cfg["endpoints"] = []any{buildMesh(in)}
	}
	outbounds, err := buildOutbounds(in)
	if err != nil {
		return nil, err
	}
	cfg["outbounds"] = outbounds
	route, err := buildRoute(in)
	if err != nil {
		return nil, err
	}
	cfg["route"] = route
	if in.Platform == IOS {
		cfg["services"] = iosServices()
	}
	return json.MarshalIndent(cfg, "", "  ")
}

// iosServices keep the iOS packet tunnel under the memory the system allows
// it (about 50 MB, then it kills the extension and the VPN with it):
// sing-box's oom-killer closes connections before that, and inside a
// Network Extension it takes that limit by itself (docs/apple.md). Not on
// macOS, which has no such limit: the core there is built for GOOS ios as
// well (gomobile), so the killer would take the iOS limit there too.
func iosServices() []any {
	return []any{object{"type": "oom-killer", "tag": "oom-killer"}}
}

type object = map[string]any

func buildLog(in Input) object {
	level := in.LogLevel
	if level == "" {
		level = "info"
	}
	log := object{"level": level, "timestamp": true}
	if in.LogPath != "" {
		log["output"] = in.LogPath
	}
	return log
}

func buildOutbounds(in Input) ([]any, error) {
	ids := in.Local.LadderIDs(in.Server)
	if len(ids) == 0 {
		return nil, errors.New("configgen: no routes: add a server first")
	}
	def := ids[0]
	if in.Local.PinnedRoute != "" {
		def = in.Local.PinnedRoute
	} else if slices.Contains(ids, in.StartRoute) {
		def = in.StartRoute
	}
	out := []any{object{
		"type": "selector",
		"tag":  TagProxy,
		// direct is never chosen by the failover ladder: only when every
		// route is down and the kill switch is off (the service's fail-open).
		"outbounds": append(append([]string(nil), ids...), TagDirect),
		"default":   def,
		// Switching routes must not cut running RDP sessions or downloads.
		"interrupt_exist_connections": false,
	}}
	out = append(out, groupSelectors(in)...)
	routes, err := routeOutbounds(in, true)
	if err != nil {
		return nil, err
	}
	out = append(out, routes...)
	if meshOn(in) {
		out = append(out, meshPath(in, routes))
	}
	return out, nil
}

// GroupTag is the tag of the selector a group of routes gets when a rule or
// a rule set sends traffic to it.
func GroupTag(groupID string) string { return "group-" + groupID }

// IsGroupTag reports whether tag is a group's selector (GroupTag).
func IsGroupTag(tag string) bool { return strings.HasPrefix(tag, "group-g-") }

// groupSelectors are the selectors of the groups rules send traffic to:
// each holds the group's ladder (contract.LocalSettings.GroupLadder), and a
// failover controller of its own moves it between them while the VPN runs.
// The members are sorted, the group's own routes first, so that a new order
// inside a group (which the controller takes as it runs) builds the same
// selector and restarts nothing.
func groupSelectors(in Input) []any {
	var out []any
	for _, id := range in.Local.UsedGroups() {
		ladder := in.Local.GroupLadder(in.Server, id)
		g := in.Local.Group(id)
		var own, rest []string
		for _, r := range ladder {
			if slices.Contains(g.Routes, r) {
				own = append(own, r)
			} else {
				rest = append(rest, r)
			}
		}
		if len(own) == 0 {
			// Nothing of the group is left: its rules go with the VPN.
			continue
		}
		slices.Sort(own)
		slices.Sort(rest)
		out = append(out, object{
			"type":                        "selector",
			"tag":                         GroupTag(id),
			"outbounds":                   append(own, rest...),
			"default":                     own[0],
			"interrupt_exist_connections": false,
		})
	}
	return out
}

// groupTargets are the groups that have a selector (groupSelectors).
func groupTargets(in Input) map[string]bool {
	out := map[string]bool{}
	for _, s := range groupSelectors(in) {
		tag := s.(object)["tag"].(string)
		out[strings.TrimPrefix(tag, "group-")] = true
	}
	return out
}

// meshPath picks how the private network reaches its server: urltest
// keeps whichever way answers the control server (any HTTP answer counts).
//
// Our routes come first and direct last. Until its first round of checks
// urltest uses the first way, and the relay (DERP) connects right then:
// some networks let TCP to the server through but stall or throttle its
// TLS (a Russian home ISP: the handshake took ten seconds or never ended),
// and a relay connection stuck that way left the devices "online" with no
// traffic between them. Tunnel routes (AmneziaWG, WireGuard) follow the
// others, as they need a handshake of their own before carrying anything.
// The tolerance keeps a working route rather than flipping to a direct path
// that measured a little faster once.
//
// A route that carries TCP only (a plain proxy) is left out: the private
// network's packets between devices are UDP, and such a route in front
// would take the sign-in and the relay away from a route that carries
// both, or from the direct path - through a proxy paid for by the gigabyte.
func meshPath(in Input, routes []any) object {
	kind := map[string]string{}
	noUDP := map[string]bool{}
	for _, r := range routes {
		if ob, ok := r.(object); ok {
			tag := fmt.Sprint(ob["tag"])
			kind[tag], noUDP[tag] = fmt.Sprint(ob["type"]), tcpOnly(ob)
		}
	}
	var first, tunnels []string
	for _, id := range in.Local.LadderIDs(in.Server) {
		switch k := kind[id]; {
		case noUDP[id]:
		case k == "amneziawg" || k == "wireguard":
			tunnels = append(tunnels, id)
		default:
			first = append(first, id)
		}
	}
	return object{
		"type":                        "urltest",
		"tag":                         TagMeshPath,
		"outbounds":                   append(append(first, tunnels...), TagDirect),
		"url":                         strings.TrimRight(in.Server.Mesh.ControlURL, "/") + "/key?v=88",
		"interval":                    "1m",
		"tolerance":                   300,
		"interrupt_exist_connections": false,
	}
}

// routeOutbounds are the server's routes, the user's own, and direct.
// services adds the routes kept for chosen services, which only a config
// with rules has a use for. Such a route is reached through the VPN's own
// route ("detour") unless the user said otherwise or it is on this computer
// or the local network; the VPN's server then resolves its name too.
func routeOutbounds(in Input, services bool) ([]any, error) {
	var out []any
	for _, r := range in.Server.Routes {
		var ob object
		if err := json.Unmarshal(r.Outbound, &ob); err != nil {
			return nil, fmt.Errorf("configgen: route %s: %w", r.ID, err)
		}
		ob["tag"] = r.ID
		if _, ok := ob["domain_resolver"]; !ok {
			ob["domain_resolver"] = in.resolver()
		}
		out = append(out, ob)
	}
	for _, r := range in.Local.ExtraRoutes {
		parsed, err := r.Route()
		if err != nil {
			return nil, fmt.Errorf("configgen: route %s: %w", r.ID, err)
		}
		ob := object{}
		for k, v := range parsed.Outbound {
			ob[k] = v
		}
		ob["tag"] = r.ID
		ob["domain_resolver"] = in.resolver()
		if links.HTTPLike(parsed.Outbound) != "" {
			ob["domain_resolver"] = TagDNSOwn
		}
		// A SOCKS proxy found to carry no UDP is told to carry TCP only, so
		// sing-box refuses UDP for it at once, as it does for an HTTP proxy.
		if parsed.Protocol() == "socks" {
			delete(ob, "network")
			if r.TCPOnly(parsed.Outbound) {
				ob["network"] = "tcp"
			}
		}
		if r.Services {
			if !services {
				continue
			}
			if ThroughVPN(r, parsed.Outbound) {
				ob["detour"] = TagProxy
				delete(ob, "domain_resolver")
			}
		}
		out = append(out, ob)
	}
	out = append(out, object{"type": "direct", "tag": TagDirect})
	return out, nil
}

// ThroughVPN reports whether a route kept for chosen services is reached
// through the VPN's own route rather than straight from this device.
func ThroughVPN(r contract.ExtraRoute, outbound map[string]any) bool {
	return r.Services && !r.Direct && !links.LocalServer(outbound)
}

// tcpOnly reports whether an outbound of this config carries no UDP: an
// HTTP proxy, or a route limited to TCP (routeOutbounds limits a SOCKS
// proxy found to carry no UDP).
func tcpOnly(ob object) bool {
	return ob["type"] == "http" || ob["network"] == "tcp"
}

// routeTargets are the routes a rule may name: every outbound of this
// config that is a route. The value says whether the route carries TCP only.
func routeTargets(in Input) map[string]bool {
	targets := map[string]bool{}
	for _, r := range in.Server.Routes {
		var ob object
		if json.Unmarshal(r.Outbound, &ob) == nil {
			targets[r.ID] = tcpOnly(ob)
		}
	}
	for _, r := range in.Local.ExtraRoutes {
		if parsed, err := r.Route(); err == nil {
			targets[r.ID] = r.TCPOnly(parsed.Outbound)
		}
	}
	return targets
}

// toRoute appends the rules that send match to route. A route that carries
// TCP only (an HTTP proxy, a SOCKS proxy whose server was found to carry no
// UDP) has UDP refused by a rule of its own, ahead of the route's: a
// browser's QUIC falls back to TCP right away instead of waiting for
// packets that go nowhere.
func toRoute(rules []any, match object, route string, noUDP bool) []any {
	if noUDP {
		udp := object{"network": "udp", "action": "reject"}
		for k, v := range match {
			udp[k] = v
		}
		rules = append(rules, udp)
	}
	match["outbound"] = route
	return append(rules, match)
}

// TunStack picks the tun's TCP/IP stack. Android needs gvisor: the system
// stack hands TCP to a socket of our own app, and the app is excluded from
// its VPN (addDisallowedApplication), so the replies went out the real
// network and every TCP connection into the tunnel (RDP too) hung, while UDP
// (gvisor in "mixed") worked. iOS and macOS take gvisor too: a Network
// Extension's own sockets stay outside its tunnel in the same way.
func TunStack(p Platform) string {
	if p == Android || IsApple(p) {
		return "gvisor"
	}
	return "mixed"
}

// TunName names the VPN adapter of a slot on Windows and Linux (the kill
// switch lets its traffic through). Two, so a restart on Windows can overlap
// the old engine.
func TunName(slot int) string {
	if slot == 1 {
		return "nearspan-tun2"
	}
	return "nearspan-tun"
}

// tunAddress is the adapter's own address in a slot (the two must differ
// while both run).
func tunAddress(in Input) []string {
	if in.Platform == Windows && in.TunSlot == 1 {
		return []string{"172.29.214.5/30", "fdfe:dcba:2914::5/126"}
	}
	return TunAddress
}

func buildTun(in Input) object {
	tun := object{
		"type":         "tun",
		"tag":          TagTun,
		"address":      tunAddress(in),
		"auto_route":   true,
		"strict_route": in.Local.KillSwitch,
		"stack":        TunStack(in.Platform),
	}
	if IsDesktop(in.Platform) {
		tun["interface_name"] = TunName(in.TunSlot)
		// On Windows and Linux the mesh has its own system interface (needed
		// for inbound RDP and SSH); keep its ranges out of the VPN tunnel.
		tun["route_exclude_address"] = MeshPrefixes
	}
	if ex := ExcludedPackages(in); len(ex) > 0 {
		tun["exclude_package"] = ex
	}
	return tun
}

// ExcludedPackages are the Android apps left out of the VPN interface
// itself (VpnService's disallowed applications): the apps of the user's
// "direct" app rules and of enabled "direct" rule sets. A route rule is not
// enough there: Android tells an app inside a VPN that its network is a VPN
// whatever route its traffic takes, and some apps refuse to work then.
//
// The list is in the order the rules apply, and the app takes the first
// entry that names a package: a package name, or a prefix ending in "*"
// ("com.example.*", every package under com.example), with "!" in front
// for an app that stays in the VPN (a "through the VPN" or "block" rule or
// set ahead of a "direct" one). Nothing is left out without a direct entry.
func ExcludedPackages(in Input) []string {
	// Everything through the VPN: no app is left out either.
	if in.Platform != Android || in.Mode == ModeGlobal {
		return nil
	}
	var out []string
	seen := map[string]bool{}
	lastDirect := -1
	add := func(app string, a contract.Action) {
		// A name the list format would misread is not a package name; a
		// Windows program never names an Android app.
		spec := strings.TrimSuffix(app, "*")
		if contract.IsExeName(app) || strings.ContainsAny(spec, ",!* ") || seen[app] {
			return
		}
		seen[app] = true
		if a == contract.ActionDirect {
			out = append(out, app)
			lastDirect = len(out) - 1
		} else {
			out = append(out, "!"+app)
		}
	}
	for _, r := range in.Local.Rules {
		if r.Kind == contract.KindApp && !strings.HasSuffix(r.Value, "*") {
			add(r.Value, r.Action)
		}
	}
	for _, s := range in.Server.RuleSets {
		if in.Local.RuleSetEnabled(s) {
			for _, app := range s.Apps {
				add(app, s.Action)
			}
		}
	}
	// Entries after the last direct one keep nothing in that is not in.
	return out[:lastDirect+1]
}

// appRules are the rules that match a set's apps on this platform: its
// programs on Windows (process_name), its packages on Android (package_name,
// and package_name_regex for "com.example.*"). sing-box needs every field of
// a rule to match, so the names and the prefixes are a rule each.
func appRules(p Platform, apps []string) []object {
	var names, prefixes []string
	for _, app := range apps {
		exe := contract.IsExeName(app)
		switch {
		case p == Windows && exe:
			names = append(names, app)
		case p == Android && !exe:
			if prefix, ok := strings.CutSuffix(app, ".*"); ok {
				prefixes = append(prefixes, "^"+regexp.QuoteMeta(prefix)+`\.`)
			} else {
				names = append(names, app)
			}
		}
	}
	var out []object
	if len(names) > 0 {
		key := "package_name"
		if p == Windows {
			key = "process_name"
		}
		out = append(out, object{key: names})
	}
	if len(prefixes) > 0 {
		out = append(out, object{"package_name_regex": prefixes})
	}
	return out
}

func buildMesh(in Input) object {
	mesh := object{
		"type":            "tailscale",
		"tag":             TagMesh,
		"state_directory": in.StateDir,
		// sing-box defaults to "Taildrop" relative to the working folder:
		// "/" (read-only) on Android, C:\Windows\System32 for the service.
		"taildrop_directory": filepath.Join(in.StateDir, "taildrop"),
		"control_url":        in.Server.Mesh.ControlURL,
		"hostname":           in.Server.Device.Name,
		// Spike finding: next to another VPN the system resolver may be
		// unreachable; resolve the control plane through our direct DNS.
		"domain_resolver": in.resolver(),
		"detour":          TagMeshPath,
	}
	if in.MeshAuthKey != "" {
		mesh["auth_key"] = in.MeshAuthKey
	}
	if IsDesktop(in.Platform) {
		mesh["system_interface"] = true
		mesh["system_interface_name"] = MeshAdapter
	}
	return mesh
}

// resolver is the DNS server that finds the private network's server and the
// servers of the routes.
func (in Input) resolver() string {
	if in.SystemDNS {
		return TagDNSSystem
	}
	return TagDNSDirect
}

// ownDNS is the resolver routeOutbounds gives own routes that open with an
// HTTP request (dns-own), when any route needs it. Every config that carries
// those outbounds must carry it: sing-box refuses an outbound whose resolver
// is not there, and with it the whole config.
func ownDNS(in Input) (object, bool) {
	for _, r := range in.Local.ExtraRoutes {
		if parsed, err := r.Route(); err == nil && links.HTTPLike(parsed.Outbound) != "" {
			return object{"type": publicDNSType, "tag": TagDNSOwn, "upstream": in.resolver()}, true
		}
	}
	return nil, false
}

func buildDNS(in Input) object {
	servers := []any{
		object{"type": "https", "tag": TagDNSRemote, "server": in.Server.DNS.Remote, "detour": TagProxy},
		object{"type": "https", "tag": TagDNSDirect, "server": in.Server.DNS.Direct},
	}
	if own, ok := ownDNS(in); ok {
		servers = append(servers, own)
	}
	var rules []any
	if base := in.Server.Mesh.BaseDomain; base != "" && meshOn(in) {
		servers = append(servers, object{"type": "tailscale", "tag": TagDNSMesh, "endpoint": TagMesh, "accept_search_domain": true})
		rules = append(rules, object{"domain_suffix": []string{base}, "server": TagDNSMesh})
	}
	var direct, block, proxy []string
	if in.Mode == ModeRules {
		direct, block, proxy = domainsByAction(in)
	}
	if len(block) > 0 {
		rules = append(rules, object{"domain_suffix": block, "action": "reject"})
	}
	if len(proxy) > 0 && len(direct) > 0 {
		// Ahead of the direct ones: www.example.com sent through the VPN
		// must not be resolved directly because all of example.com is.
		rules = append(rules, object{"domain_suffix": proxy, "server": TagDNSRemote})
	}
	if len(direct) > 0 {
		// Direct traffic must also resolve directly, so a bank sees a local
		// answer and no query leaves through the tunnel for it.
		rules = append(rules, object{"domain_suffix": direct, "server": TagDNSDirect})
	}
	final := TagDNSRemote
	if in.Mode == ModeDirect {
		// Nothing goes through the VPN: names resolve where they are used.
		final = TagDNSDirect
	}
	dns := object{
		"servers": servers,
		"final":   final,
		// Apps get IPv4 addresses only. The tunnel has an IPv6 address, so
		// with AAAA answers browsers connect over IPv6, and a route whose
		// server has no IPv6 of its own fails every such connection: a VLESS
		// server without IPv6 left Chrome with no internet (54 of its 56
		// connections were IPv6). Nearly every site answers over IPv4 too.
		"strategy": "ipv4_only",
	}
	if len(rules) > 0 {
		dns["rules"] = rules
	}
	return dns
}

// domainsByAction collects the domains that resolve directly, are blocked
// or go through the VPN, respecting precedence: a user rule overrides the
// same domain in a set.
func domainsByAction(in Input) (direct, block, proxy []string) {
	decided := map[string]contract.Action{}
	var order []string
	add := func(domain string, a contract.Action) {
		d := strings.ToLower(domain)
		if _, ok := decided[d]; ok {
			return
		}
		decided[d] = a
		order = append(order, d)
	}
	for _, r := range in.Local.Rules {
		if r.Kind == contract.KindDomain {
			add(r.Value, r.Action)
		}
	}
	for _, s := range in.Server.RuleSets {
		if in.Local.RuleSetEnabled(s) {
			for _, d := range s.DomainSuffixes {
				add(d, s.Action)
			}
		}
	}
	for _, d := range order {
		switch decided[d] {
		case contract.ActionDirect:
			direct = append(direct, d)
		case contract.ActionBlock:
			block = append(block, d)
		case contract.ActionProxy:
			proxy = append(proxy, d)
		}
	}
	return direct, block, proxy
}

func buildRoute(in Input) (object, error) {
	rules := []any{
		object{"action": "sniff"},
		object{"protocol": "dns", "action": "hijack-dns"},
	}
	if meshOn(in) {
		rules = append(rules, object{"ip_cidr": MeshPrefixes, "outbound": TagMesh})
	}
	targets := routeTargets(in)
	groups := groupTargets(in)
	// The quick modes set the rules and the sets aside for the session.
	local, sets := in.Local.Rules, in.Server.RuleSets
	if in.Mode != ModeRules {
		local, sets = nil, nil
	}
	for i, r := range local {
		match := object{}
		switch r.Kind {
		case contract.KindDomain:
			match["domain_suffix"] = []string{strings.ToLower(r.Value)}
		case contract.KindIP:
			p, err := contract.NormalizePrefix(r.Value)
			if err != nil {
				return nil, fmt.Errorf("configgen: rules[%d]: %w", i, err)
			}
			match["ip_cidr"] = []string{p}
		case contract.KindApp:
			switch in.Platform {
			case Windows:
				match["process_name"] = []string{r.Value}
			case Android:
				match["package_name"] = []string{r.Value}
			default:
				// Apple tells a packet tunnel nothing about the app behind a
				// connection: an app rule matches nothing there. Linux has no
				// .exe names and no packages: a rule written for Windows or
				// Android matches nothing either (docs/linux.md).
				continue
			}
		}
		if noUDP, ok := targets[r.RuleRoute()]; ok {
			rules = toRoute(rules, match, r.Route, noUDP)
			continue
		}
		if g := r.RuleGroup(); groups[g] {
			match["outbound"] = GroupTag(g)
			rules = append(rules, match)
			continue
		}
		rules = append(rules, withAction(match, r.Action))
	}
	for _, s := range sets {
		if !in.Local.RuleSetEnabled(s) {
			continue
		}
		var matches []object
		if len(s.DomainSuffixes) > 0 || len(s.IPCIDRs) > 0 {
			match := object{}
			if len(s.DomainSuffixes) > 0 {
				match["domain_suffix"] = s.DomainSuffixes
			}
			if len(s.IPCIDRs) > 0 {
				match["ip_cidr"] = s.IPCIDRs
			}
			matches = append(matches, match)
		}
		// A set's apps take its action like single app rules: on Android a
		// "direct" app is also left out of the VPN (ExcludedPackages).
		matches = append(matches, appRules(in.Platform, s.Apps)...)
		for _, match := range matches {
			if route := in.Local.SetRoute(s); route != "" {
				if noUDP, ok := targets[route]; ok {
					rules = toRoute(rules, match, route, noUDP)
					continue
				}
			}
			if g := in.Local.SetGroup(s); groups[g] {
				match["outbound"] = GroupTag(g)
				rules = append(rules, match)
				continue
			}
			rules = append(rules, withAction(match, s.Action))
		}
	}
	rules = append(rules, object{"ip_is_private": true, "outbound": TagDirect})

	final := TagProxy
	if in.Mode == ModeDirect {
		final = TagDirect
	}
	route := object{
		"rules":                   rules,
		"final":                   final,
		"auto_detect_interface":   true,
		"default_domain_resolver": TagDNSDirect,
	}
	if IsDesktop(in.Platform) {
		// App rules (Windows) and the Activity tab need the program
		// behind each connection.
		route["find_process"] = true
	}
	return route, nil
}

func withAction(match object, a contract.Action) object {
	switch a {
	case contract.ActionDirect:
		match["outbound"] = TagDirect
	case contract.ActionProxy:
		match["outbound"] = TagProxy
	case contract.ActionBlock:
		match["action"] = "reject"
	}
	return match
}

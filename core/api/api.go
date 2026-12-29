// Package api is the local control API the Flutter UI talks to: JSON over
// HTTP on 127.0.0.1 with a bearer token in every request (sec-net-listen).
// The port and the token are in an access file (package access): a core run
// by one person writes <state>/api.json, readable by its owner only; the
// Windows service gives every signed-in user a file and a token of their
// own, %ProgramData%\Nearspan\access\<SID>.json, and so knows who calls.
// It never accepts arbitrary commands; every endpoint maps to one Service
// operation.
//
// Every caller may use what the app's ordinary controls do. What changes
// the computer beyond the VPN or gives out a secret is for administrators
// of the computer only (403, code "admin_required", for others; marked
// [admin] below): Remote Desktop, a route's or a subscription's link, the
// private network (PUT /v1/network, "network" in PUT /v1/settings, an
// imported config) and enrolment codes for other devices. A core run by
// one person (Android, Apple, `nearspan-core run`) has one caller, who may
// do everything (sec-auth-object).
//
//	GET    /v1/status
//	POST   /v1/connect
//	POST   /v1/disconnect
//	GET    /v1/settings          own routes come without their links (see /v1/routes/share); a proxy
//	                             comes with the fields of its form, never its password. "install_id" is
//	                             the install's random number (none: no field), "previous_install_ids" the
//	                             ones replaced because the statistics were turned off, the latest first,
//	                             until this caller closes them; neither is a setting: not saved, not taken
//	PUT    /v1/settings          own routes and subscriptions are not changed here; a change of
//	                             "network" is [admin]; answers as GET, so turning the statistics off
//	                             answers with the number just replaced
//	POST   /v1/install-id/close  {"id": "..."}: this caller has read the message about a previous number
//	PUT    /v1/routes/pin        {"route": "vless-ingress"}
//	DELETE /v1/routes/pin
//	GET    /v1/traffic?since=N
//	POST   /v1/network-changed
//	POST   /v1/import            {"config": {...}, "mesh_auth_key": "..."}  [admin]
//	GET    /v1/devices
//	POST   /v1/devices/ping      {"ip": "100.64.0.1"}
//	GET    /v1/rdp[?user=PC\name]            checklist, incl. whether that account may sign in
//	POST   /v1/rdp/allow[?user=PC\name]      one-click setup: RDP+NLA, service, mesh-only firewall, ping, account [admin]
//	POST   /v1/rdp/disallow | /v1/rdp/close-builtin                                                          [admin]
//	GET    /v1/enrollment
//	POST   /v1/enroll            {"server": "relay.example.com", "code": "7KQ4-PX2M", "via": ["203.0.113.7:443"], "name": ""}
//	                             server and code are required; via (the link's ingress addresses) and name are optional
//	POST   /v1/config/refresh
//	POST   /v1/enroll-codes      {"code", "expires_at", and from newer panels "display", "server", "link"}  [admin]
//	POST   /v1/routes/custom      {"input": "vless://... | a config (sing-box, Xray, Clash) | https://subscription"}
//	                              or {"proxy": {"type": "socks5|http|https", "host", "port", "username",
//	                              "password", "name", "services"}}: a proxy by its fields
//	POST   /v1/routes/known       {"input": "..."}: {"kind": "routes|subscription|", "known": true}, what
//	                              the text holds and whether it is all stored; nothing is added or kept
//	PUT    /v1/mode               {"mode": "rules|global|direct"}: the quick mode of this session (not stored)
//	PUT    /v1/wifi               {"ssid": "Home", "security": "open|secured|", "lockdown": false}: the Wi-Fi
//	                              network the device is on ("" none; Android); 409 wifi_own_source where the
//	                              core reads it itself (Windows)
//	POST   /v1/routes/speedtest   {"results": [{"id", "latency_ms", "error", "method": "vpn|request|tcp"}]}:
//	                              every route of the ladder measured, also with the VPN off; nothing changes;
//	                              one test at a time (a second request gets its result), up to 6 s per 8 routes
//	PUT    /v1/routes/custom/{id}        {"services": true, "direct": false}: what the route is for
//	PUT    /v1/routes/custom/{id}/proxy  the same "proxy" fields: edit a proxy (an empty password keeps it)
//	DELETE /v1/routes/custom/{id}
//	POST   /v1/routes/exit        {"id": "u-..."}: where the route's traffic comes out
//	POST   /v1/routes/share       {"id": "u-..."} or {"subscription": "https://..."}: the link and its QR code [admin]
//	POST   /v1/subscriptions/remove  {"url": "..."}
//	POST   /v1/subscriptions/refresh
//	POST   /v1/relay/leave       forget the relay (own routes and network stay)
//	POST   /v1/leave             forget the relay and a private network of the person's own, with this
//	                             device's node in each; "still_listed": the relay was not told and
//	                             still lists this device  [admin]
//	POST   /v1/machine/confirm   a server held down as a copy of another machine (status "machine_copied")
//	                             is that machine after all  [admin]
//	PUT    /v1/network           {"kind": "headscale", "control_url": "https://...", "auth_key": "..."}  [admin]
//	GET    /v1/rule-sets         the user's own rule sets with their entries (the status lists them without)
//	POST   /v1/rule-sets         {"name", "action", "domains": [...], "ips": [...]}: a new own set
//	POST   /v1/rule-sets/copy    {"id": "<relay set id>"}: an own set made of a relay's set
//	POST   /v1/rule-sets/import  {"sets": [{"file": "name", "set": {nearspan.rule-set/v1}}], "dry_run": false}:
//	                             sets the app read from files; added, updated and rejected (with reasons) per file
//	GET    /v1/rule-sets/{id}    one own set with its entries
//	PUT    /v1/rule-sets/{id}    {"name", "action", "domains", "ips"}: change an own set
//	DELETE /v1/rule-sets/{id}
//	GET    /v1/update            the updater's state (ProAnima Hub)
//	POST   /v1/update/check      check now
//	POST   /v1/update/install    {"pid": 123, "show": true}: install the verified release
//	GET    /v1/debug/stacks      goroutine stacks for diagnosing a hang
//	GET    /v1/debug/log[?lines=400]  last lines of the core and sing-box logs
//	GET    /v1/crash-reports     crashes of the core not asked about yet: {"reports": [{id, time}]}
//	GET    /v1/crash-reports/{id}  one report with its raw text: {id, time, text}
//	DELETE /v1/crash-reports/{id}  sent, or the person did not want it sent
//	GET    /v1/data              a copy of the person's data: nearspan.data/v1 (service.DataExport), with the
//	                             links and passwords of the own routes  [admin]
//	POST   /v1/data/erase        delete the person's data, as on a fresh install  [admin]
//
// A server install (status "server_mode", docs/server.md) refuses every change
// about a VPN - turning it or the kill switch on, its routes, rules, mode and
// settings - and to add devices: 409, code "server_mode". A copy of a
// server refuses to act in the original's name: 409, "machine_copied".
//
// Errors are {"error": message, "code": machine_code}; the UI translates the code.
package api

import (
	"context"
	"encoding/json"
	"errors"
	"io"
	"log"
	"net/http"
	"net/netip"
	"runtime"
	"strconv"
	"strings"
	"time"

	"github.com/ProAnima/nearspan/core/access"
	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/crashreport"
	"github.com/ProAnima/nearspan/core/engine"
	"github.com/ProAnima/nearspan/core/failover"
	"github.com/ProAnima/nearspan/core/panel"
	"github.com/ProAnima/nearspan/core/rdp"
	"github.com/ProAnima/nearspan/core/service"
	"github.com/ProAnima/nearspan/core/traffic"
	"github.com/ProAnima/nearspan/core/update"
	"github.com/ProAnima/nearspan/core/wifi"
)

// Core is the part of service.Service the API needs.
type Core interface {
	Status() service.Status
	Start(ctx context.Context) error
	Stop() error
	Settings() contract.LocalSettings
	InstallIDs(caller string) (id string, previous []string)
	ClosePreviousInstallID(caller, id string)
	UpdateSettings(ctx context.Context, next contract.LocalSettings) error
	Pin(ctx context.Context, routeID string) error
	SelectGroup(ctx context.Context, groupID string) error
	GroupByCountry(ctx context.Context) error
	Traffic(since uint64) ([]traffic.Record, []failover.Event)
	NetworkChanged()
	ImportServerConfig(data []byte, meshAuthKey string) error
	Mesh() service.MeshInfo
	Ping(ctx context.Context, ip string) (service.PathInfo, error)
	Logs(lines int) string
	FetchPeer(ctx context.Context, ip string) (service.PeerInfo, error)
	RDPStatus(ctx context.Context, user string) (rdp.Status, error)
	AllowRDP(ctx context.Context, user string) error
	DisallowRDP(ctx context.Context) error
	CloseBuiltinRDP(ctx context.Context) error
	Enrollment() service.EnrollmentInfo
	Enroll(ctx context.Context, req service.EnrollRequest) error
	RefreshConfig(ctx context.Context) (bool, error)
	IssueCode(ctx context.Context) (*panel.Code, error)
	AddRoutesReport(ctx context.Context, input string) (service.AddReport, error)
	InputKind(input string) (kind string, known bool)
	SpeedTest(ctx context.Context) ([]service.RouteSpeed, error)
	SetMode(ctx context.Context, mode configgen.Mode) error
	SetWiFi(r service.WiFiReport) error
	AddProxy(ctx context.Context, in service.ProxyInput) (service.AddReport, error)
	EditProxy(ctx context.Context, id string, in service.ProxyInput) error
	SetRouteUse(ctx context.Context, id string, services, direct bool) error
	RouteExit(ctx context.Context, id string) (engine.Exit, error)
	RemoveRoute(ctx context.Context, id string) error
	Share(routeID, subscriptionURL string) (service.ShareInfo, error)
	RemoveSubscription(ctx context.Context, url string) error
	RefreshSubscriptions(ctx context.Context) error
	SetNetwork(ctx context.Context, n contract.Network, authKey string) error
	OwnRuleSets() []contract.OwnRuleSet
	OwnRuleSet(id string) (contract.OwnRuleSet, error)
	CreateRuleSet(ctx context.Context, in contract.OwnRuleSet) (contract.OwnRuleSet, error)
	UpdateRuleSet(ctx context.Context, id string, in contract.OwnRuleSet) (contract.OwnRuleSet, error)
	DeleteRuleSet(ctx context.Context, id string) error
	CopyRuleSet(ctx context.Context, relayID string) (contract.OwnRuleSet, error)
	ImportRuleSets(ctx context.Context, items []service.RuleSetImport, dryRun bool) (service.ImportReport, error)
	LeaveRelay(ctx context.Context) error
	LeaveNetworks(ctx context.Context) (listed bool, err error)
	ConfirmMachine() error
	UpdateStatus() update.Status
	CheckUpdate()
	InstallUpdate(pid int, show bool) error
	CrashReports() []crashreport.Report
	CrashReport(id string) (crashreport.Report, error)
	RemoveCrashReport(id string) error
	ExportData() service.DataExport
	EraseData(ctx context.Context) error
}

const maxBody = 1 << 20

// Bodies of the rule set endpoints are larger: one set may hold 5000
// entries, an import up to 200 sets with 50000 entries in all.
const (
	maxSetBody    = 4 << 20
	maxImportBody = 32 << 20
)

// connectWait is how long POST /v1/connect waits for the start to finish
// before answering with the status (the start goes on).
var connectWait = 3 * time.Second

// Handler serves the API to the holder of one token, who may do everything
// (a core run by one person). An empty token accepts every request: tests
// only.
func Handler(core Core, token string) http.Handler {
	return HandlerFor(core, access.Single(token))
}

// HandlerFor serves the API to the callers auth knows: each request's token
// names its caller, and what is for administrators only is refused to
// others (see the package comment).
func HandlerFor(core Core, auth access.Authorizer) http.Handler {
	mux := http.NewServeMux()
	// admin lets only an administrator of the computer through: what
	// changes the computer beyond the VPN or gives out a secret. Such an
	// action of a user of the Windows service is written to the core log
	// with their name (sec-auth-object, sec-auth-admin).
	admin := func(next http.HandlerFunc) http.HandlerFunc {
		return func(w http.ResponseWriter, r *http.Request) {
			c := callerOf(r)
			if !c.Admin {
				log.Printf("api: %s refused to %s (not an administrator)", r.Pattern, c.Name)
				writeAdminRequired(w)
				return
			}
			if c.SID != "" {
				log.Printf("api: %s by %s", r.Pattern, c.Name)
			}
			next(w, r)
		}
	}
	mux.HandleFunc("GET /v1/status", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusOK, core.Status())
	})
	mux.HandleFunc("POST /v1/connect", func(w http.ResponseWriter, r *http.Request) {
		// The start goes on in the background past connectWait (a slow
		// adapter, a retry): the app gets an answer at once - the status
		// says "connecting" - and its button can turn the VPN off meanwhile,
		// instead of being stuck until the start ends.
		result := make(chan error, 1)
		go func() {
			ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
			defer cancel()
			result <- core.Start(ctx)
		}()
		var err error
		select {
		case err = <-result:
		case <-time.After(connectWait):
		}
		if err != nil {
			if errors.Is(err, service.ErrNoRoutes) {
				writeJSON(w, http.StatusConflict, map[string]string{"error": err.Error(), "code": "no_routes"})
				return
			}
			if !core.Status().CanConnect {
				writeError(w, http.StatusConflict, err)
				return
			}
			// Enrolled but the tunnel did not come up yet: the core keeps
			// retrying; the status says so (wanted, next_retry_at, last_error).
		}
		writeJSON(w, http.StatusOK, core.Status())
	})
	mux.HandleFunc("POST /v1/disconnect", func(w http.ResponseWriter, r *http.Request) {
		if err := core.Stop(); err != nil {
			writeError(w, http.StatusInternalServerError, err)
			return
		}
		writeJSON(w, http.StatusOK, core.Status())
	})
	// Everyone who reads the settings sees the install's number, on a shared
	// computer too: one number counts for all its users, it is random and
	// says nothing about them, and each may ask the studio to delete what was
	// sent under it. A previous one stays until each of them has closed it.
	writeSettings := func(w http.ResponseWriter, r *http.Request) {
		out := settingsView(core.Settings())
		out.InstallID, out.PreviousInstallIDs = core.InstallIDs(callerOf(r).SID)
		writeJSON(w, http.StatusOK, out)
	}
	mux.HandleFunc("GET /v1/settings", writeSettings)
	// The id comes in the body: an address may end up in a log.
	mux.HandleFunc("POST /v1/install-id/close", func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			ID string `json:"id"`
		}
		if !readJSON(w, r, &body) {
			return
		}
		core.ClosePreviousInstallID(callerOf(r).SID, body.ID)
		w.WriteHeader(http.StatusNoContent)
	})
	mux.HandleFunc("PUT /v1/settings", func(w http.ResponseWriter, r *http.Request) {
		// Overlay on the current settings: a field the caller does not send
		// (an older UI) keeps its value instead of being wiped.
		next := core.Settings()
		// A copy: decoding writes into the network next points to.
		var network *contract.Network
		if next.Network != nil {
			n := *next.Network
			network = &n
		}
		// Own routes and subscriptions change only through their own
		// endpoints, where every route is checked before it is stored:
		// whatever a caller sends for them here is dropped.
		// So do own rule sets (/v1/rule-sets).
		routes, subscriptions, sets := next.ExtraRoutes, next.Subscriptions, next.OwnRuleSets
		next.ExtraRoutes, next.Subscriptions, next.OwnRuleSets = nil, nil, nil
		// Lists of objects are decoded afresh: encoding/json decodes an array
		// into the elements already there without clearing them, so a rule
		// sent without "route" (the app leaves it out when empty) would keep
		// the route of the rule that was at its place before. A list the
		// caller does not send keeps its value.
		rules, folders, groups := next.Rules, next.Folders, next.RouteGroups
		next.Rules, next.Folders, next.RouteGroups = nil, nil, nil
		// The device marks too: decoding into the map they are in would
		// keep a mark the caller took away.
		marks, deviceGroups := next.DeviceMarks, next.DeviceGroups
		next.DeviceMarks, next.DeviceGroups = nil, nil
		if !readJSON(w, r, &next) {
			return
		}
		next.ExtraRoutes, next.Subscriptions, next.OwnRuleSets = routes, subscriptions, sets
		// The private network is the administrators' (as PUT /v1/network);
		// the app never sends it here, so the same value is fine.
		if c := callerOf(r); !c.Admin && !sameNetwork(network, next.Network) {
			log.Printf("api: %s refused to %s (the network; not an administrator)", r.Pattern, c.Name)
			writeAdminRequired(w)
			return
		}
		if next.Rules == nil {
			next.Rules = rules
		}
		if next.Folders == nil {
			next.Folders = folders
		}
		if next.RouteGroups == nil {
			next.RouteGroups = groups
		}
		if next.DeviceMarks == nil {
			next.DeviceMarks = marks
		}
		if next.DeviceGroups == nil {
			next.DeviceGroups = deviceGroups
		}
		for set, group := range next.RuleSetGroups {
			if group == "" {
				delete(next.RuleSetGroups, set)
			}
		}
		// Decoding only adds to a map: a set is taken off its route by
		// sending "" for it.
		for set, route := range next.RuleSetRoutes {
			if route == "" {
				delete(next.RuleSetRoutes, set)
			}
		}
		// Likewise "" takes the country the user gave a route away.
		for route, country := range next.RouteCountries {
			if country == "" {
				delete(next.RouteCountries, route)
			}
		}
		if err := core.UpdateSettings(r.Context(), next); err != nil {
			writeError(w, http.StatusBadRequest, err)
			return
		}
		writeSettings(w, r)
	})
	mux.HandleFunc("PUT /v1/routes/pin", func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Route string `json:"route"`
		}
		if !readJSON(w, r, &body) {
			return
		}
		if body.Route == "" {
			writeError(w, http.StatusBadRequest, errors.New("route is required"))
			return
		}
		if err := core.Pin(r.Context(), body.Route); err != nil {
			writeError(w, http.StatusBadRequest, err)
			return
		}
		writeJSON(w, http.StatusOK, core.Status())
	})
	// The group of routes the VPN keeps to; "" for the automatic choice
	// over all routes. A pin gives way to it.
	mux.HandleFunc("PUT /v1/routes/group", func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Group string `json:"group"`
		}
		if !readJSON(w, r, &body) {
			return
		}
		if err := core.SelectGroup(r.Context(), body.Group); err != nil {
			writeError(w, http.StatusBadRequest, err)
			return
		}
		writeJSON(w, http.StatusOK, core.Status())
	})
	// A group of each country among the routes; the user's own groups stay.
	mux.HandleFunc("POST /v1/routes/groups/by-country", func(w http.ResponseWriter, r *http.Request) {
		if err := core.GroupByCountry(r.Context()); err != nil {
			writeError(w, http.StatusBadRequest, err)
			return
		}
		writeJSON(w, http.StatusOK, core.Settings())
	})
	mux.HandleFunc("DELETE /v1/routes/pin", func(w http.ResponseWriter, r *http.Request) {
		if err := core.Pin(r.Context(), ""); err != nil {
			writeError(w, http.StatusBadRequest, err)
			return
		}
		writeJSON(w, http.StatusOK, core.Status())
	})
	mux.HandleFunc("GET /v1/traffic", func(w http.ResponseWriter, r *http.Request) {
		var since uint64
		if v := r.URL.Query().Get("since"); v != "" {
			n, err := strconv.ParseUint(v, 10, 64)
			if err != nil {
				writeError(w, http.StatusBadRequest, errors.New("since must be a number"))
				return
			}
			since = n
		}
		records, events := core.Traffic(since)
		if records == nil {
			records = []traffic.Record{}
		}
		if events == nil {
			events = []failover.Event{}
		}
		writeJSON(w, http.StatusOK, map[string]any{"connections": records, "events": events})
	})
	mux.HandleFunc("POST /v1/import", admin(func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Config      json.RawMessage `json:"config"`
			MeshAuthKey string          `json:"mesh_auth_key"`
		}
		if !readJSON(w, r, &body) {
			return
		}
		if err := core.ImportServerConfig(body.Config, body.MeshAuthKey); err != nil {
			writeError(w, http.StatusBadRequest, err)
			return
		}
		writeJSON(w, http.StatusOK, core.Status())
	}))
	mux.HandleFunc("GET /v1/devices", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusOK, core.Mesh())
	})
	// The private network: the relay's, an own Headscale, the official
	// Tailscale or none. auth_key is written to the core only, never read
	// back.
	// Forget the relay: its config, the device token and its network node;
	// the user's own routes and network stay.
	mux.HandleFunc("POST /v1/relay/leave", func(w http.ResponseWriter, r *http.Request) {
		if err := core.LeaveRelay(r.Context()); err != nil {
			writeError(w, http.StatusInternalServerError, err)
			return
		}
		writeJSON(w, http.StatusOK, core.Status())
	})
	mux.HandleFunc("POST /v1/leave", admin(func(w http.ResponseWriter, r *http.Request) {
		// Finished even if the caller goes: on a server it may have come
		// through the private network this takes down.
		listed, err := core.LeaveNetworks(context.WithoutCancel(r.Context()))
		if err != nil {
			writeError(w, http.StatusInternalServerError, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]bool{"still_listed": listed})
	}))
	mux.HandleFunc("POST /v1/machine/confirm", admin(func(w http.ResponseWriter, r *http.Request) {
		if err := core.ConfirmMachine(); err != nil {
			writeError(w, http.StatusInternalServerError, err)
			return
		}
		writeJSON(w, http.StatusOK, core.Status())
	}))
	mux.HandleFunc("PUT /v1/network", admin(func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Kind       string `json:"kind"`
			ControlURL string `json:"control_url"`
			BaseDomain string `json:"base_domain"`
			AuthKey    string `json:"auth_key"`
		}
		if !readJSON(w, r, &body) {
			return
		}
		n := contract.Network{Kind: body.Kind, ControlURL: body.ControlURL, BaseDomain: body.BaseDomain}
		if err := core.SetNetwork(r.Context(), n, body.AuthKey); err != nil {
			writeError(w, http.StatusBadRequest, err)
			return
		}
		writeJSON(w, http.StatusOK, core.Mesh())
	}))
	// How to reach a device of the private network over Remote Desktop
	// (asked from the device itself): 502 when it does not answer.
	mux.HandleFunc("GET /v1/devices/peer", func(w http.ResponseWriter, r *http.Request) {
		info, err := core.FetchPeer(r.Context(), r.URL.Query().Get("ip"))
		if err != nil {
			writeError(w, http.StatusBadGateway, err)
			return
		}
		writeJSON(w, http.StatusOK, info)
	})
	mux.HandleFunc("POST /v1/devices/ping", func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			IP string `json:"ip"`
		}
		if !readJSON(w, r, &body) {
			return
		}
		if _, err := netip.ParseAddr(body.IP); err != nil {
			writeError(w, http.StatusBadRequest, errors.New("ip must be an address"))
			return
		}
		info, err := core.Ping(r.Context(), body.IP)
		if err != nil {
			writeError(w, http.StatusConflict, err)
			return
		}
		writeJSON(w, http.StatusOK, info)
	})
	rdpStatus := func(w http.ResponseWriter, r *http.Request) {
		st, err := core.RDPStatus(r.Context(), r.URL.Query().Get("user"))
		if err != nil {
			writeError(w, http.StatusInternalServerError, err)
			return
		}
		writeJSON(w, http.StatusOK, st)
	}
	mux.HandleFunc("GET /v1/rdp", rdpStatus)
	// Allow takes the signed-in Windows account so it can sign in remotely:
	// POST /v1/rdp/allow?user=PC\name. All three are an administrator's,
	// also for the caller's own account: Allow turns Remote Desktop on for
	// the whole computer, opens the firewall to the private network and
	// adds the account to Remote Desktop Users, a right Windows gives by an
	// administrator's decision only.
	allow := func(ctx context.Context, r *http.Request) error { return core.AllowRDP(ctx, r.URL.Query().Get("user")) }
	for path, action := range map[string]func(context.Context, *http.Request) error{
		"POST /v1/rdp/allow":         allow,
		"POST /v1/rdp/disallow":      func(ctx context.Context, _ *http.Request) error { return core.DisallowRDP(ctx) },
		"POST /v1/rdp/close-builtin": func(ctx context.Context, _ *http.Request) error { return core.CloseBuiltinRDP(ctx) },
	} {
		mux.HandleFunc(path, admin(func(w http.ResponseWriter, r *http.Request) {
			ctx, cancel := context.WithTimeout(r.Context(), 30*time.Second)
			defer cancel()
			if err := action(ctx, r); err != nil {
				switch {
				case errors.Is(err, rdp.ErrUnsupported):
					writeJSON(w, http.StatusConflict, map[string]string{"error": err.Error(), "code": "unsupported"})
				case errors.Is(err, rdp.ErrNeedsAdmin):
					writeJSON(w, http.StatusForbidden, map[string]string{"error": err.Error(), "code": "needs_admin"})
				default:
					writeError(w, http.StatusInternalServerError, err)
				}
				return
			}
			rdpStatus(w, r)
		}))
	}
	mux.HandleFunc("GET /v1/enrollment", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusOK, core.Enrollment())
	})
	mux.HandleFunc("POST /v1/enroll", func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Server string   `json:"server"`
			Code   string   `json:"code"`
			Via    []string `json:"via"`
			Name   string   `json:"name"`
		}
		if !readJSON(w, r, &body) {
			return
		}
		req := service.EnrollRequest{Server: body.Server, Code: body.Code, Via: body.Via, Name: body.Name}
		// The enrollment finishes even if the app stops waiting: once the
		// panel has taken the code, giving up halfway would lose the device
		// it created and the code with it.
		ctx, cancel := context.WithTimeout(context.WithoutCancel(r.Context()), 90*time.Second)
		defer cancel()
		if err := core.Enroll(ctx, req); err != nil {
			writePanelError(w, err)
			return
		}
		writeJSON(w, http.StatusOK, core.Status())
	})
	mux.HandleFunc("POST /v1/config/refresh", func(w http.ResponseWriter, r *http.Request) {
		ctx, cancel := context.WithTimeout(r.Context(), 60*time.Second)
		defer cancel()
		changed, err := core.RefreshConfig(ctx)
		if err != nil {
			writePanelError(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]bool{"changed": changed})
	})
	// A code enrols another device on this device's relay: a secret.
	mux.HandleFunc("POST /v1/enroll-codes", admin(func(w http.ResponseWriter, r *http.Request) {
		ctx, cancel := context.WithTimeout(r.Context(), 30*time.Second)
		defer cancel()
		code, err := core.IssueCode(ctx)
		if err != nil {
			writePanelError(w, err)
			return
		}
		writeJSON(w, http.StatusOK, code)
	}))
	mux.HandleFunc("POST /v1/routes/custom", func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Input string `json:"input"`
			// Proxy is a plain proxy by its fields (the app's form): nothing
			// is read out of a URL, so its password may hold any characters.
			Proxy *service.ProxyInput `json:"proxy"`
		}
		if !readJSON(w, r, &body) {
			return
		}
		ctx, cancel := context.WithTimeout(r.Context(), 60*time.Second)
		defer cancel()
		var (
			report service.AddReport
			err    error
		)
		if body.Proxy != nil {
			report, err = core.AddProxy(ctx, *body.Proxy)
		} else {
			report, err = core.AddRoutesReport(ctx, body.Input)
		}
		if err != nil {
			writeRoutesError(w, err)
			return
		}
		ids := report.ServiceIDs
		if ids == nil {
			ids = []string{}
		}
		writeJSON(w, http.StatusOK, map[string]any{
			"added": report.Added, "services": report.Services, "service_ids": ids, "status": core.Status(),
		})
	})
	mux.HandleFunc("PUT /v1/mode", func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Mode string `json:"mode"`
		}
		if !readJSON(w, r, &body) {
			return
		}
		mode := configgen.Mode(body.Mode)
		if body.Mode == "rules" {
			mode = configgen.ModeRules
		}
		if body.Mode == "" || !mode.Valid() {
			writeJSON(w, http.StatusBadRequest, map[string]string{"error": "unknown mode", "code": "unknown_mode"})
			return
		}
		ctx, cancel := context.WithTimeout(r.Context(), 60*time.Second)
		defer cancel()
		if err := core.SetMode(ctx, mode); err != nil {
			writeError(w, http.StatusInternalServerError, err)
			return
		}
		writeJSON(w, http.StatusOK, core.Status())
	})
	mux.HandleFunc("PUT /v1/wifi", func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			SSID     string `json:"ssid"`
			Security string `json:"security"`
			Lockdown bool   `json:"lockdown"`
		}
		if !readJSON(w, r, &body) {
			return
		}
		err := core.SetWiFi(service.WiFiReport{SSID: body.SSID, Security: wifi.ParseSecurity(body.Security), Lockdown: body.Lockdown})
		if errors.Is(err, service.ErrWiFiOwnSource) {
			writeJSON(w, http.StatusConflict, map[string]string{"error": err.Error(), "code": "wifi_own_source"})
			return
		}
		w.WriteHeader(http.StatusNoContent)
	})
	mux.HandleFunc("POST /v1/routes/speedtest", func(w http.ResponseWriter, r *http.Request) {
		// The test bounds itself by the number of routes (SpeedDeadline);
		// a second request while one runs gets the same result.
		results, err := core.SpeedTest(r.Context())
		if errors.Is(err, service.ErrNoRoutes) {
			writeJSON(w, http.StatusConflict, map[string]string{"error": err.Error(), "code": "no_routes"})
			return
		}
		if err != nil {
			writeError(w, http.StatusInternalServerError, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"results": results})
	})
	mux.HandleFunc("POST /v1/routes/known", func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Input string `json:"input"`
		}
		if !readJSON(w, r, &body) {
			return
		}
		kind, known := core.InputKind(body.Input)
		writeJSON(w, http.StatusOK, map[string]any{"kind": kind, "known": known})
	})
	// A proxy's own fields: name, type, address, port, login, password. The
	// route keeps its id and everything that names it.
	mux.HandleFunc("PUT /v1/routes/custom/{id}/proxy", func(w http.ResponseWriter, r *http.Request) {
		var body service.ProxyInput
		if !readJSON(w, r, &body) {
			return
		}
		ctx, cancel := context.WithTimeout(r.Context(), 60*time.Second)
		defer cancel()
		if err := core.EditProxy(ctx, r.PathValue("id"), body); err != nil {
			switch {
			case errors.Is(err, service.ErrRouteNotFound):
				writeJSON(w, http.StatusNotFound, map[string]string{"error": err.Error(), "code": "route_not_found"})
			case errors.Is(err, service.ErrNotProxy):
				writeJSON(w, http.StatusBadRequest, map[string]string{"error": err.Error(), "code": "not_proxy"})
			default:
				writeRoutesError(w, err)
			}
			return
		}
		writeJSON(w, http.StatusOK, core.Status())
	})
	// What an own route is for: every site (the failover ladder) or chosen
	// services only, and how such a route is reached.
	mux.HandleFunc("PUT /v1/routes/custom/{id}", func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Services bool `json:"services"`
			Direct   bool `json:"direct"`
		}
		if !readJSON(w, r, &body) {
			return
		}
		if err := core.SetRouteUse(r.Context(), r.PathValue("id"), body.Services, body.Direct); err != nil {
			code := ""
			if errors.Is(err, service.ErrLastRoute) {
				code = "last_route"
			}
			writeJSON(w, http.StatusBadRequest, map[string]string{"error": err.Error(), "code": code})
			return
		}
		writeJSON(w, http.StatusOK, core.Status())
	})
	// Where traffic through a route comes out ("" for the VPN's own route).
	mux.HandleFunc("POST /v1/routes/exit", func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			ID string `json:"id"`
		}
		if !readJSON(w, r, &body) {
			return
		}
		exit, err := core.RouteExit(r.Context(), body.ID)
		if err != nil {
			code := "exit_failed"
			if errors.Is(err, service.ErrVPNOff) {
				code = "vpn_off"
			}
			writeJSON(w, http.StatusBadGateway, map[string]string{"error": err.Error(), "code": code})
			return
		}
		writeJSON(w, http.StatusOK, exit)
	})
	// The link holds the server's secret: it is given out only when the
	// user asks to share (POST, so it never lands in a URL or a log).
	mux.HandleFunc("POST /v1/routes/share", admin(func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			ID           string `json:"id"`
			Subscription string `json:"subscription"`
		}
		if !readJSON(w, r, &body) {
			return
		}
		info, err := core.Share(body.ID, body.Subscription)
		if err != nil {
			writeError(w, http.StatusNotFound, err)
			return
		}
		writeJSON(w, http.StatusOK, info)
	}))
	mux.HandleFunc("DELETE /v1/routes/custom/{id}", func(w http.ResponseWriter, r *http.Request) {
		if err := core.RemoveRoute(r.Context(), r.PathValue("id")); err != nil {
			writeError(w, http.StatusNotFound, err)
			return
		}
		writeJSON(w, http.StatusOK, core.Status())
	})
	mux.HandleFunc("POST /v1/subscriptions/remove", func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			URL string `json:"url"`
		}
		if !readJSON(w, r, &body) {
			return
		}
		if err := core.RemoveSubscription(r.Context(), body.URL); err != nil {
			writeError(w, http.StatusNotFound, err)
			return
		}
		writeJSON(w, http.StatusOK, core.Status())
	})
	mux.HandleFunc("POST /v1/subscriptions/refresh", func(w http.ResponseWriter, r *http.Request) {
		ctx, cancel := context.WithTimeout(r.Context(), 90*time.Second)
		defer cancel()
		if err := core.RefreshSubscriptions(ctx); err != nil {
			writeError(w, http.StatusBadGateway, err)
			return
		}
		writeJSON(w, http.StatusOK, core.Status())
	})
	// The user's own rule sets. Their switch and route are settings
	// (rule_sets, rule_set_routes), like a relay's set's.
	mux.HandleFunc("GET /v1/rule-sets", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusOK, map[string]any{"rule_sets": core.OwnRuleSets()})
	})
	mux.HandleFunc("GET /v1/rule-sets/{id}", func(w http.ResponseWriter, r *http.Request) {
		set, err := core.OwnRuleSet(r.PathValue("id"))
		if err != nil {
			writeSetError(w, err)
			return
		}
		writeJSON(w, http.StatusOK, set)
	})
	setDone := func(w http.ResponseWriter, set contract.OwnRuleSet, err error) {
		if err != nil {
			writeSetError(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"rule_set": set, "status": core.Status()})
	}
	mux.HandleFunc("POST /v1/rule-sets", func(w http.ResponseWriter, r *http.Request) {
		var body setBody
		if !readJSONLimit(w, r, &body, maxSetBody) {
			return
		}
		set, err := core.CreateRuleSet(r.Context(), body.set())
		setDone(w, set, err)
	})
	mux.HandleFunc("PUT /v1/rule-sets/{id}", func(w http.ResponseWriter, r *http.Request) {
		var body setBody
		if !readJSONLimit(w, r, &body, maxSetBody) {
			return
		}
		set, err := core.UpdateRuleSet(r.Context(), r.PathValue("id"), body.set())
		setDone(w, set, err)
	})
	mux.HandleFunc("DELETE /v1/rule-sets/{id}", func(w http.ResponseWriter, r *http.Request) {
		if err := core.DeleteRuleSet(r.Context(), r.PathValue("id")); err != nil {
			writeSetError(w, err)
			return
		}
		writeJSON(w, http.StatusOK, core.Status())
	})
	mux.HandleFunc("POST /v1/rule-sets/copy", func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			ID string `json:"id"`
		}
		if !readJSON(w, r, &body) {
			return
		}
		set, err := core.CopyRuleSet(r.Context(), body.ID)
		setDone(w, set, err)
	})
	mux.HandleFunc("POST /v1/rule-sets/import", func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Sets   []service.RuleSetImport `json:"sets"`
			DryRun bool                    `json:"dry_run"`
		}
		if !readJSONLimit(w, r, &body, maxImportBody) {
			return
		}
		if len(body.Sets) > 2*contract.MaxOwnRuleSets {
			writeJSON(w, http.StatusBadRequest, map[string]string{"error": "too many files", "code": contract.CodeSetLimit})
			return
		}
		report, err := core.ImportRuleSets(r.Context(), body.Sets, body.DryRun)
		if err != nil {
			writeSetError(w, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{
			"added": report.Added, "updated": report.Updated, "rejected": report.Rejected, "status": core.Status(),
		})
	})
	// Goroutine stacks: lets a hang be diagnosed without administrator rights
	// (the core log is readable by SYSTEM and Administrators only).
	// The last lines of the core and sing-box logs (Diagnostics screen).
	// Updates through ProAnima Hub: the state, "check now", "install".
	mux.HandleFunc("GET /v1/update", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusOK, core.UpdateStatus())
	})
	mux.HandleFunc("POST /v1/update/check", func(w http.ResponseWriter, r *http.Request) {
		core.CheckUpdate()
		writeJSON(w, http.StatusAccepted, core.UpdateStatus())
	})
	mux.HandleFunc("POST /v1/update/install", func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			PID  int  `json:"pid"`
			Show bool `json:"show"`
		}
		if !readJSON(w, r, &body) {
			return
		}
		if err := core.InstallUpdate(body.PID, body.Show); err != nil {
			writeError(w, http.StatusConflict, err)
			return
		}
		writeJSON(w, http.StatusAccepted, core.UpdateStatus())
	})
	mux.HandleFunc("GET /v1/debug/log", func(w http.ResponseWriter, r *http.Request) {
		lines, _ := strconv.Atoi(r.URL.Query().Get("lines"))
		w.Header().Set("Content-Type", "text/plain; charset=utf-8")
		_, _ = io.WriteString(w, core.Logs(lines))
	})
	// Crash reports (ProAnima Brand stat-crash): the app asks the person and
	// sends a report through ProAnima Hub itself; the core only keeps them.
	// An administrator's: a core that serves every user of the computer
	// crashed for all of them, and whether its reports go out, or are
	// declined and deleted, is the computer's choice, not one user's.
	mux.HandleFunc("GET /v1/crash-reports", admin(func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusOK, map[string]any{"reports": core.CrashReports()})
	}))
	mux.HandleFunc("GET /v1/crash-reports/{id}", admin(func(w http.ResponseWriter, r *http.Request) {
		report, err := core.CrashReport(r.PathValue("id"))
		if errors.Is(err, crashreport.ErrNotFound) {
			writeJSON(w, http.StatusNotFound, map[string]string{"error": err.Error(), "code": "not_found"})
			return
		}
		if err != nil {
			writeError(w, http.StatusInternalServerError, err)
			return
		}
		writeJSON(w, http.StatusOK, report)
	}))
	mux.HandleFunc("DELETE /v1/crash-reports/{id}", admin(func(w http.ResponseWriter, r *http.Request) {
		err := core.RemoveCrashReport(r.PathValue("id"))
		if errors.Is(err, crashreport.ErrNotFound) {
			writeJSON(w, http.StatusNotFound, map[string]string{"error": err.Error(), "code": "not_found"})
			return
		}
		if err != nil {
			writeError(w, http.StatusInternalServerError, err)
			return
		}
		w.WriteHeader(http.StatusNoContent)
	}))
	// The person's data (ProAnima Brand set-data, sec-data-delete): a copy
	// and its deletion. Both are an administrator's: the copy holds the
	// links and passwords of the own routes, and the data of a core that
	// serves every user of the computer is the computer's.
	mux.HandleFunc("GET /v1/data", admin(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Disposition", `attachment; filename="nearspan-data.json"`)
		writeJSON(w, http.StatusOK, core.ExportData())
	}))
	mux.HandleFunc("POST /v1/data/erase", admin(func(w http.ResponseWriter, r *http.Request) {
		if err := core.EraseData(r.Context()); err != nil {
			writeError(w, http.StatusInternalServerError, err)
			return
		}
		writeJSON(w, http.StatusOK, core.Status())
	}))
	mux.HandleFunc("GET /v1/debug/stacks", func(w http.ResponseWriter, r *http.Request) {
		buf := make([]byte, 4<<20)
		n := runtime.Stack(buf, true)
		w.Header().Set("Content-Type", "text/plain; charset=utf-8")
		_, _ = w.Write(buf[:n])
	})
	mux.HandleFunc("POST /v1/network-changed", func(w http.ResponseWriter, r *http.Request) {
		core.NetworkChanged()
		w.WriteHeader(http.StatusNoContent)
	})
	return withAuth(serverOnly(mux, core), auth)
}

// serverCalls are the calls that change something on a server install. Each
// other one is about a VPN - its routes, rules, mode, networks - or about
// Remote Desktop: a server has none of it and refuses them all, a call added
// later too (sec-auth-object).
var serverCalls = map[string]bool{
	"POST /v1/disconnect": true, "PUT /v1/settings": true, "POST /v1/import": true, "PUT /v1/network": true,
	"POST /v1/relay/leave": true, "POST /v1/leave": true, "POST /v1/machine/confirm": true, "POST /v1/devices/ping": true,
	"POST /v1/enroll": true, "POST /v1/enroll-codes": true, "POST /v1/config/refresh": true,
	"POST /v1/update/check": true, "POST /v1/update/install": true, "DELETE /v1/crash-reports/{id}": true,
	"POST /v1/data/erase": true, "POST /v1/network-changed": true, "POST /v1/install-id/close": true,
}

func serverOnly(mux *http.ServeMux, core Core) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodGet && r.Method != http.MethodHead {
			if _, call := mux.Handler(r); call != "" && !serverCalls[call] && core.Status().ServerMode {
				writeError(w, http.StatusConflict, service.ErrServerMode)
				return
			}
		}
		mux.ServeHTTP(w, r)
	})
}

type callerKey struct{}

// callerOf is who sent r (withAuth put it there).
func callerOf(r *http.Request) access.Caller {
	c, _ := r.Context().Value(callerKey{}).(access.Caller)
	return c
}

// writeAdminRequired refuses what only an administrator of the computer
// may do.
func writeAdminRequired(w http.ResponseWriter) {
	writeJSON(w, http.StatusForbidden, map[string]string{
		"error": "only an administrator of this computer may do this", "code": "admin_required",
	})
}

// sameNetwork: a and b choose the same private network.
func sameNetwork(a, b *contract.Network) bool {
	if a == nil || b == nil {
		return a == b
	}
	return *a == *b
}

func withAuth(next http.Handler, auth access.Authorizer) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		token, bearer := strings.CutPrefix(r.Header.Get("Authorization"), "Bearer ")
		if !bearer {
			token = ""
		}
		caller, ok := auth.Caller(token)
		if !ok {
			writeError(w, http.StatusUnauthorized, errors.New("unauthorized"))
			return
		}
		// Not a browser API: refuse cross-site requests outright.
		if r.Header.Get("Origin") != "" {
			writeError(w, http.StatusForbidden, errors.New("browser requests are not allowed"))
			return
		}
		w.Header().Set("Cache-Control", "no-store")
		next.ServeHTTP(w, r.WithContext(context.WithValue(r.Context(), callerKey{}, caller)))
	})
}

// routeView is an own route as a caller gets it: without its link and
// outbound. Those hold the server's secrets and are given out one at a
// time, by POST /v1/routes/share, when the user asks. A proxy that can be
// edited comes with the fields of its form - and of its password only
// whether there is one.
type routeView struct {
	ID       string             `json:"id"`
	Label    string             `json:"label"`
	Source   string             `json:"source,omitempty"`
	Services bool               `json:"services,omitempty"`
	Direct   bool               `json:"direct,omitempty"`
	UDP      string             `json:"udp,omitempty"`
	Proxy    *service.ProxyInfo `json:"proxy,omitempty"`
}

// settingsOut is the settings with the own routes as routeView (the outer
// field hides the embedded one of the same name) and the install's number,
// which is not one of the settings (service.InstallIDs).
type settingsOut struct {
	contract.LocalSettings
	ExtraRoutes        []routeView `json:"extra_routes"`
	InstallID          string      `json:"install_id,omitempty"`
	PreviousInstallIDs []string    `json:"previous_install_ids,omitempty"`
}

// settingsView is the settings as a caller gets them (see routeView).
func settingsView(s contract.LocalSettings) settingsOut {
	routes := make([]routeView, len(s.ExtraRoutes))
	for i, r := range s.ExtraRoutes {
		routes[i] = routeView{ID: r.ID, Label: r.Label, Source: r.Source, Services: r.Services, Direct: r.Direct,
			UDP: r.UDP, Proxy: service.ProxyView(r)}
	}
	s.ExtraRoutes = nil
	// Own rule sets can be large: they come from /v1/rule-sets.
	s.OwnRuleSets = nil
	return settingsOut{LocalSettings: s, ExtraRoutes: routes}
}

// setBody is an own rule set as the app's editor sends it.
type setBody struct {
	Name    string          `json:"name"`
	Action  contract.Action `json:"action"`
	Domains []string        `json:"domains"`
	IPs     []string        `json:"ips"`
	Apps    []string        `json:"apps"`
}

func (b setBody) set() contract.OwnRuleSet {
	return contract.OwnRuleSet{Name: b.Name, Action: b.Action, Domains: b.Domains, IPs: b.IPs, Apps: b.Apps}
}

// writeSetError answers a refused rule set with its code (and the entry at
// fault), 404 for a set that is not there.
func writeSetError(w http.ResponseWriter, err error) {
	var e *contract.RuleSetError
	if !errors.As(err, &e) {
		writeError(w, http.StatusBadRequest, err)
		return
	}
	status := http.StatusBadRequest
	if e.Code == contract.CodeSetNotFound || e.Code == contract.CodeSetNotRelay {
		status = http.StatusNotFound
	}
	body := map[string]string{"error": err.Error(), "code": e.Code}
	if e.Entry != "" {
		body["entry"] = e.Entry
	}
	writeJSON(w, status, body)
}

func readJSON(w http.ResponseWriter, r *http.Request, v any) bool {
	return readJSONLimit(w, r, v, maxBody)
}

func readJSONLimit(w http.ResponseWriter, r *http.Request, v any, limit int64) bool {
	dec := json.NewDecoder(io.LimitReader(r.Body, limit))
	dec.DisallowUnknownFields()
	if err := dec.Decode(v); err != nil {
		writeError(w, http.StatusBadRequest, errors.New("invalid JSON body"))
		return false
	}
	return true
}

func writeJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

// writePanelError maps panel failures to statuses and stable codes.
func writePanelError(w http.ResponseWriter, err error) {
	if serverModeCode(err) != "" {
		writeError(w, http.StatusConflict, err)
		return
	}
	status, code := http.StatusBadGateway, "panel_error"
	switch {
	case errors.Is(err, panel.ErrNoBase):
		status, code = http.StatusBadRequest, "server_required"
	case errors.Is(err, panel.ErrInvalidBase):
		status, code = http.StatusBadRequest, "invalid_server"
	case errors.Is(err, service.ErrCodeRequired):
		status, code = http.StatusBadRequest, "code_required"
	case errors.Is(err, service.ErrInvalidVia):
		status, code = http.StatusBadRequest, "invalid_via"
	case errors.Is(err, panel.ErrInvalidCode):
		status, code = http.StatusBadRequest, "invalid_code"
	case errors.Is(err, panel.ErrServerKeySpent):
		status, code = http.StatusBadRequest, "server_key_spent"
	case errors.Is(err, panel.ErrServerModeRequired):
		status, code = http.StatusBadRequest, "server_mode_required"
	case errors.Is(err, panel.ErrMeshRulesExternal):
		status, code = http.StatusConflict, "mesh_rules_external"
	case errors.Is(err, panel.ErrServerNameShared):
		status, code = http.StatusConflict, "server_name_shared"
	case errors.Is(err, panel.ErrRevoked):
		status, code = http.StatusUnauthorized, "revoked"
	case errors.Is(err, panel.ErrInactive):
		status, code = http.StatusForbidden, "inactive"
	case errors.Is(err, panel.ErrDeviceLimit):
		status, code = http.StatusConflict, "device_limit"
	case errors.Is(err, panel.ErrRateLimited):
		status, code = http.StatusTooManyRequests, "rate_limited"
	case errors.Is(err, panel.ErrUnavailable), errors.Is(err, context.DeadlineExceeded):
		status, code = http.StatusServiceUnavailable, "panel_unavailable"
	}
	writeJSON(w, status, map[string]string{"error": err.Error(), "code": code})
}

// writeRoutesError gives the failures of adding own routes stable codes.
func writeRoutesError(w http.ResponseWriter, err error) {
	var invalid *service.RouteInvalidError
	code := ""
	switch {
	case errors.Is(err, service.ErrRoutesUnrecognized):
		code = "routes_unrecognized"
	case errors.Is(err, service.ErrRoutesLimit):
		code = "routes_limit"
	case errors.Is(err, service.ErrLastRoute):
		code = "last_route"
	case errors.As(err, &invalid):
		code = "route_invalid"
	}
	writeJSON(w, http.StatusBadRequest, map[string]string{"error": err.Error(), "code": code})
}

func writeError(w http.ResponseWriter, status int, err error) {
	if code := serverModeCode(err); code != "" {
		writeJSON(w, http.StatusConflict, map[string]string{"error": err.Error(), "code": code})
		return
	}
	writeJSON(w, status, map[string]string{"error": err.Error()})
}

// serverModeCode is the code of a server install's refusals, "" for any
// other error.
func serverModeCode(err error) string {
	switch {
	case errors.Is(err, service.ErrServerMode):
		return "server_mode"
	case errors.Is(err, service.ErrMachineCopied):
		return "machine_copied"
	}
	return ""
}

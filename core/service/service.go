// Package service wires the core together: it owns the configuration on
// disk, starts and stops the engine, runs the failover controller loop and
// keeps the event timeline. The local API (package api) is a thin layer over
// it, and so will be the Android binding.
package service

import (
	"bytes"
	"context"
	cryptorand "crypto/rand"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"net/netip"
	"os"
	"path/filepath"
	"runtime/debug"
	"slices"
	"sort"
	"strings"
	"sync"
	"sync/atomic"
	"time"

	"github.com/sagernet/sing-box/adapter"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/engine"
	"github.com/ProAnima/nearspan/core/failover"
	"github.com/ProAnima/nearspan/core/killswitch"
	"github.com/ProAnima/nearspan/core/preflight"
	"github.com/ProAnima/nearspan/core/rdp"
	"github.com/ProAnima/nearspan/core/traffic"
	"github.com/ProAnima/nearspan/core/update"
	"github.com/ProAnima/nearspan/core/wifi"
)

const (
	serverFile   = "server-config.json"
	localFile    = "local-settings.json"
	meshKeyFile  = "mesh-auth.key"
	meshStateDir = "mesh"
	maxEvents    = 500

	// wantFile is there while the user wants the VPN on (Windows, Linux,
	// macOS): a core that crashed or was stopped for an update (on macOS
	// also with the tunnel the app restarts to change the kill switch)
	// comes back connected, and the kill switch, whose filters left with
	// the old process, closes the internet again at once instead of leaving
	// it open until someone looks.
	wantFile = "vpn-wanted"
)

// BuildFunc renders the sing-box config; tests replace it.
type BuildFunc func(configgen.Input) ([]byte, error)

// Options configure a Service.
type Options struct {
	StateDir string
	Platform configgen.Platform
	LogPath  string
	Policy   failover.Policy
	Build    BuildFunc
	// BuildMesh renders the private-network-only config; nil uses
	// configgen.BuildMesh.
	BuildMesh BuildFunc
	// BuildProbe renders the routes-only config of the speed test while the
	// VPN is off; nil uses configgen.BuildProbe.
	BuildProbe BuildFunc
	Now        func() time.Time
	// ProbeTargets overrides the server's probe URLs (tests only).
	ProbeTargets []string
	// RDP manages "Allow connections to this PC"; nil picks the platform default.
	RDP rdp.Manager
	// Panel builds the panel API client; nil uses panel.New (tests replace it).
	Panel PanelClient
	// DeviceName names this device at enrollment when the UI gives none;
	// empty uses the host name (Android passes the phone's model: its host
	// name is always "localhost").
	DeviceName string
	// BaseContext carries platform services into sing-box (the Android
	// VpnService bridge); nil uses context.Background.
	BaseContext context.Context
	// RetryBackoff spaces connection attempts while the user wants to be
	// connected but the tunnel is down; nil uses DefaultRetryBackoff.
	RetryBackoff []time.Duration
	// TrafficLog is how many connections the traffic log keeps; 0 keeps
	// defaultTrafficLog (the iOS packet tunnel keeps fewer).
	TrafficLog int
	// NoTunnel: this core has no tunnel to open, so it starts neither the
	// VPN nor the private network by itself (iOS: the core in the app while
	// the packet tunnel is off, docs/apple.md). Each try would only fail,
	// and the app would show an error nobody caused.
	NoTunnel bool
	// KillSwitch blocks traffic outside the VPN while the user wants it on
	// and the "kill switch" setting is on; nil where the platform has none.
	KillSwitch killswitch.Func
	// KillSwitchHeld tells whether the blocker is still in place, where
	// other programs can remove it (killswitch.HeldFor); nil: it stays.
	KillSwitchHeld func() bool
	// RouteOwner names the adapter the system sends traffic for an address
	// through (netroute.ForSystem): the service checks with it that the
	// device's traffic goes into the VPN's adapter. nil: not checked.
	RouteOwner func(dst netip.Addr) (string, error)
	// TunRetryDelay spaces the retries of a VPN adapter that Windows has
	// not finished removing; zero uses a second per attempt.
	TunRetryDelay time.Duration
	// Updater keeps the app current through ProAnima Hub; nil: no updates.
	Updater *update.Updater
	// InstallUpdate hands a verified release to the platform's installer
	// (Windows: the silent installer). nil: the app installs it itself
	// (Android hands the APK to the system).
	InstallUpdate func(file, version string, pid int, show bool) error
	// OnHold tells the platform whether the core has, or is trying to get, a
	// tunnel (the VPN is on or wanted, or the private network runs or is
	// wanted). Android keeps its foreground service and notification exactly
	// while it does. Called from the supervisor on every change, and again
	// every few seconds. nil: unused.
	OnHold func(hold bool)
	// WiFi names the Wi-Fi network the device is on (SSID "" for none) and
	// how it was joined, for the trusted networks (trusted.go); asked every
	// few seconds while there are any. nil where the platform reports it
	// itself (Android: SetWiFi).
	WiFi func() (wifi.Network, error)
	// OnStatsOff is called once the saved settings turn the usage
	// statistics off (StatsOn from true to false); the daemon gives the
	// install a new id there (ProAnima Brand rule stat-switch). nil: unused.
	OnStatsOff func()
	// InstallID is the install's random id, for the person to see
	// (InstallIDs) and for the copy of their data (ExportData). nil: none.
	InstallID func() string
	// PreviousInstallIDs are the ids OnStatsOff replaced whose message
	// caller has not closed, the latest first; ClosePreviousInstallID closes
	// one (update.InstallIDs). nil: none are kept.
	PreviousInstallIDs     func(caller string) []string
	ClosePreviousInstallID func(caller, id string)
	// OnErase is called once EraseData deleted the person's data: the
	// daemon gives the install a new id and forgets the statistics not
	// sent. nil: unused.
	OnErase func()
	// Restart ends the core so that whoever started it (Windows' service
	// manager, systemd) starts it again: the healer's last step (heal.go).
	// nil: nobody would.
	Restart func()
	// Server makes this state folder a server's for good: the private
	// network only, no VPN and no kill switch (servermode.go). A folder
	// that is one already stays one without it.
	Server bool
	// MachineIDs are the ids of this computer that a copy of it does not
	// share (machine.IDs); a server compares them at its start (machine.go).
	// nil: not checked.
	MachineIDs func() map[string]string
	// JoinFile is where a server looks for a key to join with by itself
	// (joinfile.go); "": it does not.
	JoinFile string
	// Preflight says what on this computer gets in the private network's way
	// (preflight.Check); asked before a server joins with JoinFile. nil: not
	// checked.
	Preflight func() []preflight.Problem
}

// DefaultRetryBackoff: quick first retries (network still coming up after
// boot or resume), then once a minute, forever.
var DefaultRetryBackoff = []time.Duration{2 * time.Second, 5 * time.Second, 10 * time.Second, 30 * time.Second, 60 * time.Second}

// defaultTrafficLog is how many connections the traffic log keeps.
const defaultTrafficLog = 5000

// Device is one machine of the private network as the UI lists it.
type Device struct {
	Name     string   `json:"name"`
	DNSName  string   `json:"dns_name"`
	OS       string   `json:"os"`
	IPs      []string `json:"ips"`
	Online   bool     `json:"online"`
	Self     bool     `json:"self"`
	LastSeen int64    `json:"last_seen,omitempty"`
}

// MeshInfo is the private network state.
type MeshInfo struct {
	State string `json:"state"`
	// Online: the network's own server answers this device. On a server
	// install it is asked for all the time (askMesh); elsewhere it is as of
	// the network's last change.
	Online bool `json:"online"`
	// NeedsKey and SignInError are a server install's: the network's own
	// server knows this machine no longer or did not take its key, and its
	// words for that or why it could not be asked. State alone does not tell
	// a refused key from a server that was never reached.
	NeedsKey    bool     `json:"needs_key,omitempty"`
	SignInError string   `json:"sign_in_error,omitempty"`
	Devices     []Device `json:"devices"`
	// Network is its kind (relay, headscale, tailscale, none) and
	// ControlURL its control server.
	Network    string `json:"network"`
	ControlURL string `json:"control_url,omitempty"`
	// AuthURL: the network wants a sign-in in the browser (Tailscale).
	AuthURL string `json:"auth_url,omitempty"`
	// Name is the network's name as its control server reports it.
	Name string `json:"name,omitempty"`
	// Folders group the devices: the relay's or this device's own.
	Folders      []contract.Folder `json:"folders"`
	FolderSource string            `json:"folder_source"`
	// RelayFolders: the relay offers folders (the user may pick them).
	RelayFolders bool `json:"relay_folders"`
}

// PathInfo says how this device reaches a peer.
type PathInfo struct {
	LatencyMs float64 `json:"latency_ms"`
	Direct    bool    `json:"direct"`
	Relay     string  `json:"relay,omitempty"`
	Error     string  `json:"error,omitempty"`
}

// Status is what the UI polls.
type Status struct {
	Enrolled  bool            `json:"enrolled"`
	Connected bool            `json:"connected"`
	Device    contract.Device `json:"device"`
	Routes    []RouteInfo     `json:"routes"`
	// ServiceRoutes are the own routes kept for chosen services: not in
	// the ladder, used only by the rules that name them.
	ServiceRoutes []RouteInfo       `json:"service_routes,omitempty"`
	RuleSets      []RuleSetInfo     `json:"rule_sets"`
	Failover      failover.Snapshot `json:"failover"`
	// SelectedGroup is the group the VPN keeps to ("" for all routes).
	SelectedGroup string `json:"selected_group,omitempty"`
	// Groups say where the traffic of rules to a group goes right now.
	Groups    []GroupState `json:"groups,omitempty"`
	LastError string       `json:"last_error,omitempty"`
	// Wanted is the user's intent; with Connected false it means "retrying".
	Wanted bool `json:"wanted"`
	// CrashReports: how many crashes of the core wait for the app to ask
	// about them (GET /v1/crash-reports).
	CrashReports int `json:"crash_reports,omitempty"`
	// CrashReportNewest is the id of the newest of them: with five waiting
	// a new crash replaces the oldest and the count stays, the id does not.
	CrashReportNewest string `json:"crash_report_newest,omitempty"`
	// Starting: a start of the VPN is under way right now (the adapter is
	// coming up), as opposed to waiting for the next retry.
	Starting bool `json:"starting,omitempty"`
	// MeshOnly: the VPN is off but the private network runs, so this device
	// is reachable over RDP.
	MeshOnly    bool      `json:"mesh_only"`
	MeshError   string    `json:"mesh_error,omitempty"`
	NextRetryAt time.Time `json:"next_retry_at,omitempty"`
	// Blocking: the kill switch holds the internet closed until the VPN is
	// back (the VPN is wanted but down).
	Blocking bool `json:"blocking,omitempty"`
	// KillSwitchError: the blocker could not be set (the VPN still runs).
	KillSwitchError string `json:"kill_switch_error,omitempty"`
	// RouteTakenBy names the adapter that carries the device's traffic
	// while the VPN runs, when it is not the VPN's own: most likely another
	// VPN took the route. The tunnel and the route checks still work then,
	// but the device's traffic does not go through them (routeowner.go).
	RouteTakenBy string `json:"route_taken_by,omitempty"`
	// RouteCheckLimited is set when sing-box cannot build a route by itself
	// on this system, so own routes are checked by their JSON only and one
	// it cannot build is not kept out of a start (the reason, for support).
	RouteCheckLimited string `json:"route_check_limited,omitempty"`
	// FailOpen: every route is down and the kill switch is off, so traffic
	// goes direct until a route answers again.
	FailOpen bool `json:"fail_open,omitempty"`
	// AdapterStuck: the VPN is wanted and cannot start, because the system
	// does not let go of an earlier connection's network adapter. As a rule
	// only a restart of the computer ends that (stuck.go).
	AdapterStuck bool `json:"adapter_stuck,omitempty"`
	// NotRecovering: a server of the VPN answers, but nothing goes through
	// the VPN, and starting it anew did not help (heal.go).
	NotRecovering bool `json:"not_recovering,omitempty"`
	// DNSError: while the VPN runs, names do not resolve on the device the
	// way apps ask for them (checked apart from the routes: watchDNS), so
	// sites do not open although the route answers. Why, for the log.
	DNSError string `json:"dns_error,omitempty"`
	// CanConnect: there is at least one route (the relay's or the user's).
	CanConnect bool `json:"can_connect"`
	// Network is the private network's kind (relay, headscale, tailscale,
	// none).
	Network string `json:"network"`
	// Mode is the quick mode of this session: "rules", "global" (all
	// through the VPN) or "direct" (all direct but the private network).
	Mode string `json:"mode"`
	// WiFi is the Wi-Fi network the device is on, as far as the core knows
	// it (only while there are trusted networks); WiFiError why it could not
	// be read.
	WiFi      string `json:"wifi,omitempty"`
	WiFiError string `json:"wifi_error,omitempty"`
	// WiFiOpen: the device is on that network without a password, so it is
	// not trusted even if it is on the list. WiFiLockdown: Android's
	// always-on VPN blocks connections without it, so no network pauses it.
	WiFiOpen     bool `json:"wifi_open,omitempty"`
	WiFiLockdown bool `json:"wifi_lockdown,omitempty"`
	// TrustedNetwork: the VPN is paused because the device is on this
	// trusted Wi-Fi network (Wanted stays true: it comes back elsewhere).
	TrustedNetwork string `json:"trusted_network,omitempty"`
	// StateReset names the saved files this core could not read when it
	// started (StateSettings, StateRelayConfig, StateDevice): it started
	// without them, and kept each beside it as <name>.damaged.
	StateReset []string `json:"state_reset,omitempty"`
	// ServerMode: this is a server install, the private network only: the
	// VPN cannot be turned on (servermode.go).
	ServerMode bool `json:"server_mode,omitempty"`
	// MachineCopied: this server's state came with a copy of another
	// machine, so the private network is held down (machine.go).
	MachineCopied bool `json:"machine_copied,omitempty"`
}

// What Status.StateReset names.
const (
	StateSettings    = "settings"
	StateRelayConfig = "relay_config"
	StateDevice      = "device"
)

// RuleSetInfo is a rule set with the device's on/off choice applied: one
// of the user's own (their entries come from GET /v1/rule-sets/{id}) or
// the relay's.
type RuleSetInfo struct {
	ID      string          `json:"id"`
	Label   string          `json:"label"`
	Action  contract.Action `json:"action"`
	Count   int             `json:"count"`
	Enabled bool            `json:"enabled"`
	// Route is the route the user gave the set ("" for the VPN's own).
	Route string `json:"route,omitempty"`
	// Group is the group of routes the user gave the set, "" for none.
	Group string `json:"group,omitempty"`
	// Source is RuleSetOwn or RuleSetRelay.
	Source string `json:"source"`
}

// Where a rule set comes from (RuleSetInfo.Source).
const (
	RuleSetOwn   = "own"
	RuleSetRelay = "relay"
)

// RouteInfo adds the human label to a route id.
type RouteInfo struct {
	ID    string `json:"id"`
	Label string `json:"label"`
	// Custom marks the user's own routes (manual or from a subscription).
	Custom bool   `json:"custom,omitempty"`
	Source string `json:"source,omitempty"`
	// Protocol is the route's protocol ("vless", "hysteria2", ...).
	Protocol string `json:"protocol,omitempty"`
	// Error is why an own route is left out of the ladder: sing-box cannot
	// build it (see usable.go).
	Error string `json:"error,omitempty"`
	// Services: the route is kept for chosen services (Status.ServiceRoutes).
	Services bool `json:"services,omitempty"`
	// ThroughVPN: such a route is reached through the VPN's own route.
	ThroughVPN bool `json:"through_vpn,omitempty"`
	// Local: its server is this computer or the local network, so it is
	// always reached directly.
	Local bool `json:"local,omitempty"`
	// TCPOnly: the route carries no UDP (an HTTP proxy, a SOCKS5 proxy whose
	// server is not known to carry any). While it is the route in use, an
	// application's UDP is refused at once and it falls back to TCP.
	TCPOnly bool `json:"tcp_only,omitempty"`
	// Country is the route's country (ISO 3166 code) as far as it is known
	// (contract.LocalSettings.RouteCountry); Group the group it is in.
	Country string `json:"country,omitempty"`
	Group   string `json:"group,omitempty"`
}

// Service is the core of one device.
type Service struct {
	opts Options

	// opMu serialises engine starts and stops; mu guards fields briefly.
	opMu      sync.Mutex
	mu        sync.Mutex
	checks    routeChecks
	server    *contract.ServerConfig
	local     contract.LocalSettings
	engine    *engine.Engine
	ctrl      *failover.Controller
	groups    map[string]*groupLoop // the controllers of groups rules use
	stopLoop  context.CancelFunc
	loopDone  chan struct{}
	wake      chan struct{}
	lastError string

	traffic  *traffic.Log
	eventsMu sync.Mutex
	events   []failover.Event

	enroll enrollment

	// want is the user's intent; the supervisor keeps reality in line with it.
	want atomic.Bool
	// wantMu orders the writes of wantFile: what is on disk is what want
	// said when the last of them ran (see syncWant).
	wantMu     sync.Mutex
	retries    int
	nextRetry  time.Time
	wakeSup    chan struct{}
	unwatchNet func()
	netTimer   *time.Timer
	netIface   string

	mesh       atomic.Pointer[adapter.TailscaleEndpointStatus]
	meshClient adapter.TailscaleEndpoint
	// meshRan: this run of the private network's engine was in the network.
	meshRan atomic.Bool
	// meshSignIn is engine.MeshSignIn; tests give their own.
	meshSignIn func(adapter.TailscaleEndpoint) engine.SignIn

	// meshEng runs the private network alone while the VPN engine does not
	// (the VPN engine carries the mesh itself). At most one runs at a time:
	// both would use the same node state and interface.
	meshEng   *engine.Engine
	meshStop  context.CancelFunc
	meshFails int
	meshRetry time.Time
	meshError string

	// The kill switch's blocker as last applied (ksMu serialises applying).
	ksMu      sync.Mutex
	ksApplied bool
	ksOn      bool
	ksIface   string
	ksError   string

	// tunSlot is the running VPN engine's adapter (0 or 1): a seamless
	// restart starts the new engine on the other one. pendingTun names the
	// new adapter while both run. lastActive is the route that worked last.
	tunSlot    int
	pendingTun string
	lastActive string
	// failOpen: the running engine sends traffic direct (see keepFailOpen).
	failOpen bool
	// dnsError is Status.DNSError for the running engine (see watchDNS),
	// dnsWorked: a check of it has succeeded; dnsChecked is when one last
	// ended, or the engine started.
	dnsError   string
	dnsWorked  bool
	dnsChecked time.Time
	// notRecovering is Status.NotRecovering; askServer (tests only) stands
	// for the VPN's servers (heal.go).
	notRecovering atomic.Bool
	askServer     func() bool
	// The check of who carries the device's traffic (routeowner.go).
	routeChecked time.Time
	routeMisses  int
	routeTaken   string
	routeErr     string
	// meshKeyPath is the running private network's one-time key file.
	meshKeyPath string
	// meshConfig is what the running private network was started with,
	// without the key.
	meshConfig []byte
	// relayRevoked mirrors enroll.revoked for code that holds s.mu: the
	// relay that revoked this device gives it nothing any more.
	relayRevoked atomic.Bool

	// stuck names the adapters of engines given up on, slowStarts counts the
	// starts given up on in a row, adapterStuck: the last VPN start failed
	// for want of an adapter. closing: the core is stopping, ksReleased: the
	// blocker is off for good (stuck.go).
	stuck        heldAdapters
	slowStarts   atomic.Int32
	adapterStuck atomic.Bool
	closing      atomic.Bool
	ksReleased   atomic.Bool
	limits       engineLimits
	// startMesh and stopEngine are the engine's own; tests put slow ones
	// in their place.
	startMesh  func(context.Context, []byte) (*engine.Engine, error)
	stopEngine func(*engine.Engine) error

	// starting counts VPN engine starts under way (Status.Starting).
	starting atomic.Int32
	// crashReports is Status.CrashReports: reports are made only at a start
	// (before New) and go only through RemoveCrashReport, so the folder is
	// read then and not on every Status.
	crashReports atomic.Int32
	// crashNewest is Status.CrashReportNewest, kept with crashReports.
	crashNewest atomic.Value
	// stopping counts Stop calls that have set the intent and are waiting
	// for their turn: a restart under way does not bring the VPN back up
	// only for them to take it down again.
	stopping atomic.Int32
	// failures watches real connections through the active route.
	failures failureWatch
	// lastTick is the supervisor's previous tick, by the wall clock.
	lastTick time.Time
	// afterTick (tests only) runs at the end of every supervisor tick, once
	// lastTick is written: a test that moves the clock there knows the
	// next tick is the first to see it.
	afterTick atomic.Pointer[func()]
	// vpnRevoked: the platform took the VPN interface away (Android: another
	// VPN app started, or the user disconnected it in the system settings).
	// Nothing opens a tunnel again until the user asks for one.
	vpnRevoked bool
	// held is what OnHold was last told (nil: nothing yet), heldTicks how
	// many supervisor ticks ago.
	held      *bool
	heldTicks int
	// reports collects and sends route reports (reports.go).
	reports reports

	// mode is the quick mode of this session (trusted.go).
	mode configgen.Mode
	// The Wi-Fi network the device is on and its security (wifiSeen:
	// reported at least once), why it could not be read, when it was last
	// asked; wifiGone: Wi-Fi went away less than wifiBlip ago; wifiStale: it
	// may have changed and was not read since; lockdown: Android's
	// always-on VPN blocks connections without it. paused is the trusted
	// network the VPN is paused on (trusted.go).
	wifiSSID      string
	wifiSec       wifi.Security
	wifiSeen      bool
	wifiErr       string
	wifiPolled    time.Time
	wifiGone      bool
	wifiStale     bool
	wifiBlipTimer *time.Timer
	lockdown      bool
	paused        string

	// speedRun is the speed test under way (speedtest.go).
	speedMu  sync.Mutex
	speedRun *speedRun

	// stateReset is Status.StateReset; set in New only.
	stateReset []string

	// serverMode: the private network only (servermode.go). Set in New, or
	// once by serverConfig; never taken back.
	serverMode atomic.Bool
	// join is what the service does with Options.JoinFile (joinfile.go).
	join joinFile
	// machineCopied: the state is another machine's (machine.go).
	machineCopied atomic.Bool
}

// New loads saved state from opts.StateDir.
func New(opts Options) (*Service, error) {
	if opts.StateDir == "" {
		return nil, errors.New("service: state directory is required")
	}
	if opts.Build == nil {
		opts.Build = configgen.Build
	}
	if opts.BaseContext == nil {
		opts.BaseContext = context.Background()
	}
	if opts.BuildMesh == nil {
		opts.BuildMesh = configgen.BuildMesh
	}
	if opts.Now == nil {
		opts.Now = time.Now
	}
	if opts.Policy.CheckInterval == 0 {
		opts.Policy = failover.DefaultPolicy()
	}
	if opts.RDP == nil {
		opts.RDP = rdp.Cached(rdp.New(opts.StateDir), 20*time.Second)
	}
	if err := os.MkdirAll(filepath.Join(opts.StateDir, meshStateDir), 0o700); err != nil {
		return nil, err
	}
	// A config that calls this device a server counts too: the mark may have
	// been lost since it came.
	server, err := loadServerMode(opts.StateDir, opts.Server || (!configgen.MeshInVPN(opts.Platform) && savedAsServer(opts.StateDir)))
	if err != nil {
		return nil, err
	}
	if server {
		if err := checkServerPlatform(opts.Platform); err != nil {
			return nil, err
		}
		opts = serverOptions(opts)
	}
	if opts.TrafficLog <= 0 {
		opts.TrafficLog = defaultTrafficLog
	}
	s := &Service{opts: opts, traffic: traffic.New(opts.TrafficLog, 24*time.Hour, opts.Now)}
	s.serverMode.Store(server)
	s.local = s.defaultSettings()
	s.noteCrashReports()
	s.enroll.kick = make(chan struct{}, 1)
	s.meshSignIn = engine.MeshSignIn
	s.limits, s.startMesh, s.stopEngine = defaultLimits, engine.StartMesh, (*engine.Engine).Close
	s.wakeSup = make(chan struct{}, 1)
	s.traffic.SetOnClose(s.connectionClosed)
	if len(opts.RetryBackoff) == 0 {
		s.opts.RetryBackoff = DefaultRetryBackoff
	}
	// A file that cannot be read as what it should hold (a disk error, an
	// edit by hand, a power cut on a file system that lost the rename)
	// used to stop the core at every start: the service restarted it every
	// 30 s for ever, and the app could only say that it was not running.
	// Now it is kept aside, the core starts without it, and the status
	// says so: a device that lost its config gets it again from the relay
	// (RunRefresher asks at once), one that lost its identity or its
	// settings is told to set them up again.
	if err := s.loadDevice(); errors.Is(err, errDamaged) {
		s.setAside(deviceFile, StateDevice, err)
	} else if err != nil {
		return nil, err
	}
	if data, err := os.ReadFile(s.path(serverFile)); err == nil {
		cfg, err := contract.Parse(data)
		if err != nil {
			s.setAside(serverFile, StateRelayConfig, err)
		} else {
			s.server = cfg
		}
	} else if !errors.Is(err, os.ErrNotExist) {
		return nil, err
	}
	if data, err := os.ReadFile(s.path(localFile)); err == nil {
		var local contract.LocalSettings
		if err := json.Unmarshal(data, &local); err != nil {
			s.setAside(localFile, StateSettings, err)
		} else {
			s.local = local
		}
		if s.local.RuleSets == nil {
			s.local.RuleSets = map[string]bool{}
		}
	} else if !errors.Is(err, os.ErrNotExist) {
		return nil, err
	}
	if s.serverMode.Load() {
		s.local = serverSettings(s.local)
		// An intent to have the VPN on, from before this was a server.
		if err := os.Remove(s.path(wantFile)); err != nil && !errors.Is(err, os.ErrNotExist) {
			log.Printf("service: %s: %v", wantFile, err)
		}
		s.checkMachine()
	}
	return s, nil
}

// errDamaged: a saved file holds something that cannot be read.
var errDamaged = errors.New("damaged")

// setAside moves a saved file that cannot be read out of the way, to
// <name>.damaged (one copy: an earlier one is replaced), for support to
// look at, and notes it for Status.StateReset.
func (s *Service) setAside(name, what string, why error) {
	path := s.path(name)
	if err := os.Rename(path, path+".damaged"); err != nil {
		// It cannot be moved: it stays, and is written over by the next save.
		log.Printf("service: %s could not be read (%v) nor moved aside: %v", name, why, err)
	} else {
		log.Printf("service: %s could not be read (%v); started without it, the file is kept as %s.damaged", name, why, name)
	}
	s.stateReset = append(s.stateReset, what)
}

func (s *Service) path(name string) string { return filepath.Join(s.opts.StateDir, name) }

// ImportServerConfig stores a new server config (last known good) and, if
// meshAuthKey is set, the one-time key for the first mesh login. A running
// connection is restarted to apply it.
func (s *Service) ImportServerConfig(data []byte, meshAuthKey string) error {
	cfg, err := contract.Parse(data)
	if err != nil {
		return err
	}
	if err := s.serverConfig(cfg); err != nil {
		return err
	}
	s.mu.Lock()
	if err := s.validateLocked(s.local, cfg); err != nil {
		// A route the user pinned may have disappeared: fall back to auto.
		s.local.PinnedRoute = ""
		if err := s.validateLocked(s.local, cfg); err != nil {
			s.mu.Unlock()
			return err
		}
	}
	if meshAuthKey != "" {
		if err := writeFile(s.path(meshKeyFile), []byte(meshAuthKey)); err != nil {
			s.mu.Unlock()
			return err
		}
	}
	if err := writeFile(s.path(serverFile), data); err != nil {
		s.mu.Unlock()
		return err
	}
	s.server = cfg
	connected := s.engine != nil
	meshOnly := !connected && s.meshEng != nil
	running := s.meshConfig
	s.meshRetry = time.Time{}
	s.mu.Unlock()
	if meshOnly && meshAuthKey == "" && s.serverMode.Load() {
		// A server stays connected to the devices it has a direct path to
		// while the network's own server is away; a restart would end that.
		if next, err := s.meshConfigNow(); err == nil && bytes.Equal(next, running) {
			meshOnly = false
		}
	}
	if meshOnly || (connected && s.meshRouteChanged()) {
		// Restart the private network with the new config. Next to the VPN
		// it is left alone, with the connections to this computer in it,
		// unless it would take the VPN's sessions with the relay.
		s.opMu.Lock()
		s.stopMeshOp()
		s.opMu.Unlock()
	}
	s.pokeSupervisor()
	if connected {
		return s.Reconnect(context.Background())
	}
	return nil
}

// Settings returns the device-local settings.
//
// A copy of its own: the API decodes a request over it, and decoding writes
// into the maps it finds. With the service's own maps in it, a rule set
// switched on or off changed the running settings in place, the new
// settings then looked the same as the old, and the VPN was not rebuilt.
func (s *Service) Settings() contract.LocalSettings {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.local.Clone()
}

// UpdateSettings validates, saves and applies new local settings.
func (s *Service) UpdateSettings(ctx context.Context, next contract.LocalSettings) error {
	return s.editSettings(ctx, func(current *contract.LocalSettings) error {
		if s.serverMode.Load() && changesVPN(*current, next) {
			return ErrServerMode
		}
		*current = next
		return nil
	})
}

// errUnchanged: an edit of the settings (editSettings) found nothing to
// change; nothing is written.
var errUnchanged = errors.New("service: settings unchanged")

// editSettings changes the settings as they are now, then validates, saves
// and applies them like UpdateSettings. Reading them, the edit and writing
// them back happen under s.mu in one go, so a change made by anyone else
// before - while a caller fetched a subscription or asked a proxy about UDP,
// say - is kept rather than written over by an older copy. edit gets a copy
// of the current settings to change; it runs under s.mu, so it must not
// take s.mu (the ...Locked helpers are fine) nor wait for the network.
// errUnchanged from edit writes nothing and is not an error.
func (s *Service) editSettings(ctx context.Context, edit func(next *contract.LocalSettings) error) error {
	s.mu.Lock()
	next := s.local.Clone()
	if err := edit(&next); err != nil {
		s.mu.Unlock()
		if errors.Is(err, errUnchanged) {
			return nil
		}
		return err
	}
	if s.serverMode.Load() && wantsVPN(next) {
		s.mu.Unlock()
		return ErrServerMode
	}
	// A group that was removed takes its name out of the choice and the
	// rules; the order the groups give goes into RouteOrder too.
	for _, g := range s.local.RouteGroups {
		if next.Group(g.ID) == nil {
			next.ForgetGroup(g.ID)
		}
	}
	// A route that has just come (a subscription refresh, a new own route)
	// joins the group of its country when that group takes new routes.
	nextServer := contract.Effective(s.relayLocked(), next, s.deviceName())
	next.JoinAutoGroups(nextServer, s.local.LadderIDs(contract.Effective(s.relayLocked(), s.local, s.deviceName())))
	next.SyncRouteOrder(nextServer)
	if err := s.validateLocked(next, nil); err != nil {
		s.mu.Unlock()
		return err
	}
	if next.RuleSets == nil {
		next.RuleSets = map[string]bool{}
	}
	data, err := json.MarshalIndent(next, "", "  ")
	if err == nil {
		err = writeFile(s.path(localFile), data)
	}
	if err != nil {
		s.mu.Unlock()
		return err
	}
	prev := s.local
	prevEff := s.effLocked()
	s.local = next
	if next.MeshAlways && !prev.MeshAlways {
		// Asked for the private network: a revoked interface may be reopened.
		s.vpnRevoked = false
	}
	connected := s.engine != nil
	nextEff := s.effLocked()
	networkChanged := prevEff.Mesh != nextEff.Mesh
	s.meshRetry = time.Time{}
	s.mu.Unlock()
	if prev.ServerReportsOn() && !next.ServerReportsOn() {
		// Off stops the reports at once and erases what was not sent.
		s.disableReports()
	}
	if prev.StatsOn() && !next.StatsOn() && s.opts.OnStatsOff != nil {
		// Statistics off: the events sent later (should they be turned on
		// again) must not be tied to the earlier ones.
		s.opts.OnStatsOff()
	}
	s.onUpdateSettings(prev.UpdateChannel, next.UpdateChannel)
	if !slices.Equal(prev.TrustedWiFi, next.TrustedWiFi) {
		defer s.trustedListChanged(prev.TrustedWiFi, next.TrustedWiFi)
	}
	if networkChanged || s.meshRouteChanged() {
		// Another private network, or a route it must not go on with as it
		// was: the mesh-only engine restarts (the supervisor brings it back).
		s.opMu.Lock()
		s.stopMeshOp()
		s.opMu.Unlock()
		s.pokeSupervisor()
	}
	s.mu.Lock()
	ready := s.canConnectLocked()
	s.mu.Unlock()
	if connected && !ready {
		// Nothing left to go through (the last own route removed): off.
		return s.Stop()
	}
	if connected && s.tunnelChanges(prevEff, nextEff, prev, next) {
		return s.Reconnect(ctx)
	}
	if connected && groupLaddersChange(prevEff, nextEff, prev, next) {
		s.applyGroupLadders(next, nextEff)
	}
	if connected && choiceChanges(prevEff, nextEff, prev, next) {
		// Another order, group or pin: the running controller takes it,
		// with no restart of the tunnel.
		s.mu.Lock()
		ctrl := s.ctrl
		s.mu.Unlock()
		if ctrl != nil {
			if err := s.applyChoice(ctrl, next, nextEff); err != nil {
				return err
			}
			s.poke()
		}
	}
	return nil
}

// choiceChanges reports whether new settings change what the failover
// controller does: the order of its ladder, the group it keeps to or the
// pinned route.
func choiceChanges(prevEff, nextEff *contract.ServerConfig, prev, next contract.LocalSettings) bool {
	return prev.PinnedRoute != next.PinnedRoute || !slices.Equal(prev.ActiveLadder(prevEff), next.ActiveLadder(nextEff))
}

// withoutChoice is local without what only orders the routes or chooses
// among them (RouteOrder, the order of groups and of the routes in them, the
// selected group, the pin): two settings that differ only there run the
// same tunnel, and the controller takes the difference (applyChoice).
// Which routes a group holds and what it does when down do count: a rule
// that sends traffic to a group has a selector of its own.
func withoutChoice(local contract.LocalSettings) contract.LocalSettings {
	local = local.Clone()
	local.RouteOrder, local.SelectedGroup, local.PinnedRoute = nil, "", ""
	for i := range local.RouteGroups {
		g := &local.RouteGroups[i]
		slices.Sort(g.Routes)
		g.Label, g.Country, g.Auto = "", "", false
	}
	slices.SortFunc(local.RouteGroups, func(a, b contract.RouteGroup) int { return strings.Compare(a.ID, b.ID) })
	return local
}

// tunnelChanges reports whether new settings change the VPN engine's
// config; switches the engine does not see (auto-connect, the always-on
// private network, the kill switch) apply without a restart.
func (s *Service) tunnelChanges(prevEff, nextEff *contract.ServerConfig, prev, next contract.LocalSettings) bool {
	// Compared as they would be started: without the routes left out, and
	// without what only orders them (the controller takes that).
	prev, _ = s.withoutBrokenRoutes(withoutChoice(prev), "")
	next, _ = s.withoutBrokenRoutes(withoutChoice(next), "")
	s.mu.Lock()
	prevDir, _ := s.meshPathsLocked(prev)
	nextDir, _ := s.meshPathsLocked(next)
	s.mu.Unlock()
	a, errA := s.opts.Build(configgen.Input{Server: prevEff, Local: prev, Platform: s.opts.Platform, StateDir: prevDir, LogPath: s.opts.LogPath})
	b, errB := s.opts.Build(configgen.Input{Server: nextEff, Local: next, Platform: s.opts.Platform, StateDir: nextDir, LogPath: s.opts.LogPath})
	return errA != nil || errB != nil || string(a) != string(b)
}

// saveSettingsOnly persists a change that does not touch the tunnel
// (subscription timestamps and errors), made by edit to the settings as
// they are now (as in editSettings: under s.mu, so nothing else changed
// meanwhile is written over). errUnchanged from edit writes nothing.
func (s *Service) saveSettingsOnly(edit func(next *contract.LocalSettings) error) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	next := s.local.Clone()
	if err := edit(&next); err != nil {
		if errors.Is(err, errUnchanged) {
			return nil
		}
		return err
	}
	data, err := json.MarshalIndent(next, "", "  ")
	if err != nil {
		return err
	}
	if err := writeFile(s.path(localFile), data); err != nil {
		return err
	}
	s.local = next
	return nil
}

// Engine lifecycle. Starting and stopping sing-box can take seconds (the
// mesh signs in, adapters come and go), so it never runs under s.mu: opMu
// serialises the operations, s.mu only guards the fields for a moment, and
// the local API (Status, Settings) always answers at once.

// Connect builds the config, starts the engine and the failover loop.
func (s *Service) Connect(ctx context.Context) error { return s.connect(false) }

// connect starts the VPN engine. With onlyIfWanted (the supervisor) the
// user's intent is checked inside the operation, so a Disconnect pressed
// while the supervisor was deciding to reconnect always wins.
func (s *Service) connect(onlyIfWanted bool) error {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	return s.connectOp(onlyIfWanted)
}

// connectOp is connect for a caller that holds opMu.
func (s *Service) connectOp(onlyIfWanted bool) error {
	if s.serverMode.Load() {
		return ErrServerMode
	}
	s.mu.Lock()
	// Paused on a trusted Wi-Fi: wanted, but not started until the device
	// leaves it (or the user presses Connect, which ends the pause).
	if s.engine != nil || (onlyIfWanted && (!s.want.Load() || s.paused != "")) {
		s.mu.Unlock()
		return nil
	}
	if !s.canConnectLocked() {
		s.mu.Unlock()
		return ErrNoRoutes
	}
	server, local := s.effLocked(), s.local
	s.mu.Unlock()

	s.starting.Add(1)
	defer s.starting.Add(-1)
	if configgen.MeshInVPN(s.opts.Platform) {
		// Android: the VPN engine carries the mesh; the two cannot run together.
		s.stopMeshOp()
	}
	err := s.startVPNOp(server, local)
	if err != nil && s.stopping.Load() == 0 {
		// Keep RDP reachable while the VPN retries. With Off waiting for its
		// turn this is left to it.
		_ = s.startMeshOp()
	}
	return err
}

// startVPNOp starts the VPN engine. Caller holds opMu, not s.mu.
func (s *Service) startVPNOp(server *contract.ServerConfig, local contract.LocalSettings) error {
	s.mu.Lock()
	slot, from := s.tunSlot, s.lastActive
	s.mu.Unlock()
	// Nothing runs: either adapter may be taken, so a busy one is skipped.
	eng, ctrl, slot, err := s.startEngineOp(server, local, slot, from, true)
	if err != nil {
		return err
	}
	s.installEngine(eng, ctrl, slot)
	return nil
}

// startEngineOp builds and starts a VPN engine on adapter slot, with its
// failover controller. startRoute is the route new connections use until
// the controller has checked them all (the one that worked last), so a
// restart does not begin on a route that is down. With either the engine
// may move to the other adapter when this one is busy, and the slot it
// started on is returned. Caller holds opMu.
func (s *Service) startEngineOp(server *contract.ServerConfig, local contract.LocalSettings, slot int, startRoute string, either bool) (*engine.Engine, *failover.Controller, int, error) {
	if s.serverMode.Load() {
		return nil, nil, slot, ErrServerMode
	}
	// An own route sing-box cannot build is left out, not allowed to fail
	// the start.
	pinned := local.PinnedRoute
	local, startRoute = s.withoutBrokenRoutes(local, startRoute)
	if pinned != "" && local.PinnedRoute == "" {
		s.unpinBroken(pinned)
	}
	s.mu.Lock()
	meshDir, meshKey := s.meshPathsLocked(local)
	s.meshKeyPath = meshKey
	mode := s.mode
	s.mu.Unlock()
	targets := server.Probe.Targets
	if len(s.opts.ProbeTargets) > 0 {
		targets = s.opts.ProbeTargets
	}
	start := func(slot int) (*engine.Engine, error) {
		config, err := s.opts.Build(configgen.Input{
			Server: server, Local: local, Platform: s.opts.Platform,
			StateDir: meshDir, MeshAuthKey: readKey(meshKey), LogPath: s.opts.LogPath,
			TunSlot: slot, StartRoute: startRoute, Mode: mode,
		})
		if err != nil {
			return nil, err
		}
		return engine.Start(s.opts.BaseContext, config, targets, s.traffic)
	}
	try := func(slot int) (*engine.Engine, error) {
		return s.startBounded(s.vpnAdapter(slot), func() (*engine.Engine, error) { return start(slot) }, s.offWaits)
	}
	eng, err := try(slot)
	if either && stuckError(err) && s.vpnAdapter(slot) != s.vpnAdapter(1-slot) && s.stopping.Load() == 0 && !s.closing.Load() {
		// This adapter is out until the system lets go of it; the other may
		// be free. No use in waiting for either.
		slot = 1 - slot
		eng, err = try(slot)
	}
	for attempt := 1; err != nil && attempt <= 3 && s.tunBusy(err); attempt++ {
		// Windows removes a stopped adapter in the background, and one with
		// the same name cannot be configured until that is done ("configure
		// tun interface: The system cannot find the file specified"; seen
		// lasting minutes next to another VPN app). The other adapter is
		// free, so a fresh start moves there at once; a seamless swap,
		// whose other adapter carries the traffic, waits instead, and so
		// does a start whose other adapter is held by a stuck engine.
		move := either && !s.stuck.has(s.vpnAdapter(1-slot))
		if move {
			slot = 1 - slot
		}
		if !move || attempt > 1 {
			delay := s.opts.TunRetryDelay
			if delay == 0 {
				delay = time.Second
			}
			time.Sleep(time.Duration(attempt) * delay)
		}
		eng, err = try(slot)
	}
	s.adapterStuck.Store(stuckError(err))
	if err != nil {
		if !stuckError(err) || s.stopping.Load() == 0 { // not of a start that Off ended
			s.setLastError(err.Error())
		}
		return nil, nil, slot, err
	}
	// The controller knows every route of the ladder (any may be pinned);
	// a selected group gives its automatic choice another order or fewer
	// routes (contract.RouteGroup).
	full := local.LadderIDs(server)
	ctrl, err := failover.New(full, s.opts.Policy, eng, eng, failover.Options{
		OnEvent: s.onControllerEvent, OnRefresh: s.requestRefresh, OnProbe: s.onProbe,
	})
	if err == nil {
		if ladder := local.ActiveLadder(server); !slices.Equal(ladder, full) {
			err = ctrl.SetLadder(ladder)
		}
	}
	if err == nil && local.PinnedRoute != "" {
		err = ctrl.Pin(s.opts.Now(), local.PinnedRoute)
	}
	if err != nil {
		s.closeEngine(eng, s.vpnAdapter(slot))
		s.setLastError(err.Error())
		return nil, nil, slot, err
	}
	return eng, ctrl, slot, nil
}

// installEngine makes eng the running VPN engine and starts its loop.
// Caller holds opMu; no other VPN engine is installed.
func (s *Service) installEngine(eng *engine.Engine, ctrl *failover.Controller, slot int) {
	s.traffic.SetPathResolver(eng.PathFor)
	loopCtx, cancel := context.WithCancel(context.Background())
	var groupWG sync.WaitGroup
	groups := s.startGroupLoops(loopCtx, eng, &groupWG)
	s.mu.Lock()
	s.lastError = ""
	if mesh := eng.Mesh(); mesh != nil {
		s.meshClient = mesh
		s.watchMesh(loopCtx, mesh)
	}
	s.engine, s.ctrl, s.stopLoop, s.tunSlot = eng, ctrl, cancel, slot
	s.groups = groups
	s.failOpen = false
	s.dnsError, s.dnsWorked, s.dnsChecked = "", false, s.opts.Now().Round(0)
	s.failures.reset()
	s.netIface = eng.DefaultInterface()
	s.wake = make(chan struct{}, 1)
	s.loopDone = make(chan struct{})
	wake, done := s.wake, s.loopDone
	s.mu.Unlock()
	unwatch := eng.WatchDefaultInterface(s.onDefaultInterface)
	s.mu.Lock()
	s.unwatchNet = unwatch
	s.mu.Unlock()
	// done closes once the VPN's loop and the groups' have all returned.
	mainDone := make(chan struct{})
	go s.loop(loopCtx, eng, ctrl, wake, mainDone)
	go s.watchDNS(loopCtx, eng)
	go func() {
		<-mainDone
		groupWG.Wait()
		close(done)
	}()
	// Let the new adapter's traffic through the kill switch at once.
	s.applyKillSwitch()
}

// swapVPNOp applies a new config without a gap (Windows): the new engine
// starts on the other adapter while the old one still carries the
// traffic, then the old one stops. false: nothing was running or the new
// engine did not start; the old engine is untouched. Caller holds opMu.
func (s *Service) swapVPNOp() bool {
	s.mu.Lock()
	running := s.engine != nil
	server, local, slot := s.effLocked(), s.local, 1-s.tunSlot
	from := s.activeRouteLocked()
	s.mu.Unlock()
	if !running || server == nil {
		return false
	}
	eng, ctrl, _, err := s.startEngineOp(server, local, slot, from, false)
	if err != nil {
		// The caller falls back to stop-and-start (startEngineOp set lastError).
		return false
	}
	// Both adapters pass the kill switch while they overlap.
	s.mu.Lock()
	s.pendingTun = configgen.TunName(slot)
	s.mu.Unlock()
	s.applyKillSwitch()
	// Hand over in one step (the VPN never reads as down), then stop the
	// old engine.
	s.mu.Lock()
	oldEng, oldStop, oldDone, oldUnwatch := s.engine, s.stopLoop, s.loopDone, s.unwatchNet
	s.lastActive = s.activeRouteLocked()
	if s.netTimer != nil {
		s.netTimer.Stop()
	}
	s.mu.Unlock()
	if oldUnwatch != nil {
		oldUnwatch()
	}
	s.installEngine(eng, ctrl, slot)
	if oldStop != nil {
		oldStop()
		s.waitLoop(oldDone)
	}
	if oldEng != nil {
		s.closeEngine(oldEng, s.vpnAdapter(1-slot))
	}
	s.mu.Lock()
	s.pendingTun = ""
	s.mu.Unlock()
	s.applyKillSwitch()
	return true
}

// activeRouteLocked is the route the running engine uses now ("" when it
// has none that works). Caller holds s.mu.
func (s *Service) activeRouteLocked() string {
	if s.ctrl == nil {
		return s.lastActive
	}
	snap := s.ctrl.Snapshot()
	if snap.Mode == failover.ModeReconnecting || snap.Mode == failover.ModeStarting {
		return s.lastActive
	}
	return snap.Active
}

// tunBusy reports a VPN adapter failure that clears up by itself.
func (s *Service) tunBusy(err error) bool {
	if s.opts.Platform != configgen.Windows {
		return false
	}
	msg := err.Error()
	return strings.Contains(msg, "configure tun interface") || strings.Contains(msg, "create adapter")
}

// applyKillSwitch keeps the blocker in step with the user's intent: on
// whenever the VPN is wanted with the kill switch enabled, whether or not
// the engine runs right now (it covers failed starts, retries and
// reconnects); the running VPN adapter's traffic is let through.
func (s *Service) applyKillSwitch() {
	if s.opts.KillSwitch == nil {
		return
	}
	s.ksMu.Lock()
	defer s.ksMu.Unlock()
	s.mu.Lock()
	// With nothing to connect through the blocker comes off (the user
	// removed the last route), except after the relay revoked this device:
	// the user did not choose that, so the internet stays held until they
	// turn the VPN off themselves. A pause on a trusted Wi-Fi lifts it, the
	// relay's hold too, but only while the device is known to be on that
	// network (pausedHereLocked): the user's own rule for it.
	on := !s.ksReleased.Load() && s.want.Load() && s.local.KillSwitch && (s.canConnectLocked() || s.relayRevoked.Load()) &&
		!s.pausedHereLocked()
	var ifaces []string
	if on && s.engine != nil {
		ifaces = append(ifaces, configgen.TunName(s.tunSlot))
	}
	if on && s.pendingTun != "" {
		ifaces = append(ifaces, s.pendingTun)
	}
	iface := strings.Join(ifaces, ",")
	same := s.ksApplied && on == s.ksOn && iface == s.ksIface
	if same {
		// A failure to turn it on no longer matters once it is wanted off
		// (or the retry found the blocker already in place).
		s.ksError = ""
	}
	s.mu.Unlock()
	if same && on && s.opts.KillSwitchHeld != nil && !s.opts.KillSwitchHeld() {
		log.Printf("kill switch: another program removed its firewall rules; they are put back")
		same = false
	}
	if same {
		return
	}
	err := s.opts.KillSwitch(on, ifaces)
	s.mu.Lock()
	defer s.mu.Unlock()
	if err != nil {
		// Retried on the supervisor's next tick.
		s.ksError = err.Error()
		return
	}
	s.ksApplied, s.ksOn, s.ksIface, s.ksError = true, on, iface, ""
}

func (s *Service) setLastError(msg string) {
	s.mu.Lock()
	s.lastError = msg
	s.mu.Unlock()
}

// loop runs the controller whenever it is due or woken.
func (s *Service) loop(ctx context.Context, eng *engine.Engine, ctrl *failover.Controller, wake <-chan struct{}, done chan<- struct{}) {
	defer close(done)
	for {
		next := ctrl.Next()
		// By the service's clock, the one the controller is driven with.
		wait := next.Sub(s.opts.Now())
		if next.IsZero() || wait < 0 {
			wait = 0
		}
		timer := time.NewTimer(wait)
		select {
		case <-ctx.Done():
			timer.Stop()
			return
		case <-wake:
			timer.Stop()
		case <-timer.C:
		}
		s.guard("failover", func() {
			ctrl.Act(ctx, s.opts.Now())
			s.keepFailOpen(eng, ctrl)
		})
	}
}

// guard runs one iteration of a background loop; a panic in it is logged
// and the loop goes on, instead of taking the whole core (and the VPN) down.
func (s *Service) guard(name string, fn func()) {
	defer func() {
		if r := recover(); r != nil {
			log.Printf("%s: recovered from panic: %v\n%s", name, r, debug.Stack())
			s.setLastError(fmt.Sprintf("%s: internal error: %v", name, r))
		}
	}()
	fn()
}

// keepFailOpen decides where traffic goes while every route of the ladder
// is down: with the kill switch on, nowhere (the user asked for that): the
// selector rests on a route of the ladder that does not answer; with it
// off, direct, so the internet keeps working through an outage of all our
// servers. That fail-open also covers a selected group that waits for its
// own routes while all of them are down: its traffic goes direct, never
// through a route outside the group. The controller's own switch to a route
// that answers again ends it (activate selects that route). The switches
// go through the controller (HoldWhileDown), under its switch lock, so a
// pin or a route that answered since the snapshot is never overwritten.
func (s *Service) keepFailOpen(eng *engine.Engine, ctrl *failover.Controller) {
	snap := ctrl.Snapshot()
	s.mu.Lock()
	if s.engine != eng {
		s.mu.Unlock()
		return
	}
	want := snap.Mode == failover.ModeReconnecting && !s.local.KillSwitch
	was := s.failOpen
	s.mu.Unlock()
	switch {
	case want && !was:
		if ok, err := ctrl.HoldWhileDown(configgen.TagDirect); !ok || err != nil {
			return
		}
		s.mu.Lock()
		s.failOpen = true
		s.mu.Unlock()
		s.addEvent(failover.Event{At: s.opts.Now(), Kind: failover.EventSwitched, From: snap.Active, To: configgen.TagDirect,
			Reason: "every route is down and the kill switch is off: traffic goes direct"})
	case !want && was:
		if snap.Mode == failover.ModeReconnecting {
			// The kill switch came on during the outage: stop going direct,
			// back to the first route of the ladder (the selected group's,
			// not the first of all routes, which may be outside it).
			_, _ = ctrl.HoldWhileDown("")
		}
		s.mu.Lock()
		s.failOpen = false
		s.mu.Unlock()
	}
}

// Disconnect stops the loop and the VPN engine.
func (s *Service) Disconnect() error {
	s.opMu.Lock()
	defer s.opMu.Unlock()
	s.stopVPNOp()
	return nil
}

// stopVPNOp stops the VPN engine. Caller holds opMu, not s.mu.
func (s *Service) stopVPNOp() {
	s.mu.Lock()
	eng, stop, done := s.engine, s.stopLoop, s.loopDone
	slot := s.tunSlot
	unwatch := s.unwatchNet
	carriedMesh := eng != nil && configgen.MeshInVPN(s.opts.Platform)
	if eng != nil {
		s.lastActive = s.activeRouteLocked()
	}
	s.engine, s.ctrl, s.stopLoop, s.loopDone, s.unwatchNet = nil, nil, nil, nil, nil
	s.groups = nil
	if carriedMesh {
		s.meshClient = nil
	}
	if s.netTimer != nil {
		s.netTimer.Stop()
	}
	s.mu.Unlock()
	if unwatch != nil {
		unwatch()
	}
	if carriedMesh {
		s.mesh.Store(nil)
	}
	if eng == nil {
		return
	}
	stop()
	s.waitLoop(done)
	s.closeEngine(eng, s.vpnAdapter(slot))
	// Windows goes on removing the adapter after the engine stopped: the
	// next start (a quick off-on) takes the other one instead of waiting.
	s.mu.Lock()
	if s.engine == nil {
		s.tunSlot = 1 - slot
	}
	s.mu.Unlock()
}

// Start records that the user wants to be connected and tries right away;
// if that fails the supervisor keeps retrying (see RunSupervisor).
func (s *Service) Start(ctx context.Context) error {
	if s.serverMode.Load() {
		return ErrServerMode
	}
	s.mu.Lock()
	ready := s.canConnectLocked()
	s.mu.Unlock()
	if !ready {
		return ErrNoRoutes
	}
	s.mu.Lock()
	s.vpnRevoked = false
	// The user's Connect wins over a trusted network's pause until the next
	// real change of network.
	s.endPauseLocked()
	s.mu.Unlock()
	s.want.Store(true)
	s.syncWant()
	s.applyKillSwitch()
	// The intent is checked again inside the operation: an Off pressed
	// while this Start waited for its turn (another start or stop under
	// way) must win, or the VPN would come up after the user turned it off.
	err := s.connect(true)
	s.mu.Lock()
	if err != nil && s.want.Load() {
		s.scheduleRetryLocked()
	} else {
		s.retries = 0
	}
	s.mu.Unlock()
	s.pokeSupervisor()
	return err
}

// Stop records that the user wants the VPN off and turns it off. The private
// network stays up (MeshAlways), so the PC can still be reached over RDP.
func (s *Service) Stop() error {
	s.stopping.Add(1)
	defer s.stopping.Add(-1)
	// Under the lock: the supervisor checks the intent under it too.
	s.mu.Lock()
	s.want.Store(false)
	s.retries, s.nextRetry = 0, time.Time{}
	s.meshRetry = time.Time{}
	// An old start failure means nothing once the user turned the VPN off.
	s.lastError = ""
	// The session is over: the next one starts with the rules.
	s.mode = configgen.ModeRules
	// Off is off, also on a trusted network: not a pause any more.
	s.endPauseLocked()
	s.mu.Unlock()
	s.syncWant()
	s.applyKillSwitch()
	s.opMu.Lock()
	defer s.opMu.Unlock()
	if s.want.Load() {
		// On was pressed again while this Off waited for its turn (Off
		// during a slow start, then On): the last press wins, and the VPN
		// that is up or coming up is not taken down only to be started
		// again.
		return nil
	}
	s.stopVPNOp()
	s.keepMeshOp()
	return nil
}

// VPNRevoked is called by the platform when it took the VPN interface away
// (Android: another VPN app took over, or the user disconnected this one
// in the system settings). The engine's interface is dead, so the VPN is
// off - the status must not go on saying "protected" - and the private
// network, which needs the same interface, stays down too until the user
// turns something on again: reopening it at once would undo what they did.
func (s *Service) VPNRevoked() error {
	s.mu.Lock()
	s.vpnRevoked = true
	s.mu.Unlock()
	return s.Stop()
}

// keepsIntent: the platforms whose core keeps the user's intent across its
// restarts (wantFile): the system services, and the macOS system extension,
// which is the core's home there as the service is on Windows.
func keepsIntent(p configgen.Platform) bool { return configgen.IsDesktop(p) || p == configgen.MacOS }

// syncWant keeps the user's intent on disk (see wantFile). Windows, Linux
// and macOS only (the service or the system extension outlives the app): on
// Android the system owns the VPN's life (its always-on setting), and a
// process it killed must not bring the VPN back the next time the app opens.
// It writes what want says when it runs, under wantMu, not what the caller
// stored: an Off pressed while an On was still writing the file (Start and
// Stop do not wait for each other here) leaves no file behind.
func (s *Service) syncWant() {
	if !keepsIntent(s.opts.Platform) {
		return
	}
	s.wantMu.Lock()
	defer s.wantMu.Unlock()
	on := s.want.Load()
	var err error
	if on {
		err = writeFile(s.path(wantFile), wantContent(s.opts.Platform))
	} else if err = os.Remove(s.path(wantFile)); errors.Is(err, os.ErrNotExist) {
		err = nil
	}
	if err != nil {
		log.Printf("service: remembering that the VPN is %s: %v", map[bool]string{true: "on", false: "off"}[on], err)
	}
}

// wantedBefore: the VPN was on when the last core stopped (see wantFile).
func (s *Service) wantedBefore() bool {
	if !keepsIntent(s.opts.Platform) {
		return false
	}
	path := s.path(wantFile)
	fi, err := os.Stat(path)
	if err != nil {
		return false
	}
	// No shutdown reaches the macOS system extension (the services call
	// ForgetIntentUnlessAutoConnect): an intent written before the Mac
	// started is one its restart ended, and auto-connect alone decides.
	if s.opts.Platform == configgen.MacOS {
		// The run of the system it was written in, where it says so: a
		// clock set after the start moves no boot id.
		data, _ := os.ReadFile(path)
		if written, ok := bootLine(data); ok {
			now, known := bootID()
			return !known || written == now
		}
		if boot, ok := bootTime(); ok && fi.ModTime().Before(boot) {
			return false
		}
	}
	return true
}

// wantContent is what wantFile holds: "on", and on macOS the run of the
// system it was written in (bootID).
func wantContent(p configgen.Platform) []byte {
	if p == configgen.MacOS {
		if id, ok := bootID(); ok {
			return []byte("on\nboot " + id + "\n")
		}
	}
	return []byte("on\n")
}

// bootLine is the boot id wantFile was written with, if any.
func bootLine(data []byte) (string, bool) {
	for _, line := range strings.Split(string(data), "\n") {
		if id, ok := strings.CutPrefix(strings.TrimSpace(line), "boot "); ok && id != "" {
			return id, true
		}
	}
	return "", false
}

// ForgetIntentUnlessAutoConnect drops wantFile when the computer shuts down
// and auto-connect is off: the setting says the VPN does not connect when
// the computer starts, and a restart of the computer is not a crash or an
// update of the core. Nothing else changes; Shutdown follows.
func (s *Service) ForgetIntentUnlessAutoConnect() {
	s.mu.Lock()
	auto := s.local.AutoConnect
	s.mu.Unlock()
	if auto {
		return
	}
	s.want.Store(false)
	s.syncWant()
}

// startMeshOp starts the private network alone. Caller holds opMu.
func (s *Service) startMeshOp() error {
	if s.opts.NoTunnel {
		return nil
	}
	s.mu.Lock()
	vpnCarries := s.engine != nil && configgen.MeshInVPN(s.opts.Platform)
	server, local := s.effLocked(), s.local
	if s.meshEng != nil || vpnCarries || server.Mesh.ControlURL == "" || !s.meshWantedLocked() {
		s.mu.Unlock()
		return nil
	}
	meshDir, meshKey := s.meshPathsLocked(local)
	s.meshKeyPath = meshKey
	s.mu.Unlock()
	config, err := s.buildMesh(server, local, meshDir, readKey(meshKey))
	if err == nil && s.serverMode.Load() {
		err = onlyPrivateNetwork(config)
	}
	var plain []byte
	if err == nil {
		plain, _ = s.buildMesh(server, local, meshDir, "")
	}
	if err == nil {
		var eng *engine.Engine
		eng, err = s.startBounded(s.meshAdapter(), func() (*engine.Engine, error) {
			return s.startMesh(s.opts.BaseContext, config)
		}, nil)
		if err == nil {
			ctx, cancel := context.WithCancel(context.Background())
			s.mu.Lock()
			s.meshError = ""
			s.meshRan.Store(false)
			if mesh := eng.Mesh(); mesh != nil {
				s.meshClient = mesh
				s.watchMesh(ctx, mesh)
			}
			s.meshEng, s.meshStop, s.meshConfig = eng, cancel, plain
			s.mu.Unlock()
			return nil
		}
	}
	s.mu.Lock()
	s.meshError = err.Error()
	s.mu.Unlock()
	return err
}

// buildMesh makes the config of the private network alone.
func (s *Service) buildMesh(server *contract.ServerConfig, local contract.LocalSettings, dir, key string) ([]byte, error) {
	// As for the VPN: an own route sing-box cannot build is left out, not
	// allowed to keep the private network down.
	local, _ = s.withoutBrokenRoutes(local, "")
	if s.serverMode.Load() {
		server = withoutBrokenRelayRoutes(server)
	}
	return s.opts.BuildMesh(configgen.Input{
		Server: server, Local: local, Platform: s.opts.Platform,
		StateDir: dir, MeshAuthKey: key, LogPath: s.opts.LogPath,
		SystemDNS: s.serverMode.Load(),
	})
}

// meshConfigNow is the config the private network would start with now,
// without the one-time key: comparable with meshConfig.
func (s *Service) meshConfigNow() ([]byte, error) {
	s.mu.Lock()
	server, local := s.effLocked(), s.local
	dir, _ := s.meshPathsLocked(local)
	s.mu.Unlock()
	return s.buildMesh(server, local, dir, "")
}

// watchMesh keeps s.mesh current until ctx ends. SubscribeTailscaleStatus
// blocks for the whole subscription, so it runs in its own goroutine. Once
// the node is signed in, the one-time key is no longer needed.
func (s *Service) watchMesh(ctx context.Context, mesh adapter.TailscaleEndpoint) {
	if s.serverMode.Load() {
		go s.askMesh(ctx, mesh, meshStatusEvery)
	}
	go func() {
		err := mesh.SubscribeTailscaleStatus(ctx, func(st *adapter.TailscaleEndpointStatus) {
			if ctx.Err() != nil {
				return
			}
			s.mesh.Store(st)
			if st != nil && st.BackendState == "Running" {
				s.meshRan.Store(true)
				s.mu.Lock()
				key := s.meshKeyPath
				s.mu.Unlock()
				if key != "" {
					_ = os.Remove(key)
				}
			}
		})
		if err != nil && ctx.Err() == nil {
			s.mu.Lock()
			s.meshError = "mesh status: " + err.Error()
			s.mu.Unlock()
		}
	}()
}

// meshStatusEvery is how often a server asks for the network's state.
const meshStatusEvery = 20 * time.Second

// meshNeedsLogin is the engine's state while it is not signed in: the
// network does not know this device, or no longer, or was not asked yet.
const meshNeedsLogin = "NeedsLogin"

// meshWantsKey tells what a server's network waits for while it is not up:
// a new key, when the network's own server has said so (it refused the key,
// asks for a login, or let this machine in before and does no longer), and
// why signing in did not work last. A server that was not reached yet says
// nothing about the key.
func (s *Service) meshWantsKey() (wants bool, why string) {
	st := s.mesh.Load()
	if st == nil || st.BackendState == "Running" || !s.serverMode.Load() {
		return false, ""
	}
	s.mu.Lock()
	client := s.meshClient
	s.mu.Unlock()
	var last engine.SignIn
	if client != nil {
		last = s.meshSignIn(client)
	}
	wants = st.BackendState == meshNeedsLogin &&
		(last.Refused || st.AuthURL != "" || s.meshRan.Load() || (st.Self != nil && st.Self.Expired))
	if wants && !last.Refused {
		// The server asks for a login; what failed on the way to it is over.
		return true, ""
	}
	return wants, last.Error
}

// askMesh keeps s.mesh current where nobody looks at it for hours: the
// engine reports a change of the network, and losing the network's own
// server is none, so a server cut off from it was "online" for good. A new
// subscription begins with the state as it is.
//
// A network that wants a new key after it ran is most likely one an
// administrator removed this server from: the relay is asked then, once,
// not at the next hourly refresh.
func (s *Service) askMesh(ctx context.Context, mesh adapter.TailscaleEndpoint, every time.Duration) {
	tick := time.NewTicker(every)
	defer tick.Stop()
	ran := false
	for {
		select {
		case <-ctx.Done():
			return
		case <-tick.C:
		}
		once, stop := context.WithTimeout(ctx, every)
		_ = mesh.SubscribeTailscaleStatus(once, func(st *adapter.TailscaleEndpointStatus) {
			if once.Err() == nil {
				s.mesh.Store(st)
				stop()
			}
		})
		stop()
		switch st := s.mesh.Load(); {
		case st == nil:
		case st.BackendState == "Running":
			ran = true
		case ran && st.BackendState == meshNeedsLogin:
			ran = false
			s.requestRefresh()
		}
	}
}

// stopMeshOp stops the private-network-only engine. Caller holds opMu.
func (s *Service) stopMeshOp() {
	s.mu.Lock()
	eng, stop := s.meshEng, s.meshStop
	s.meshEng, s.meshStop = nil, nil
	if eng != nil {
		s.meshClient = nil
	}
	s.mu.Unlock()
	if eng == nil {
		return
	}
	stop()
	s.mesh.Store(nil)
	s.closeEngine(eng, s.meshAdapter())
}

// keepMeshOp runs the private network alone exactly when it should:
// enrolled, not revoked, MeshAlways on and no VPN engine carrying it.
// Failed starts are retried with the connection backoff. Caller holds opMu.
func (s *Service) keepMeshOp() {
	s.mu.Lock()
	vpn := s.engine != nil && configgen.MeshInVPN(s.opts.Platform)
	running := s.meshEng != nil
	wanted := s.effLocked().Mesh.ControlURL != "" && s.meshWantedLocked()
	due := !s.opts.Now().Before(s.meshRetry)
	s.mu.Unlock()
	switch {
	case vpn:
		return
	case !wanted:
		s.stopMeshOp()
		return
	case running || !due:
		return
	}
	err := s.startMeshOp()
	s.mu.Lock()
	defer s.mu.Unlock()
	if err != nil {
		step := s.meshFails
		if step >= len(s.opts.RetryBackoff) {
			step = len(s.opts.RetryBackoff) - 1
		}
		s.meshRetry = s.opts.Now().Add(s.opts.RetryBackoff[step])
		s.meshFails++
		return
	}
	s.meshFails = 0
}

// meshWantedLocked: the private network runs when it is always-on, and on
// Windows also whenever the VPN is up or wanted (it lives in its own
// engine there). Caller holds s.mu.
func (s *Service) meshWantedLocked() bool {
	if s.vpnRevoked || s.machineCopied.Load() {
		return false
	}
	if s.local.MeshAlways {
		return true
	}
	return !configgen.MeshInVPN(s.opts.Platform) && (s.engine != nil || s.want.Load())
}

// keepMesh is keepMeshOp for the supervisor tick: it skips the tick when
// another engine operation is under way instead of waiting for it.
func (s *Service) keepMesh() {
	if !s.opMu.TryLock() {
		return
	}
	defer s.opMu.Unlock()
	s.keepMeshOp()
}

// Wanted reports the user's intent.
func (s *Service) Wanted() bool { return s.want.Load() }

func (s *Service) scheduleRetryLocked() {
	step := s.retries
	if step >= len(s.opts.RetryBackoff) {
		step = len(s.opts.RetryBackoff) - 1
	}
	s.nextRetry = s.opts.Now().Add(s.opts.RetryBackoff[step])
	s.retries++
}

func (s *Service) pokeSupervisor() {
	select {
	case s.wakeSup <- struct{}{}:
	default:
	}
}

// RunSupervisor keeps the tunnel up while the user wants it: it connects on
// start when auto-connect is on, and retries a failed or dropped connection
// with backoff, forever. It returns when ctx ends.
func (s *Service) RunSupervisor(ctx context.Context) {
	s.mu.Lock()
	auto := !s.opts.NoTunnel && (s.local.AutoConnect || s.wantedBefore()) && s.canConnectLocked()
	s.mu.Unlock()
	if auto {
		s.want.Store(true)
	}
	ticker := time.NewTicker(supervisorTick)
	defer ticker.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
		case <-s.wakeSup:
		}
		s.guard("supervisor", s.reportHold)
		s.guard("supervisor", s.pollWiFi)
		s.guard("supervisor", func() {
			s.noticeResume()
			s.applyKillSwitch()
			s.mu.Lock()
			paused := s.paused != ""
			s.mu.Unlock()
			if !s.want.Load() || paused {
				// Off means off, and a pause on a trusted Wi-Fi keeps the
				// VPN down: an engine still running here (whatever left
				// it) is stopped, unless an operation is under way.
				s.mu.Lock()
				stray := s.engine != nil
				s.mu.Unlock()
				if stray && s.opMu.TryLock() {
					s.mu.Lock()
					still := !s.want.Load() || s.paused != ""
					s.mu.Unlock()
					if still {
						s.stopVPNOp()
					}
					s.opMu.Unlock()
				}
				s.keepMesh()
				return
			}
			s.mu.Lock()
			due := s.engine == nil && s.canConnectLocked() && !s.opts.Now().Before(s.nextRetry)
			s.mu.Unlock()
			// Keep RDP reachable: while waiting for the next VPN attempt, and on
			// Windows next to a running VPN too.
			s.keepMesh()
			if !due {
				return
			}
			err := s.connect(true)
			s.mu.Lock()
			if err != nil {
				s.scheduleRetryLocked()
			} else {
				s.retries, s.nextRetry = 0, time.Time{}
			}
			s.mu.Unlock()
		})
		s.guard("supervisor", s.checkRoute)
		// A tick that itself took long (a slow start, a stuck stop) is not
		// a sleep: the pause is counted from its end.
		s.mu.Lock()
		s.lastTick = s.opts.Now().Round(0)
		s.mu.Unlock()
		if f := s.afterTick.Load(); f != nil {
			(*f)()
		}
	}
}

// onDefaultInterface debounces default-route changes and tells the failover
// controller to drop stale observations and reselect from the primary.
func (s *Service) onDefaultInterface(name string) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if name == s.netIface {
		return
	}
	back := s.netIface == "" && name != ""
	s.netIface = name
	// Another way out: the Wi-Fi may be another one (trusted.go). Not under
	// s.mu.
	go s.networkMayHaveChanged()
	if s.netTimer != nil {
		s.netTimer.Stop()
	}
	// A network that flips between interfaces is given time to settle; one
	// that came back after there was none is used as soon as it is up.
	delay := netSettle
	if back {
		delay = netBack
	}
	s.netTimer = time.AfterFunc(delay, s.NetworkChanged)
}

// How long after the last default-route change the routes are re-checked.
var (
	netSettle = 3 * time.Second
	netBack   = time.Second
)

// reportHold tells the platform (Options.OnHold) when the core starts or
// stops having, or wanting, a tunnel.
func (s *Service) reportHold() {
	if s.opts.OnHold == nil {
		return
	}
	s.mu.Lock()
	hold := s.engine != nil || s.meshEng != nil || (s.want.Load() && s.canConnectLocked()) ||
		(s.effLocked().Mesh.ControlURL != "" && s.meshWantedLocked()) ||
		// Paused on a trusted Wi-Fi: Android keeps the app running, or
		// nothing would bring the VPN back on the next network.
		(s.paused != "" && s.opts.Platform == configgen.Android)
	// Said again every few seconds: the platform also learns of tunnels on
	// its own (it opens them), and a change it saw and the core did not
	// report - a start that failed and was called off within one tick -
	// must not leave the two disagreeing for good.
	s.heldTicks++
	tell := s.held == nil || *s.held != hold || s.heldTicks >= holdRepeat
	if tell {
		s.held, s.heldTicks = &hold, 0
	}
	s.mu.Unlock()
	if tell {
		s.opts.OnHold(hold)
	}
}

// holdRepeat is how many supervisor ticks (seconds) pass before OnHold is
// told an unchanged state again.
const holdRepeat = 10

// supervisorTick is how often RunSupervisor looks at the VPN; tests make it
// shorter.
var supervisorTick = time.Second

// resumeGap is a pause between two supervisor ticks (they come every
// second) that can only be the computer or phone having slept.
const resumeGap = 20 * time.Second

// resumeSettle is how long after a wake the active route is checked: the
// network needs a moment to come back, and a check made before it has
// would fail for no reason of the route's.
var resumeSettle = 2 * time.Second

// noticeResume spots a wake from sleep by the wall clock having jumped
// between the end of one supervisor tick and the start of the next. The
// timers set before the sleep say nothing now: the active route is checked
// resumeSettle later (not at the next interval, which may be a minute
// away), and a start that was waiting for its retry is tried at once.
//
// Nothing known about the routes is dropped and nothing is reselected: a
// wake is not a network change (that one is reported by the platform and
// handled by NetworkChanged). A phone in doze wakes many times an hour, and
// a clock set forward by the network looks the same; each of those must
// cost one probe, not a full reselection from the primary, a log entry and
// the loss of what flap protection had learnt.
func (s *Service) noticeResume() {
	// Round(0) drops the monotonic reading, which may not advance in sleep.
	now := s.opts.Now().Round(0)
	s.mu.Lock()
	last := s.lastTick
	s.lastTick = now
	resumed := !last.IsZero() && now.Sub(last) > resumeGap
	ctrl, groups, eng := s.ctrl, s.groups, s.engine
	if resumed {
		// One attempt now; the backoff goes on from where it was.
		s.nextRetry, s.meshRetry = time.Time{}, time.Time{}
	}
	s.mu.Unlock()
	if resumed && eng != nil {
		eng.ForgetProbes()
	}
	if resumed {
		// Asleep at home, awake in a café: a trusted network's pause holds
		// no longer than until the network is read again.
		s.networkMayHaveChanged()
	}
	if resumed && ctrl != nil {
		ctrl.CheckAt(now.Add(resumeSettle))
		for _, l := range groups {
			l.ctrl.CheckAt(now.Add(resumeSettle))
		}
		s.poke()
	}
}

// connectionClosed is the traffic log's listener: a burst of connections
// through the active route, to several destinations, that all ended without
// a byte coming back, while nothing else answered through that route
// either, makes the controller check the route now instead of at its next
// interval (see failureWatch for what counts; the controller still wants
// two failed probes before it switches).
func (s *Service) connectionClosed(r traffic.Record) {
	if r.Network != "tcp" {
		return
	}
	s.mu.Lock()
	ctrl := s.ctrl
	s.mu.Unlock()
	if ctrl == nil || r.Path == "" || r.Path != ctrl.ActiveID() {
		return
	}
	received := func() int64 { return s.traffic.Received(r.Path) }
	if s.failures.note(s.opts.Now(), r.Dest, r.Down > 0, r.End.Sub(r.Start), received) {
		ctrl.ReportFailures()
		s.poke()
	}
}

// Reconnect applies changed configuration to a running VPN. On Windows the
// new engine takes over before the old one stops, so traffic does not
// pause; if that fails (or elsewhere) it stops and starts.
func (s *Service) Reconnect(ctx context.Context) error {
	// One operation from stop to start: an Off pressed meanwhile waits for
	// its turn and then finds the intent it set honoured, instead of slipping
	// in between the two halves and having the VPN come up after it.
	s.opMu.Lock()
	defer s.opMu.Unlock()
	s.mu.Lock()
	running := s.engine != nil
	s.mu.Unlock()
	if !running || s.stopping.Load() > 0 {
		// Nothing to restart: the VPN went off before this got its turn (the
		// supervisor starts it with the new configuration if it is wanted),
		// or Off was pressed and waits for its own turn.
		return nil
	}
	if s.opts.Platform == configgen.Windows && s.swapVPNOp() {
		return nil
	}
	s.stopVPNOp()
	if s.stopping.Load() > 0 {
		// Turned off while the old engine was stopping: leave it off.
		return nil
	}
	return s.connectOp(false)
}

// Pin fixes a route manually ("" returns to automatic selection over all
// routes) and saves the choice. A selected group gives way to the pin.
func (s *Service) Pin(ctx context.Context, routeID string) error {
	return s.choose(routeID, "")
}

// SelectGroup makes the VPN keep to a group of routes ("" returns to the
// automatic choice over all of them) and saves the choice; a pin gives way.
func (s *Service) SelectGroup(ctx context.Context, groupID string) error {
	return s.choose("", groupID)
}

// choose applies what the VPN uses - a pinned route, a group, or neither -
// to the running controller, then saves it.
func (s *Service) choose(routeID, groupID string) error {
	next := s.Settings()
	next.PinnedRoute, next.SelectedGroup = routeID, groupID
	// Everything that can refuse the choice comes before the running
	// controller is touched: a refusal must not leave it pinned (or
	// unpinned) while the settings say otherwise.
	for _, r := range next.ExtraRoutes {
		if r.ID == routeID {
			if problem := s.checks.problem(r); problem != "" {
				return fmt.Errorf("service: route %q cannot be used: %s", routeID, problem)
			}
		}
	}
	s.mu.Lock()
	err := s.validateLocked(next, nil)
	ctrl := s.ctrl
	eff := s.effLocked()
	s.mu.Unlock()
	if err != nil {
		return err
	}
	if ctrl != nil {
		if err := s.applyChoice(ctrl, next, eff); err != nil {
			return err
		}
		s.poke()
	}
	// Only the choice is written, into the settings as they are now: what
	// someone else changed meanwhile stays.
	return s.saveSettingsOnly(func(cur *contract.LocalSettings) error {
		cur.PinnedRoute, cur.SelectedGroup = routeID, groupID
		return nil
	})
}

// GroupByCountry makes a group of each country among the routes and puts
// the routes in them (contract.LocalSettings.GroupByCountry); the groups the
// user made stay as they are. The tunnel is not restarted: only the order of
// routes changes.
func (s *Service) GroupByCountry(ctx context.Context) error {
	return s.editSettings(ctx, func(next *contract.LocalSettings) error {
		// editSettings holds s.mu.
		eff := contract.Effective(s.relayLocked(), *next, s.deviceName())
		before := len(next.RouteGroups)
		var routes int
		for _, g := range next.RouteGroups {
			routes += len(g.Routes)
		}
		next.GroupByCountry(eff, newGroupID)
		after := 0
		for _, g := range next.RouteGroups {
			after += len(g.Routes)
		}
		if len(next.RouteGroups) == before && after == routes {
			return errUnchanged
		}
		return nil
	})
}

// newGroupID makes the id of a new group.
func newGroupID() string {
	var b [5]byte
	_, _ = cryptorand.Read(b[:])
	return "g-" + hex.EncodeToString(b[:])
}

// applyChoice gives a running controller the choice local makes: the
// ladder of its automatic choice (the selected group's, or all routes) and
// the pin. A pin goes first, so that a failed switch leaves the ladder as it
// was.
func (s *Service) applyChoice(ctrl *failover.Controller, local contract.LocalSettings, eff *contract.ServerConfig) error {
	ladder := controllerLadder(ctrl, local.ActiveLadder(eff))
	if local.PinnedRoute != "" {
		if err := ctrl.Pin(s.opts.Now(), local.PinnedRoute); err != nil {
			return err
		}
		return ctrl.SetLadder(ladder)
	}
	if err := ctrl.SetLadder(ladder); err != nil {
		return err
	}
	ctrl.Unpin()
	return nil
}

// controllerLadder is ladder without the routes the controller was not made
// with (an own route left out of the start because sing-box cannot build
// it); with none left, every route the controller has.
func controllerLadder(ctrl *failover.Controller, ladder []string) []string {
	var known []string
	for _, r := range ctrl.Snapshot().Routes {
		known = append(known, r.ID)
	}
	out := make([]string, 0, len(ladder))
	for _, id := range ladder {
		if slices.Contains(known, id) {
			out = append(out, id)
		}
	}
	if len(out) == 0 {
		return known
	}
	return out
}

// NetworkChanged is called by the platform when the network changes.
func (s *Service) NetworkChanged() {
	s.mu.Lock()
	ctrl, groups, eng := s.ctrl, s.groups, s.engine
	s.mu.Unlock()
	if eng != nil {
		eng.ForgetProbes()
	}
	for _, l := range groups {
		l.ctrl.NetworkChanged(s.opts.Now())
	}
	if ctrl != nil {
		ctrl.NetworkChanged(s.opts.Now())
		s.poke()
	}
}

func (s *Service) poke() {
	s.mu.Lock()
	wake := s.wake
	groups := s.groups
	s.mu.Unlock()
	pokeGroups(groups)
	if wake != nil {
		select {
		case wake <- struct{}{}:
		default:
		}
	}
}

// Status returns the state for the UI.
func (s *Service) Status() Status {
	// sing-box builds each own route once to say whether it can be used;
	// that is done here, not under the lock every other call waits for.
	for _, r := range s.Settings().ExtraRoutes {
		s.checks.problem(r)
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	st := Status{
		RouteCheckLimited: engine.CheckLimited(),
		Enrolled:          s.server != nil, Connected: s.engine != nil, LastError: s.lastError, Wanted: s.want.Load(),
		MeshOnly: s.meshEng != nil && s.engine == nil, MeshError: s.meshError,
		Blocking: s.ksApplied && s.ksOn && s.engine == nil, KillSwitchError: s.ksError,
		FailOpen: s.failOpen && s.engine != nil,
	}
	st.AdapterStuck = st.Wanted && !st.Connected && s.adapterStuck.Load() && s.stuck.any()
	st.NotRecovering = st.Wanted && s.notRecovering.Load()
	if s.engine != nil {
		st.DNSError = s.dnsError
		st.RouteTakenBy = s.routeTaken
	}
	if st.Wanted && !st.Connected {
		st.NextRetryAt = s.nextRetry
		st.Starting = s.starting.Load() > 0
	}
	eff := s.effLocked()
	st.Device = eff.Device
	st.CanConnect = s.canConnectLocked()
	st.Network = s.local.NetworkKind(s.relayLocked() != nil)
	st.Mode = string(s.mode)
	if s.mode == configgen.ModeRules {
		st.Mode = "rules"
	}
	if len(s.local.TrustedWiFi) > 0 {
		st.WiFi, st.WiFiError = s.wifiSSID, s.wifiErr
		st.WiFiOpen = s.wifiSSID != "" && s.wifiSec == wifi.SecurityOpen
		st.WiFiLockdown = s.lockdown
	}
	st.TrustedNetwork = s.paused
	st.Routes = s.routesLocked(eff)
	st.ServiceRoutes = s.serviceRoutesLocked()
	// The user's own sets (they work without a relay too), then the relay's.
	st.RuleSets = []RuleSetInfo{}
	for _, rs := range eff.RuleSets {
		source := RuleSetRelay
		if rs.Own {
			source = RuleSetOwn
		}
		st.RuleSets = append(st.RuleSets, RuleSetInfo{
			ID: rs.ID, Label: rs.Label, Action: rs.Action,
			Count: len(rs.DomainSuffixes) + len(rs.IPCIDRs) + len(rs.Apps), Enabled: s.local.RuleSetEnabled(rs),
			Route: s.local.SetRoute(rs), Group: s.local.SetGroup(rs), Source: source,
		})
	}
	if s.ctrl != nil {
		st.Failover = s.ctrl.Snapshot()
	}
	st.Groups = s.groupStatesLocked()
	st.SelectedGroup = s.local.SelectedGroup
	st.StateReset = s.stateReset
	st.ServerMode, st.MachineCopied = s.serverMode.Load(), s.machineCopied.Load()
	st.CrashReports = int(s.crashReports.Load())
	st.CrashReportNewest, _ = s.crashNewest.Load().(string)
	return st
}

// Traffic returns connection records newer than since and the route events.
func (s *Service) Traffic(since uint64) ([]traffic.Record, []failover.Event) {
	s.eventsMu.Lock()
	events := append([]failover.Event(nil), s.events...)
	s.eventsMu.Unlock()
	return s.traffic.Since(since), events
}

func (s *Service) addEvent(e failover.Event) {
	s.eventsMu.Lock()
	defer s.eventsMu.Unlock()
	s.events = append(s.events, e)
	if over := len(s.events) - maxEvents; over > 0 {
		s.events = append([]failover.Event(nil), s.events[over:]...)
	}
}

// Mesh lists the devices of the private network: this device first, then
// online devices before offline ones.
func (s *Service) Mesh() MeshInfo {
	s.mu.Lock()
	base := MeshInfo{State: "stopped", Devices: []Device{}}
	eff := s.effLocked()
	base.Network = s.local.NetworkKind(s.relayLocked() != nil)
	base.ControlURL = eff.Mesh.ControlURL
	base.Folders, base.FolderSource, base.RelayFolders = s.foldersLocked()
	s.mu.Unlock()
	st := s.mesh.Load()
	if st == nil {
		return base
	}
	info := base
	info.State, info.AuthURL = st.BackendState, st.AuthURL
	info.NeedsKey, info.SignInError = s.meshWantsKey()
	info.Name = st.NetworkName
	if info.Name == "" {
		info.Name = strings.TrimSuffix(st.MagicDNSSuffix, ".")
	}
	if st.Self != nil {
		info.Online = st.Self.Online
		info.Devices = append(info.Devices, device(st.Self, true))
	}
	var peers []Device
	for _, g := range st.UserGroups {
		for _, p := range g.Peers {
			peers = append(peers, device(p, false))
		}
	}
	sort.SliceStable(peers, func(i, j int) bool {
		if peers[i].Online != peers[j].Online {
			return peers[i].Online
		}
		return peers[i].Name < peers[j].Name
	})
	info.Devices = append(info.Devices, peers...)
	return info
}

func device(p *adapter.TailscalePeer, self bool) Device {
	name := p.HostName
	dns := strings.TrimSuffix(p.DNSName, ".")
	if dns != "" {
		name = strings.SplitN(dns, ".", 2)[0]
	}
	ips := append([]string{}, p.TailscaleIPs...)
	return Device{Name: name, DNSName: dns, OS: p.OS, IPs: ips, Online: self || p.Online, Self: self, LastSeen: p.LastSeen}
}

// Ping reports the path to a peer: direct, peer relay or DERP region.
func (s *Service) Ping(ctx context.Context, ip string) (PathInfo, error) {
	s.mu.Lock()
	client := s.meshClient
	s.mu.Unlock()
	if client == nil {
		return PathInfo{}, errors.New("service: not connected")
	}
	return pingPeer(ctx, client, ip, pingTimeout)
}

// pingTimeout leaves room for the first contact through a relay (the path
// is set up on the first packets).
const pingTimeout = 8 * time.Second

// pingPeer returns the first successful disco ping, or the last error when
// none succeeds in time. StartTailscalePing keeps pinging once a second
// until its context ends and then returns that context's error, so it runs
// in the background and only its results count.
func pingPeer(ctx context.Context, client adapter.TailscaleEndpoint, ip string, timeout time.Duration) (PathInfo, error) {
	ctx, cancel := context.WithTimeout(ctx, timeout)
	defer cancel()
	results := make(chan PathInfo, 16)
	done := make(chan error, 1)
	go func() {
		done <- client.StartTailscalePing(ctx, ip, func(r *adapter.TailscalePingResult) {
			info := PathInfo{LatencyMs: r.LatencyMs, Direct: r.IsDirect, Error: r.Error}
			switch {
			case r.PeerRelay != "":
				info.Relay = "peer:" + r.PeerRelay
			case !r.IsDirect && r.DERPRegionCode != "":
				info.Relay = "derp:" + r.DERPRegionCode
			}
			select {
			case results <- info:
			default:
			}
		})
	}()
	last := PathInfo{Error: "timeout"}
	for {
		select {
		case info := <-results:
			if info.Error == "" {
				return info, nil
			}
			last = info
		case err := <-done:
			// Ended on its own before the deadline: a real failure (bad
			// address, mesh not running).
			if ctx.Err() == nil && err != nil {
				return PathInfo{}, err
			}
			return last, nil
		case <-ctx.Done():
			return last, nil
		}
	}
}

// RDPStatus, AllowRDP, DisallowRDP and CloseBuiltinRDP back the "Allow
// connections to this PC" switch (T1).
func (s *Service) RDPStatus(ctx context.Context, user string) (rdp.Status, error) {
	st, err := s.opts.RDP.Status(ctx, user)
	if err == nil && user != "" && st.UserAllowed {
		// Peers are told who to sign in as (PeerInfo).
		s.rememberRDPUser(user)
	}
	return st, err
}
func (s *Service) AllowRDP(ctx context.Context, user string) error {
	err := s.opts.RDP.Allow(ctx, user)
	if err == nil {
		s.rememberRDPUser(user)
	}
	return err
}
func (s *Service) DisallowRDP(ctx context.Context) error     { return s.opts.RDP.Disallow(ctx) }
func (s *Service) CloseBuiltinRDP(ctx context.Context) error { return s.opts.RDP.CloseBuiltin(ctx) }

// writeFile replaces a file atomically with owner-only permissions.
func writeFile(path string, data []byte) error {
	tmp := path + ".tmp"
	f, err := os.OpenFile(tmp, os.O_CREATE|os.O_TRUNC|os.O_WRONLY, 0o600)
	if err != nil {
		return err
	}
	_, werr := f.Write(data)
	// On the disk before the rename: a power cut right after a save must not
	// leave a settings file of zeros that stops the core at its next start.
	serr := f.Sync()
	if cerr := f.Close(); werr == nil {
		werr = cerr
	}
	if werr == nil {
		werr = serr
	}
	if werr != nil {
		_ = os.Remove(tmp)
		return werr
	}
	return os.Rename(tmp, path)
}

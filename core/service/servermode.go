package service

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"os"
	"path/filepath"
	"reflect"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/panel"
)

// Server mode: the private network and nothing else (docs/server.md).
//
// A server is reached over the network it stands in: a VPN that takes the
// default route cuts its SSH and its web panel off, and the kill switch's
// forward chain cuts off every virtual machine behind it. So on a server
// neither can happen, whoever asks: a settings file from another install, a
// damaged one (whose defaults are "connect automatically" and "kill switch
// on"), the relay's new config, an older intent to have the VPN on, or a
// call of the local API.
//
// What holds it (each alone would do):
//   - the mode is a file of its own in the state folder, not a setting: no
//     call turns it off, and an update or a restart finds it there;
//   - the service has no kill switch, no owner of the default route to
//     watch and no Wi-Fi to follow (serverOptions);
//   - the settings that would start a VPN are held off (serverSettings) and
//     a request to change anything about one is refused (ErrServerMode);
//   - the one place that starts a VPN engine refuses (startEngineOp), and
//     the private network's config is checked before it runs
//     (onlyPrivateNetwork).

// The mode is the machine's own: no config of the relay takes it away, and one
// that calls this device a server gives it to an install that did not have it
// (serverConfig).

// serverModeFile marks a state folder as a server's.
const serverModeFile = "server-mode"

// serverModeText is what serverModeFile holds, for a person who finds it.
const serverModeText = "This Nearspan is a server install: the private network only.\n" +
	"It never starts a VPN or a kill switch and leaves the default route and the system's DNS alone.\n"

// ErrServerMode: a server install has no VPN to turn on.
var ErrServerMode = errors.New("service: this is a server install: it runs the private network only and has no VPN")

// loadServerMode reports whether this state folder is a server's, making it
// one when asked to. A mark that is there but cannot be read counts: a disk
// error must not give a server a VPN.
func loadServerMode(stateDir string, asked bool) (bool, error) {
	path := filepath.Join(stateDir, serverModeFile)
	_, err := os.Lstat(path)
	if err == nil {
		return true, nil
	}
	if !errors.Is(err, os.ErrNotExist) {
		log.Printf("service: %s: %v; taken as a server install", serverModeFile, err)
		return true, nil
	}
	if !asked {
		return false, nil
	}
	if err := writeFile(path, []byte(serverModeText)); err != nil {
		return false, fmt.Errorf("service: the server mode could not be saved: %w", err)
	}
	return true, nil
}

// savedAsServer: the relay's config kept in this folder calls the device a
// server.
func savedAsServer(stateDir string) bool {
	data, err := os.ReadFile(filepath.Join(stateDir, serverFile))
	if err != nil {
		return false
	}
	cfg, err := contract.Parse(data)
	return err == nil && cfg.Device.Kind == contract.DeviceServer
}

// serverConfig makes this install a server for good when the relay's config
// calls it one: the relay let it in as a server, with a server's rights, and
// a VPN on it is what neither side expects. An ordinary install does not
// name the server mode to the relay and gets no such config; this holds
// whatever the relay sends. On a phone, where the private network is a VPN
// tunnel, the config is refused.
func (s *Service) serverConfig(cfg *contract.ServerConfig) error {
	if cfg.Device.Kind != contract.DeviceServer || s.serverMode.Load() {
		return nil
	}
	if err := checkServerPlatform(s.opts.Platform); err != nil {
		return err
	}
	// The mark first: from here on every start is a server's.
	if _, err := loadServerMode(s.opts.StateDir, true); err != nil {
		return err
	}
	log.Print("service: the relay calls this device a server: the private network only from now on, no VPN")
	s.serverMode.Store(true)
	s.mu.Lock()
	s.local = serverSettings(s.local)
	data, err := json.MarshalIndent(s.local, "", "  ")
	if err == nil {
		err = writeFile(s.path(localFile), data)
	}
	s.mu.Unlock()
	// Whatever ran is stopped, and the kill switch comes off.
	return errors.Join(err, s.Stop(), s.keepMachine())
}

// serverOptions takes away what lets the core change the system beyond its
// own private network adapter.
func serverOptions(o Options) Options {
	o.KillSwitch, o.KillSwitchHeld = nil, nil
	o.RouteOwner = nil
	o.WiFi = nil
	return o
}

// serverSettings is local as a server runs it: the private network always
// on, and nothing that starts or guards a VPN.
func serverSettings(local contract.LocalSettings) contract.LocalSettings {
	local.MeshAlways = true
	local.AutoConnect, local.KillSwitch = false, false
	local.TrustedWiFi = nil
	return local
}

// wantsVPN: these settings ask a server for what it does not have.
func wantsVPN(local contract.LocalSettings) bool {
	return local.AutoConnect || local.KillSwitch || !local.MeshAlways || len(local.TrustedWiFi) > 0
}

// changesVPN: next differs from current in something about a VPN: its rules,
// routes, order and protection. A server has none of it; what is left to
// change is the updates, the statistics, the private network and how its
// devices are listed.
func changesVPN(current, next contract.LocalSettings) bool {
	return !reflect.DeepEqual(vpnSettings(current), vpnSettings(next))
}

// vpnSettings are the settings about a VPN by name, without the empty ones
// (an empty list and none are the same).
func vpnSettings(l contract.LocalSettings) map[string]any {
	l.UpdateChannel, l.StatisticsEnabled, l.StatisticsAsked, l.ServerReports = "", false, "", nil
	l.Network = nil
	l.FolderSource, l.Folders, l.DeviceMarks, l.DeviceGroups = "", nil, nil, nil
	set := map[string]any{}
	data, err := json.Marshal(l)
	if err == nil {
		err = json.Unmarshal(data, &set)
	}
	if err != nil {
		log.Printf("service: settings: %v", err)
	}
	for name, value := range set {
		switch v := value.(type) {
		case nil:
			delete(set, name)
		case []any:
			if len(v) == 0 {
				delete(set, name)
			}
		case map[string]any:
			if len(v) == 0 {
				delete(set, name)
			}
		}
	}
	return set
}

// defaultSettings are the settings of a fresh install of this kind.
func (s *Service) defaultSettings() contract.LocalSettings {
	if s.serverMode.Load() {
		return serverSettings(contract.DefaultLocalSettings())
	}
	return contract.DefaultLocalSettings()
}

// onlyPrivateNetwork refuses a config that would do more to a server than
// give it the private network's adapter: take in the system's traffic (any
// inbound: a tun adapter, a proxy), go through an exit node, take routes to
// other networks from its devices (one that announces the server's own LAN
// would pull its SSH into the private network) or announce some itself. The
// generator makes no such config for Linux; this is for the day it does.
func onlyPrivateNetwork(config []byte) error {
	var c struct {
		Inbounds  []json.RawMessage `json:"inbounds"`
		Services  []json.RawMessage `json:"services"`
		Endpoints []struct {
			Type              string   `json:"type"`
			AcceptRoutes      bool     `json:"accept_routes"`
			ExitNode          string   `json:"exit_node"`
			AdvertiseRoutes   []string `json:"advertise_routes"`
			AdvertiseExitNode bool     `json:"advertise_exit_node"`
		} `json:"endpoints"`
	}
	if err := json.Unmarshal(config, &c); err != nil {
		return fmt.Errorf("service: the private network's config: %w", err)
	}
	if len(c.Inbounds) > 0 || len(c.Services) > 0 {
		return fmt.Errorf("%w: its config takes in the system's traffic", ErrServerMode)
	}
	for _, e := range c.Endpoints {
		if e.Type != "tailscale" || e.AcceptRoutes || e.ExitNode != "" || len(e.AdvertiseRoutes) > 0 || e.AdvertiseExitNode {
			return fmt.Errorf("%w: its config changes more routes than the private network's own", ErrServerMode)
		}
	}
	return nil
}

// LeaveNetworks takes this device out of every private network it is in:
// the relay is forgotten (LeaveRelay) and so is a network of its own
// (Headscale, Tailscale), with this device's node in each. The own routes
// and the other settings stay. listed: the relay still lists this device,
// and only its administrator removes it; the relay was not reached or is too
// old to be told. A Headscale of the person's own always keeps its entry.
func (s *Service) LeaveNetworks(ctx context.Context) (listed bool, err error) {
	s.enroll.applying.Lock()
	s.noteLeft()
	s.enroll.applying.Unlock()
	listed = s.tellRelayLeaving(ctx)
	s.enroll.applying.Lock()
	defer s.enroll.applying.Unlock()
	return listed, s.leaveNetworks(ctx)
}

// leaveLimit is how long the relay may take to hear that a server leaves:
// leaving never waits for a relay that is gone.
const leaveLimit = 15 * time.Second

// tellRelayLeaving asks the relay to remove this server and reports whether
// it is still listed there. A copy says nothing: its token is the original's.
func (s *Service) tellRelayLeaving(ctx context.Context) (listed bool) {
	s.enroll.mu.Lock()
	device := s.enroll.device
	s.enroll.mu.Unlock()
	if !s.serverMode.Load() || device == nil || s.machineCopied.Load() {
		return false
	}
	client, err := s.panelClient(device.PanelBase, device.endpoints())
	if err == nil {
		ctx, cancel := context.WithTimeout(ctx, leaveLimit)
		defer cancel()
		err = client.Leave(ctx, device.Token)
	}
	if err == nil || errors.Is(err, panel.ErrRevoked) {
		return false
	}
	log.Printf("service: the relay was not told that this server leaves: %v", err)
	return true
}

// leaveNetworks is LeaveNetworks on this machine alone, for a caller that
// holds enroll.applying.
func (s *Service) leaveNetworks(ctx context.Context) error {
	errs := []error{s.leaveRelay(ctx)}
	errs = append(errs, s.editSettings(ctx, func(next *contract.LocalSettings) error {
		if next.Network == nil {
			return errUnchanged
		}
		next.Network = nil
		return nil
	}))
	errs = append(errs, s.removeOwnNodes())
	if s.serverMode.Load() {
		// Nothing is left that a copy of this machine could share with it.
		errs = append(errs, s.keepMachine())
	}
	return errors.Join(errs...)
}

// removeOwnNodes deletes this device's nodes in private networks of the
// person's own. Their engine is stopped already: the network left the
// settings (editSettings).
func (s *Service) removeOwnNodes() error {
	dirs, _ := filepath.Glob(s.path("mesh-headscale-*"))
	var errs []error
	for _, dir := range append(dirs, s.path("mesh-tailscale")) {
		errs = append(errs, os.RemoveAll(dir))
	}
	return errors.Join(errs...)
}

// checkServerPlatform: only a desktop core has the private network on an
// adapter of its own. On a phone it is a VPN tunnel, which a server must
// never open.
func checkServerPlatform(p configgen.Platform) error {
	if configgen.MeshInVPN(p) {
		return fmt.Errorf("service: no server mode on %s", p)
	}
	return nil
}

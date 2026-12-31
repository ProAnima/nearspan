package service

import (
	"context"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
)

// ErrNoRoutes: nothing to connect through yet (no relay, no own server).
var ErrNoRoutes = errors.New("service: add a server first (a relay code or a link)")

// deviceName names this device where the relay has not (a device without
// a relay joins its private network under this name).
func (s *Service) deviceName() string {
	if s.opts.DeviceName != "" {
		return s.opts.DeviceName
	}
	if h, err := os.Hostname(); err == nil && h != "" {
		return strings.ToLower(h)
	}
	return "device"
}

// relayLocked is the relay's config while it counts: a relay that revoked
// this device no longer gives it routes or a private network (the user's
// own routes keep working). Caller holds s.mu.
func (s *Service) relayLocked() *contract.ServerConfig {
	if s.relayRevoked.Load() {
		return nil
	}
	return s.server
}

// effLocked is the config this device runs: the relay's, or its own.
// Caller holds s.mu.
func (s *Service) effLocked() *contract.ServerConfig {
	return contract.Effective(s.relayLocked(), s.local, s.deviceName())
}

// canConnectLocked: there is a route to connect through (never on a server,
// whose relay's routes only carry the private network's own traffic).
// Caller holds s.mu.
func (s *Service) canConnectLocked() bool {
	return !s.serverMode.Load() && len(s.local.LadderIDs(s.effLocked())) > 0
}

// meshPathsLocked is where a private network keeps its node state and its
// one-time key. Each network has its own (switching back keeps the node);
// the relay's stays where it always was. Caller holds s.mu.
func (s *Service) meshPathsLocked(local contract.LocalSettings) (dir, key string) {
	switch local.NetworkKind(s.relayLocked() != nil) {
	case contract.NetworkHeadscale:
		sum := sha256.Sum256([]byte(strings.TrimRight(local.Network.ControlURL, "/")))
		dir = s.path("mesh-headscale-" + hex.EncodeToString(sum[:4]))
	case contract.NetworkTailscale:
		dir = s.path("mesh-tailscale")
	default:
		return s.path(meshStateDir), s.path(meshKeyFile)
	}
	return dir, filepath.Join(dir, "auth.key")
}

func readKey(path string) string {
	if path == "" {
		return ""
	}
	data, err := os.ReadFile(path)
	if err != nil {
		return ""
	}
	return strings.TrimSpace(string(data))
}

// routesLocked lists the ladder in the user's order. Caller holds s.mu.
func (s *Service) routesLocked(eff *contract.ServerConfig) []RouteInfo {
	byID := map[string]RouteInfo{}
	for _, r := range eff.Routes {
		var head struct {
			Type string `json:"type"`
		}
		_ = json.Unmarshal(r.Outbound, &head)
		byID[r.ID] = RouteInfo{ID: r.ID, Label: r.Label, Protocol: head.Type}
	}
	for _, r := range s.local.ExtraRoutes {
		info := RouteInfo{ID: r.ID, Label: r.Label, Custom: true, Source: SubscriptionID(r.Source)}
		if parsed, err := r.Route(); err == nil {
			info.Protocol = parsed.Protocol()
			info.TCPOnly = r.TCPOnly(parsed.Outbound)
		}
		// Only what is known already: nothing is built under the lock.
		info.Error, _ = s.checks.known(r)
		byID[r.ID] = info
	}
	ids := s.local.LadderIDs(eff)
	out := make([]RouteInfo, 0, len(ids))
	for _, id := range ids {
		if r, ok := byID[id]; ok {
			r.Country = s.local.RouteCountry(eff, id)
			if g := s.local.GroupOf(id); g != nil {
				r.Group = g.ID
			}
			out = append(out, r)
		}
	}
	return out
}

// SetNetwork joins this device to a private network: the relay's, the
// user's own Headscale or the official Tailscale (or none). authKey, when
// given, is that network's one-time or reusable key; without one Tailscale
// asks for a sign-in in the browser (Mesh().AuthURL).
func (s *Service) SetNetwork(ctx context.Context, n contract.Network, authKey string) error {
	if s.serverMode.Load() {
		// A join of a relay that is on its way must not come on top of this.
		s.enroll.applying.Lock()
		defer s.enroll.applying.Unlock()
		s.noteLeft()
	}
	if s.machineCopied.Load() {
		// A copied server joins as itself: with a key, and with nothing of
		// the machine it was copied from.
		if n.Kind == contract.NetworkRelay || strings.TrimSpace(authKey) == "" {
			return ErrMachineCopied
		}
		if err := s.forgetOriginal(ctx); err != nil {
			return err
		}
	}
	next := s.Settings()
	n.ControlURL = strings.TrimRight(strings.TrimSpace(n.ControlURL), "/")
	nn := n
	next.Network = &nn
	s.mu.Lock()
	enrolled := s.relayLocked() != nil
	err := s.validateLocked(next, nil)
	_, key := s.meshPathsLocked(next)
	s.mu.Unlock()
	if err != nil {
		return err
	}
	if n.Kind == contract.NetworkRelay && !enrolled {
		return errors.New("service: the relay's network needs the device enrolled with a code first")
	}
	authKey = strings.TrimSpace(authKey)
	if authKey != "" {
		if s.serverMode.Load() {
			// As in enrollNow: the identity is this machine's as it is now.
			if err := s.keepMachine(); err != nil {
				return err
			}
		}
		if err := os.MkdirAll(filepath.Dir(key), 0o700); err != nil {
			return err
		}
		if err := writeFile(key, []byte(authKey)); err != nil {
			return err
		}
	}
	s.mu.Lock()
	before := s.effLocked().Mesh
	s.mu.Unlock()
	if err := s.UpdateSettings(ctx, next); err != nil {
		return err
	}
	s.mu.Lock()
	same := s.effLocked().Mesh == before
	connected := s.engine != nil
	s.mu.Unlock()
	if authKey != "" && same {
		// The same network with a new key (it asked to sign in again): the
		// settings did not change, so restart it to use the key.
		s.opMu.Lock()
		s.stopMeshOp()
		s.opMu.Unlock()
		if connected && configgen.MeshInVPN(s.opts.Platform) {
			return s.Reconnect(ctx)
		}
		s.pokeSupervisor()
	}
	return nil
}

// foldersLocked picks the device folders: the relay's when it has some and
// the user did not choose their own, else the user's. Caller holds s.mu.
func (s *Service) foldersLocked() (folders []contract.Folder, source string, relayHas bool) {
	relay := s.relayLocked()
	relayHas = relay != nil && len(relay.DeviceFolders) > 0
	source = s.local.FolderSource
	if source == "" {
		source = "local"
		if relayHas {
			source = "relay"
		}
	}
	if source == "relay" && relayHas {
		folders = relay.DeviceFolders
	} else {
		source = "local"
		folders = s.local.Folders
	}
	if folders == nil {
		folders = []contract.Folder{}
	}
	return folders, source, relayHas
}

// LeaveRelay forgets the relay: its config, this device's token and its
// private network node. The device goes on with its own routes (and its own
// Headscale or Tailscale, if chosen); a VPN with nothing left to go through
// is turned off. A new code enrolls it again from scratch.
func (s *Service) LeaveRelay(ctx context.Context) error {
	s.enroll.applying.Lock()
	defer s.enroll.applying.Unlock()
	s.noteLeft()
	return s.leaveRelay(ctx)
}

// noteLeft makes an enrollment that is on its way void. Caller holds
// enroll.applying.
func (s *Service) noteLeft() {
	s.enroll.mu.Lock()
	s.enroll.left++
	s.enroll.mu.Unlock()
}

// leaveRelay is LeaveRelay for a caller that holds enroll.applying.
func (s *Service) leaveRelay(ctx context.Context) error {
	s.enroll.mu.Lock()
	s.enroll.device, s.enroll.revoked, s.enroll.refreshErr = nil, false, ""
	s.enroll.lastAnswer = time.Time{}
	s.enroll.mu.Unlock()
	s.relayRevoked.Store(false)

	s.mu.Lock()
	prevEff := s.effLocked()
	prev := s.local
	next := s.local
	if next.Network != nil && next.Network.Kind == contract.NetworkRelay {
		next.Network = nil
	}
	if next.FolderSource == "relay" {
		next.FolderSource = ""
	}
	if next.PinnedRoute != "" && !slices.Contains(next.LadderIDs(&contract.ServerConfig{}), next.PinnedRoute) {
		next.PinnedRoute = ""
	}
	s.server = nil
	s.local = next
	nextEff := s.effLocked()
	connected := s.engine != nil
	ready := s.canConnectLocked()
	s.mu.Unlock()

	// Route reports belonged to the relay: none are kept or sent any more.
	s.disableReports()
	var errs []error
	for _, name := range []string{serverFile, deviceFile, meshKeyFile} {
		if err := os.Remove(s.path(name)); err != nil && !errors.Is(err, os.ErrNotExist) {
			errs = append(errs, err)
		}
	}
	if data, err := json.MarshalIndent(next, "", "  "); err == nil {
		errs = append(errs, writeFile(s.path(localFile), data))
	}
	// The relay's mesh node goes too: its identity belonged to the relay.
	s.opMu.Lock()
	if prevEff.Mesh != nextEff.Mesh {
		s.stopMeshOp()
	}
	s.opMu.Unlock()
	errs = append(errs, os.RemoveAll(s.path(meshStateDir)), os.MkdirAll(s.path(meshStateDir), 0o700))
	s.pokeSupervisor()
	switch {
	case !ready && (connected || s.want.Load()):
		// Nothing left to go through: off. Also when the VPN was held with
		// no engine (the relay had revoked this device): the intent goes
		// too, or a route added later would connect with no press, and
		// after a restart through wantFile.
		errs = append(errs, s.Stop())
	case connected && s.tunnelChanges(prevEff, nextEff, prev, next):
		errs = append(errs, s.Reconnect(ctx))
	}
	return errors.Join(errs...)
}

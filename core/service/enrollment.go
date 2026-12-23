package service

import (
	"context"
	"crypto/rand"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"os"
	"slices"
	"strings"
	"sync"
	"time"

	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/panel"
)

const (
	deviceFile      = "device.json"
	refreshInterval = time.Hour
)

// deviceState is this device's panel identity; the token is a secret.
// Mirrors and Ingress are the panel's other addresses from its latest config
// (before the first one, the enrollment link's via addresses), so a restart
// can still reach a panel whose own address is blocked.
type deviceState struct {
	PanelBase string   `json:"panel_base"`
	Mirrors   []string `json:"mirrors,omitempty"`
	Ingress   []string `json:"ingress,omitempty"`
	ID        string   `json:"id"`
	Name      string   `json:"name"`
	Token     string   `json:"token"`
}

func (d deviceState) endpoints() panel.Endpoints {
	return panel.Endpoints{Mirrors: d.Mirrors, Ingress: d.Ingress}
}

// EnrollRequest is what the person gave to enroll this device.
type EnrollRequest struct {
	// Server is the relay's address as typed: a host, host:port or base URL.
	Server string
	// Code is the one-time connection key.
	Code string
	// Name names the device; empty uses Options.DeviceName or the host name.
	Name string
	// Via are the ingress addresses of the enrollment link (host:port).
	Via []string
}

var (
	// ErrCodeRequired: the connection key is empty.
	ErrCodeRequired = errors.New("the connection key is required")
	// ErrInvalidVia: a via address of the link is not host:port.
	ErrInvalidVia = errors.New("a via address is not a valid host:port")
)

// EnrollmentInfo is the non-secret part shown to the UI.
type EnrollmentInfo struct {
	PanelBase    string    `json:"panel_base"`
	DeviceID     string    `json:"device_id"`
	Revoked      bool      `json:"revoked"`
	LastRefresh  time.Time `json:"last_refresh,omitempty"`
	RefreshError string    `json:"refresh_error,omitempty"`
	// LastAnswer is when the relay last answered this device, with a config
	// or a refusal, since the core started; LastRefresh is when it was asked.
	LastAnswer time.Time `json:"last_answer,omitzero"`
	// Join is what a server does with the key left for it in a file
	// (joinfile.go); nil: there is none.
	Join *JoinStatus `json:"join,omitempty"`
}

type enrollment struct {
	mu          sync.Mutex
	device      *deviceState
	revoked     bool
	lastRefresh time.Time
	lastAnswer  time.Time
	refreshErr  string
	refreshing  sync.Mutex
	// joining: one enrollment at a time.
	joining sync.Mutex
	// applying is held while an answer of the relay is put to use and while
	// this device leaves; it is taken after joining or refreshing, never held
	// while the relay is waited for. Whoever holds it looks first whether the
	// answer still concerns this device: the relay may have been left, or
	// joined anew, meanwhile.
	applying sync.Mutex
	// left counts the times this device left its networks.
	left uint64
	// request is the enrollment that is being repeated (joinRequest). Its
	// fields are guarded by joining.
	request struct{ base, code, id string }
	kick    chan struct{}
}

// ErrLeft: this device left its networks while it was joining one.
var ErrLeft = errors.New("service: this machine left its networks while it was joining")

// joinRequest is the random text a server sends with this key at this relay
// until it has joined: when only the answer was lost, the relay sees that the
// same machine asks again (panel.Client.Request). Caller holds joining.
func (s *Service) joinRequest(base, code string) string {
	r := &s.enroll.request
	if r.id == "" || r.base != base || r.code != code {
		var id [24]byte
		if _, err := rand.Read(id[:]); err != nil {
			return ""
		}
		r.base, r.code, r.id = base, code, base64.RawURLEncoding.EncodeToString(id[:])
	}
	return r.id
}

// serverName is a name the relay takes: it keeps Latin letters and digits,
// and a host name may have none.
func serverName(name string) string {
	if strings.ContainsFunc(name, func(c rune) bool {
		return c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z' || c >= '0' && c <= '9'
	}) {
		return name
	}
	var id [3]byte
	_, _ = rand.Read(id[:])
	return "server-" + hex.EncodeToString(id[:])
}

// PanelClient builds the panel API client; tests replace it.
type PanelClient func(base string, ep panel.Endpoints) (*panel.Client, error)

func (s *Service) panelClient(base string, ep panel.Endpoints) (*panel.Client, error) {
	client, err := func() (*panel.Client, error) {
		if s.opts.Panel != nil {
			return s.opts.Panel(base, ep)
		}
		return panel.New(base, ep)
	}()
	if err != nil {
		return nil, err
	}
	client.Server = s.serverMode.Load()
	return client, nil
}

// panelEndpoints are the endpoints a config carries (none when it has no
// "panel").
func panelEndpoints(cfg *contract.ServerConfig) (mirrors, ingress []string) {
	if cfg == nil || cfg.Panel == nil {
		return nil, nil
	}
	return cfg.Panel.Mirrors, cfg.Panel.Ingress
}

// keepPanelEndpoints stores the panel endpoints of a config the panel just
// sent; a new config replaces the previous ones, also with none.
func (s *Service) keepPanelEndpoints(cfg *contract.ServerConfig) error {
	mirrors, ingress := panelEndpoints(cfg)
	s.enroll.mu.Lock()
	defer s.enroll.mu.Unlock()
	if s.enroll.device == nil {
		return nil
	}
	if slices.Equal(s.enroll.device.Mirrors, mirrors) && slices.Equal(s.enroll.device.Ingress, ingress) {
		return nil
	}
	next := *s.enroll.device
	next.Mirrors, next.Ingress = mirrors, ingress
	data, err := json.MarshalIndent(next, "", "  ")
	if err != nil {
		return err
	}
	if err := writeFile(s.path(deviceFile), data); err != nil {
		return err
	}
	s.enroll.device = &next
	return nil
}

func (s *Service) loadDevice() error {
	data, err := os.ReadFile(s.path(deviceFile))
	if errors.Is(err, os.ErrNotExist) {
		return nil
	}
	if err != nil {
		return err
	}
	var d deviceState
	if err := json.Unmarshal(data, &d); err != nil || d.Token == "" {
		return fmt.Errorf("service: saved device identity is invalid: %w", errDamaged)
	}
	s.enroll.device = &d
	return nil
}

// Enroll registers this device with a one-time connection key at the relay
// the person named and applies the config. There is no default relay: the
// server is required. Its address is normalised (NormalizeBase); the via
// addresses of an enrollment link are the ingress to use until the panel's
// own config says otherwise.
func (s *Service) Enroll(ctx context.Context, req EnrollRequest) error {
	if !s.enroll.joining.TryLock() {
		// Another join is on its way, with the key file or from another
		// terminal: once it has brought this server in, this key is not needed.
		s.enroll.joining.Lock()
		if base, err := panel.NormalizeBase(req.Server); err == nil && s.serverMode.Load() && s.memberOf() == base {
			s.enroll.joining.Unlock()
			return nil
		}
	}
	defer s.enroll.joining.Unlock()
	return s.enrollNow(ctx, req)
}

// enrollNow is Enroll for a caller that holds enroll.joining.
func (s *Service) enrollNow(ctx context.Context, req EnrollRequest) error {
	base, err := panel.NormalizeBase(req.Server)
	if err != nil {
		return err
	}
	code := strings.TrimSpace(req.Code)
	if code == "" {
		return ErrCodeRequired
	}
	if len(req.Via) > contract.MaxPanelEndpoints {
		return fmt.Errorf("%w: at most %d addresses", ErrInvalidVia, contract.MaxPanelEndpoints)
	}
	var via []string
	for _, v := range req.Via {
		a, ok := contract.NormalizeIngress(v)
		if !ok {
			return fmt.Errorf("%w: %q", ErrInvalidVia, v)
		}
		if !slices.Contains(via, a) {
			via = append(via, a)
		}
	}
	name := req.Name
	if name == "" {
		name = s.opts.DeviceName
	}
	if name == "" {
		name, _ = os.Hostname()
	}
	client, err := s.panelClient(base, panel.Endpoints{Ingress: via})
	if err != nil {
		return err
	}
	if s.serverMode.Load() {
		// The key is used up once the relay has taken it: not for a machine
		// that has no room to keep what it gets for it.
		if err := s.checkRoom(); err != nil {
			return err
		}
		name = serverName(name)
		client.Request = s.joinRequest(client.Bases[0], code)
	}
	s.enroll.mu.Lock()
	left := s.enroll.left
	s.enroll.mu.Unlock()
	result, err := client.Enroll(ctx, code, name, string(s.opts.Platform))
	if err != nil {
		return err
	}
	s.enroll.applying.Lock()
	defer s.enroll.applying.Unlock()
	s.enroll.mu.Lock()
	stale := s.enroll.left != left
	s.enroll.mu.Unlock()
	if stale {
		// Whoever took this machine out meant it: the relay forgets it too.
		leave, cancel := context.WithTimeout(context.WithoutCancel(ctx), leaveLimit)
		defer cancel()
		if err := client.Leave(leave, result.DeviceToken); err != nil {
			log.Printf("service: the relay was not told that this machine did not join: %v", err)
		}
		return ErrLeft
	}
	// Validate before persisting anything.
	next, err := contract.Parse(result.Config)
	if err != nil {
		return fmt.Errorf("service: the panel's config is not usable: %w", err)
	}
	if err := s.serverConfig(next); err != nil {
		return err
	}
	// Another relay (another private network server): the old relay's node
	// identity must not go with this device to the new server.
	s.mu.Lock()
	prev := s.server
	s.mu.Unlock()
	switch {
	case s.machineCopied.Load():
		// A copied server: nothing of the machine it was copied from goes
		// on, or both would keep one node of one network.
		if err := s.forgetOriginal(ctx); err != nil {
			return err
		}
	case prev != nil && strings.TrimRight(prev.Mesh.ControlURL, "/") != strings.TrimRight(next.Mesh.ControlURL, "/"):
		s.forgetRelayMesh()
	}
	// The config that came with the enrollment names the panel's endpoints
	// (or none); the link's via addresses served only to get here.
	mirrors, ingress := panelEndpoints(next)
	device := deviceState{
		PanelBase: client.Bases[0], Mirrors: mirrors, Ingress: ingress,
		ID: result.DeviceID, Name: result.DeviceName, Token: result.DeviceToken,
	}
	data, err := json.MarshalIndent(device, "", "  ")
	if err != nil {
		return err
	}
	if s.serverMode.Load() {
		// The identity belongs to the machine as it is now: its ids may have
		// been set after the service first ran (a clone given its own).
		if err := s.keepMachine(); err != nil {
			return err
		}
	}
	// The network's key first: with device.json there a power cut costs
	// nothing any more, the config is fetched again, but the relay gives the
	// key only once.
	if result.MeshAuthKey != "" {
		if err := writeFile(s.path(meshKeyFile), []byte(result.MeshAuthKey)); err != nil {
			return err
		}
	}
	if err := writeFile(s.path(deviceFile), data); err != nil {
		_ = os.Remove(s.path(meshKeyFile))
		return err
	}
	s.enroll.mu.Lock()
	s.enroll.device, s.enroll.revoked, s.enroll.lastRefresh, s.enroll.refreshErr = &device, false, s.opts.Now(), ""
	s.enroll.lastAnswer = s.enroll.lastRefresh
	s.enroll.mu.Unlock()
	s.enroll.request.id = ""
	s.relayRevoked.Store(false)
	if err := s.ImportServerConfig(result.Config, result.MeshAuthKey); err != nil {
		return err
	}
	if s.serverMode.Load() {
		// The private network is all a server has; "none" is a choice of the
		// desktop install this was.
		if err := s.editSettings(ctx, func(next *contract.LocalSettings) error {
			if next.Network == nil || next.Network.Kind != contract.NetworkNone {
				return errUnchanged
			}
			next.Network = nil
			return nil
		}); err != nil {
			return err
		}
		// Joined: a key left for this machine has done its work, whichever
		// key it was.
		s.dropJoinFile()
	}
	return nil
}

// roomNeeded is more than an enrollment writes.
const roomNeeded = 256 << 10

// checkRoom: the state folder can be written to.
func (s *Service) checkRoom() error {
	path := s.path("room")
	err := writeFile(path, make([]byte, roomNeeded))
	_ = os.Remove(path)
	if err != nil {
		return fmt.Errorf("service: this machine cannot keep what the relay sends, so the key was not used: %w", err)
	}
	return nil
}

// RefreshConfig fetches the config and applies it when its revision changed.
// A revoked device is disconnected.
func (s *Service) RefreshConfig(ctx context.Context) (bool, error) {
	if s.machineCopied.Load() {
		return false, ErrMachineCopied
	}
	s.enroll.refreshing.Lock()
	defer s.enroll.refreshing.Unlock()
	s.enroll.mu.Lock()
	device := s.enroll.device
	s.enroll.mu.Unlock()
	if device == nil {
		return false, errors.New("service: device is not enrolled with a panel")
	}
	client, err := s.panelClient(device.PanelBase, device.endpoints())
	if err != nil {
		return false, err
	}
	raw, err := client.FetchConfig(ctx, device.Token)
	s.enroll.applying.Lock()
	defer s.enroll.applying.Unlock()
	s.enroll.mu.Lock()
	if now := s.enroll.device; now == nil || now.ID != device.ID || now.Token != device.Token {
		// This device left the relay or joined anew while it was asked: the
		// answer is about the one it was before.
		s.enroll.mu.Unlock()
		return false, nil
	}
	s.enroll.lastRefresh = s.opts.Now()
	if err != nil {
		s.enroll.refreshErr = err.Error()
	} else {
		s.enroll.refreshErr = ""
	}
	if err == nil || errors.Is(err, panel.ErrRevoked) || errors.Is(err, panel.ErrInactive) {
		s.enroll.lastAnswer = s.enroll.lastRefresh
	}
	if errors.Is(err, panel.ErrRevoked) {
		s.enroll.revoked = true
		s.relayRevoked.Store(true)
	}
	restored := err == nil && s.enroll.revoked
	if restored {
		s.enroll.revoked = false
		s.relayRevoked.Store(false)
	}
	s.enroll.mu.Unlock()
	if restored {
		log.Print("service: the relay knows this device after all")
		s.pokeSupervisor()
	}
	if errors.Is(err, panel.ErrRevoked) {
		// The relay's routes and network are gone for this device; its own
		// routes (if any) carry on.
		s.mu.Lock()
		connected, ready := s.engine != nil, s.canConnectLocked()
		hold := s.local.KillSwitch && s.opts.KillSwitch != nil
		s.mu.Unlock()
		switch {
		case connected && ready:
			_ = s.Reconnect(ctx)
		case !ready && hold && s.want.Load():
			// Nothing left to go through, but the user did not turn the VPN
			// off: the tunnel goes, the kill switch keeps the internet closed
			// (a 401 is not the user's choice, and it may be a fault) until
			// they press Disconnect or connect this device again.
			s.opMu.Lock()
			s.stopVPNOp()
			s.opMu.Unlock()
			s.applyKillSwitch()
		case !ready:
			_ = s.Stop()
		}
		s.pokeSupervisor()
		return false, err
	}
	if err != nil {
		return false, err
	}
	next, err := contract.Parse(raw)
	if err != nil {
		return false, fmt.Errorf("service: the panel's config is not usable: %w", err)
	}
	if err := s.keepPanelEndpoints(next); err != nil {
		return false, err
	}
	s.mu.Lock()
	same := s.server != nil && s.server.Revision == next.Revision
	s.mu.Unlock()
	if same {
		return false, nil
	}
	return true, s.ImportServerConfig(raw, "")
}

// IssueCode returns a one-time connection key for adding another device,
// with the server address and the link when the panel sends them.
func (s *Service) IssueCode(ctx context.Context) (*panel.Code, error) {
	if s.machineCopied.Load() {
		return nil, ErrMachineCopied
	}
	if s.serverMode.Load() {
		return nil, fmt.Errorf("%w; it adds no devices to the relay either: make the key in the relay's panel", ErrServerMode)
	}
	s.enroll.mu.Lock()
	device := s.enroll.device
	s.enroll.mu.Unlock()
	if device == nil {
		return nil, errors.New("service: device is not enrolled with a panel")
	}
	client, err := s.panelClient(device.PanelBase, device.endpoints())
	if err != nil {
		return nil, err
	}
	return client.IssueCode(ctx, device.Token)
}

// Enrollment reports the panel identity without the token.
func (s *Service) Enrollment() EnrollmentInfo {
	s.enroll.mu.Lock()
	defer s.enroll.mu.Unlock()
	info := EnrollmentInfo{Revoked: s.enroll.revoked, LastRefresh: s.enroll.lastRefresh, RefreshError: s.enroll.refreshErr,
		LastAnswer: s.enroll.lastAnswer}
	if s.join.status != nil {
		st := *s.join.status
		info.Join = &st
	}
	if d := s.enroll.device; d != nil {
		info.PanelBase, info.DeviceID = d.PanelBase, d.ID
	}
	return info
}

// RunRefresher keeps the config fresh: shortly after start, every hour and
// whenever the failover controller asks (all routes down). It returns when
// ctx ends. Once, a little after start, it also asks the stored SOCKS5
// proxies nothing is known about whether they carry UDP (askStoredUDP).
func (s *Service) RunRefresher(ctx context.Context) {
	go s.askStoredUDPLater(ctx)
	timer := time.NewTimer(5 * time.Second)
	defer timer.Stop()
	fails := 0
	for {
		select {
		case <-ctx.Done():
			return
		case <-s.enroll.kick:
		case <-timer.C:
		}
		s.enroll.mu.Lock()
		enrolled, revoked := s.enroll.device != nil, s.enroll.revoked
		if revoked && s.serverMode.Load() && s.opts.Now().Sub(s.enroll.lastRefresh) > refreshInterval/2 {
			// Nobody sits at a server to notice that the relay was wrong.
			revoked = false
		}
		s.enroll.mu.Unlock()
		failed := false
		s.guard("refresh", func() {
			rctx, cancel := context.WithTimeout(ctx, time.Minute)
			defer cancel()
			if enrolled && !revoked && !s.machineCopied.Load() {
				_, err := s.RefreshConfig(rctx)
				failed = err != nil && !errors.Is(err, panel.ErrRevoked)
			}
			// The user's own subscriptions are kept fresh with or without a
			// relay: a device that only has a subscription is a supported setup.
			_ = s.RefreshSubscriptions(rctx)
		})
		if !timer.Stop() {
			select {
			case <-timer.C:
			default:
			}
		}
		if failed {
			fails++
		} else {
			fails = 0
		}
		timer.Reset(refreshDelay(fails))
	}
}

// refreshRetries space the next attempts after a config refresh failed:
// a core that started before the network was up (or whose saved config was
// damaged) does not wait an hour for its config, nor ask more than a few
// times an hour while the relay cannot be reached.
var refreshRetries = []time.Duration{30 * time.Second, time.Minute, 2 * time.Minute, 5 * time.Minute, 10 * time.Minute}

// refreshDelay is how long after a refresh the next one comes, fails being
// how many refreshes in a row failed.
func refreshDelay(fails int) time.Duration {
	if fails <= 0 {
		return refreshInterval
	}
	return refreshRetries[min(fails, len(refreshRetries))-1]
}

// requestRefresh is the failover controller's OnRefresh hook.
func (s *Service) requestRefresh() {
	select {
	case s.enroll.kick <- struct{}{}:
	default:
	}
}

// forgetRelayMesh stops the relay's private network, if it runs, and clears
// its node state (the next start joins with the new relay's key).
func (s *Service) forgetRelayMesh() {
	s.mu.Lock()
	relayMesh := s.local.NetworkKind(true) == contract.NetworkRelay
	s.mu.Unlock()
	if relayMesh {
		s.opMu.Lock()
		s.stopMeshOp()
		s.opMu.Unlock()
	}
	_ = os.RemoveAll(s.path(meshStateDir))
	_ = os.MkdirAll(s.path(meshStateDir), 0o700)
}

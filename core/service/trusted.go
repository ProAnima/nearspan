package service

import (
	"context"
	"errors"
	"fmt"
	"log"
	"slices"
	"strings"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/wifi"
)

// Quick modes and trusted Wi-Fi: what the home screen calls automation.
//
// The quick mode (configgen.Mode) holds for one session: it is kept in
// memory, a running VPN restarts on it, and turning the VPN off brings the
// rules back.
//
// Trusted Wi-Fi pauses the VPN on a network the user trusts. A pause is not
// the user's Off: the intent (want, and vpn-wanted on disk) stays on, only
// the engine stops, and the kill switch's block is lifted only while the
// device is known to be on that network. Any sign that the network may have
// changed (another name, Wi-Fi gone, a wake from sleep, another default
// interface) puts the block back at once, before the new network is even
// read; the VPN comes back when the device is somewhere else for real.
//
// Only a network joined with a password (wifi.SecuritySecured, or unknown
// on an old Android) can be trusted: anyone can open a network named
// "Home". The name is not bound to the access point's BSSID: a home with
// several access points or a mesh has several, and they change when one is
// replaced, so the trust would break silently.
//
// The automation acts only on a real change of network: the first report
// after a start may pause (the user's own rule for that network) but never
// turns the VPN on; a Wi-Fi drop of a few seconds that comes back to the
// same network changes nothing; the user's Connect or Disconnect holds until
// the next real change. On that change to a network that is not trusted the
// VPN goes on, also after a Disconnect on the previous network: that is
// what a list of trusted networks asks for.

// ErrUnknownMode: a quick mode the core does not know.
var ErrUnknownMode = fmt.Errorf("service: unknown mode")

// ErrWiFiOwnSource: this platform reads the Wi-Fi network itself
// (Options.WiFi); a report from outside would mix two sources.
var ErrWiFiOwnSource = errors.New("service: this platform reads the Wi-Fi network itself")

// SetMode switches the quick mode; a running VPN restarts on it.
func (s *Service) SetMode(ctx context.Context, mode configgen.Mode) error {
	if !mode.Valid() {
		return ErrUnknownMode
	}
	s.mu.Lock()
	same := s.mode == mode
	s.mode = mode
	running := s.engine != nil
	s.mu.Unlock()
	if same || !running {
		return nil
	}
	return s.Reconnect(ctx)
}

// Mode is the quick mode of this session.
func (s *Service) Mode() configgen.Mode {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.mode
}

// wifiPoll is how often the platform is asked for the Wi-Fi network
// (Options.WiFi) while there are trusted networks.
var wifiPoll = 5 * time.Second

// wifiBlip is how long Wi-Fi may be gone before that counts as leaving the
// network: a drop that comes back to the same network within it changes
// nothing but the block, which is back for that time.
var wifiBlip = 8 * time.Second

// WiFiReport is what the platform says about the network (Android: SetWiFi).
type WiFiReport struct {
	SSID     string
	Security wifi.Security
	// Lockdown: the system's always-on VPN blocks connections without it;
	// a pause would leave the device with no internet, so none is made.
	Lockdown bool
}

// SetWiFi tells the core which Wi-Fi network the device is on (SSID "" for
// none: mobile data, a cable, no network). Android reports it on every
// change of network (it needs the location permission for the name).
// Windows reads it itself, and refuses this (ErrWiFiOwnSource).
func (s *Service) SetWiFi(r WiFiReport) error {
	if s.opts.WiFi != nil {
		return ErrWiFiOwnSource
	}
	s.noteWiFi(wifi.Network{SSID: r.SSID, Security: r.Security}, "", r.Lockdown)
	return nil
}

// pollWiFi asks the platform for the Wi-Fi network, while there are
// trusted networks, every wifiPoll (the supervisor's tick).
func (s *Service) pollWiFi() {
	if s.opts.WiFi == nil {
		return
	}
	s.mu.Lock()
	listed := len(s.local.TrustedWiFi) > 0
	due := listed && !s.opts.Now().Before(s.wifiPolled.Add(wifiPoll))
	if due {
		s.wifiPolled = s.opts.Now()
	}
	if !listed {
		// Asked again from scratch once there is a list.
		s.wifiSeen, s.wifiSSID, s.wifiSec, s.wifiErr, s.wifiStale = false, "", "", "", false
	}
	s.mu.Unlock()
	if !due {
		return
	}
	n, err := s.opts.WiFi()
	if err != nil {
		// A network that cannot be read is not a trusted one: it counts as
		// Wi-Fi gone (the block is back at once, the VPN after wifiBlip).
		s.noteWiFi(wifi.Network{}, err.Error(), false)
		return
	}
	s.noteWiFi(n, "", false)
}

// noteWiFi records the network and acts on a change of it.
func (s *Service) noteWiFi(n wifi.Network, errText string, lockdown bool) {
	if !contract.ValidSSID(n.SSID) {
		n = wifi.Network{}
	}
	s.mu.Lock()
	s.wifiErr = errText
	s.wifiStale = false
	first := !s.wifiSeen
	lockChanged := lockdown != s.lockdown
	s.lockdown = lockdown
	if n.SSID == "" && !first && s.wifiSSID != "" {
		// Wi-Fi gone: maybe for a moment. The block is back now; the device
		// has left the network only once it stays gone for wifiBlip.
		s.wifiGone = true
		if s.wifiBlipTimer == nil {
			s.wifiBlipTimer = time.AfterFunc(wifiBlip, s.wifiBlipOver)
		}
		s.mu.Unlock()
		s.applyKillSwitch()
		return
	}
	s.stopBlipLocked()
	changed := first || n.SSID != s.wifiSSID || n.Security != s.wifiSec
	s.wifiSeen, s.wifiSSID, s.wifiSec = true, n.SSID, n.Security
	s.mu.Unlock()
	switch {
	case changed:
		s.applyTrusted(!first)
	case lockChanged:
		s.applyTrusted(false)
	default:
		// The same network as before (back after a drop, or asked again):
		// nothing changes, but a block put back meanwhile comes off.
		s.applyKillSwitch()
	}
}

func (s *Service) stopBlipLocked() {
	s.wifiGone = false
	if s.wifiBlipTimer != nil {
		s.wifiBlipTimer.Stop()
		s.wifiBlipTimer = nil
	}
}

// wifiBlipOver: Wi-Fi stayed gone; the device left the network.
func (s *Service) wifiBlipOver() {
	s.mu.Lock()
	if !s.wifiGone {
		s.mu.Unlock()
		return
	}
	s.stopBlipLocked()
	s.wifiSSID, s.wifiSec = "", ""
	s.mu.Unlock()
	s.applyTrusted(true)
}

// networkMayHaveChanged: a wake from sleep or another default interface.
// Where the core reads the network itself it is not taken as known until
// read again, which happens at once: until then the block is back.
func (s *Service) networkMayHaveChanged() {
	if s.opts.WiFi == nil {
		// Android reports a change itself, at once (SetWiFi).
		return
	}
	s.mu.Lock()
	paused := s.paused != ""
	if s.wifiSeen {
		s.wifiStale = true
		s.wifiPolled = time.Time{}
	}
	s.mu.Unlock()
	if paused {
		s.applyKillSwitch()
	}
	s.pokeSupervisor()
}

// trustedListChanged: the user changed the list of trusted networks. Only
// a change for the network the device is on counts: added (the VPN pauses
// if it is on), or taken off (a pause ends). It never turns on a VPN the
// user turned off.
func (s *Service) trustedListChanged(prev, next []string) {
	s.mu.Lock()
	seen, ssid := s.wifiSeen, s.wifiSSID
	s.mu.Unlock()
	if seen && ssid != "" && slices.Contains(prev, ssid) != slices.Contains(next, ssid) {
		s.applyTrusted(false)
	}
	// Windows: asked at the next tick (the list may have just appeared).
	s.mu.Lock()
	s.wifiPolled = time.Time{}
	s.mu.Unlock()
	s.pokeSupervisor()
}

// trustedNowLocked: the device is on a trusted network, known to be, and a
// pause there is allowed. Caller holds s.mu.
func (s *Service) trustedNowLocked() bool {
	return s.wifiSSID != "" && !s.wifiGone && !s.wifiStale && !s.lockdown &&
		s.wifiSec != wifi.SecurityOpen && slices.Contains(s.local.TrustedWiFi, s.wifiSSID)
}

// pausedHereLocked: the VPN is paused on a trusted network and the device
// is known to be on it right now: the only time the block is lifted for the
// pause. Caller holds s.mu.
func (s *Service) pausedHereLocked() bool {
	return s.paused != "" && s.paused == s.wifiSSID && s.trustedNowLocked()
}

// applyTrusted pauses the VPN on a trusted network, ends a pause elsewhere
// and, on a real change of network (mayStart) to one that is not trusted,
// turns the VPN on.
func (s *Service) applyTrusted(mayStart bool) {
	s.mu.Lock()
	trusted := s.trustedNowLocked()
	ssid := s.wifiSSID
	want := s.want.Load()
	wasPaused := s.paused != ""
	listed := len(s.local.TrustedWiFi) > 0
	ready := s.canConnectLocked() && !s.vpnRevoked
	pause := trusted && want && s.paused != ssid
	resume := !trusted && wasPaused
	start := !trusted && !want && mayStart && listed && ready
	if pause {
		s.paused = ssid
	}
	if resume {
		s.paused = ""
	}
	s.mu.Unlock()
	switch {
	case pause:
		log.Printf("service: trusted Wi-Fi: the VPN pauses")
		s.applyKillSwitch()
		s.opMu.Lock()
		s.mu.Lock()
		still := s.paused == ssid
		s.mu.Unlock()
		if still {
			s.stopVPNOp()
			s.keepMeshOp()
		}
		s.opMu.Unlock()
	case resume:
		// want is on: the supervisor starts the VPN at its next tick, now.
		log.Printf("service: left the trusted Wi-Fi: the VPN comes back")
		s.applyKillSwitch()
		s.pokeSupervisor()
	case start:
		log.Printf("service: on a Wi-Fi that is not trusted: the VPN goes on")
		if err := s.Start(context.Background()); err != nil {
			// The supervisor retries, as after a press of the button.
			log.Printf("service: trusted Wi-Fi: starting the VPN: %s", strings.TrimSpace(err.Error()))
		}
	}
}

// endPause: the user pressed Connect or Disconnect; that holds until the
// next real change of network. Caller holds s.mu.
func (s *Service) endPauseLocked() {
	s.paused = ""
}

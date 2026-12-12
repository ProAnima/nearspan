package service

import (
	"context"
	"fmt"
	"log"
	"slices"
	"strings"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
)

// Quick modes and trusted Wi-Fi: what the home screen calls automation.
//
// The quick mode (configgen.Mode) holds for one session: it is kept in
// memory, a running VPN restarts on it, and turning the VPN off brings the
// rules back.
//
// Trusted Wi-Fi turns the VPN off on a network the user trusts and on on
// any other one. It acts only when the network changes (or the list does),
// through the same Start and Stop as the button: so the kill switch comes
// off with the VPN (it is the user's choice) and is back when the VPN is,
// and the user's own press always holds until the next change.

// ErrUnknownMode: a quick mode the core does not know.
var ErrUnknownMode = fmt.Errorf("service: unknown mode")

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

// SetWiFi tells the core which Wi-Fi network the device is on ("" for
// none: mobile data, a cable, no network). Android reports it on every
// change of network (it needs the location permission for the name);
// Windows asks the system itself (Options.WiFi).
func (s *Service) SetWiFi(ssid string) {
	s.noteWiFi(ssid, "")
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
		s.wifiSeen, s.wifiSSID, s.wifiErr = false, "", ""
	}
	s.mu.Unlock()
	if !due {
		return
	}
	ssid, err := s.opts.WiFi()
	if err != nil {
		// Not knowing the network is no reason to turn anything on or off.
		s.mu.Lock()
		s.wifiErr = err.Error()
		s.mu.Unlock()
		return
	}
	s.noteWiFi(ssid, "")
}

// noteWiFi records the network and acts on a change of it.
func (s *Service) noteWiFi(ssid, errText string) {
	if !contract.ValidSSID(ssid) {
		ssid = ""
	}
	s.mu.Lock()
	s.wifiErr = errText
	changed := !s.wifiSeen || ssid != s.wifiSSID
	s.wifiSeen, s.wifiSSID = true, ssid
	s.mu.Unlock()
	if changed {
		s.applyTrusted()
	}
}

// trustedListChanged: the user changed the list of trusted networks; the
// network the device is on is judged again, as if it had just joined it.
func (s *Service) trustedListChanged() {
	s.mu.Lock()
	seen := s.wifiSeen
	s.mu.Unlock()
	if seen {
		s.applyTrusted()
	}
	// Windows: asked at the next tick (the list may have just appeared).
	s.mu.Lock()
	s.wifiPolled = time.Time{}
	s.mu.Unlock()
	s.pokeSupervisor()
}

// applyTrusted turns the VPN off on a trusted network and on elsewhere.
func (s *Service) applyTrusted() {
	s.mu.Lock()
	ssid := s.wifiSSID
	trusted := ssid != "" && slices.Contains(s.local.TrustedWiFi, ssid)
	listed := len(s.local.TrustedWiFi) > 0
	// The VPN was turned off here because this network was trusted, and it
	// no longer is (taken off the list).
	pausedHere := s.trustedOff != "" && s.trustedOff == ssid
	if s.trustedOff != ssid {
		s.trustedOff = ""
	}
	want := s.want.Load()
	ready := s.canConnectLocked() && !s.vpnRevoked
	s.mu.Unlock()
	switch {
	case trusted && want:
		log.Printf("service: trusted Wi-Fi: the VPN goes off")
		_ = s.Stop()
		s.mu.Lock()
		if s.wifiSSID == ssid {
			s.trustedOff = ssid
		}
		s.mu.Unlock()
	case !trusted && !want && ready && (listed || pausedHere):
		log.Printf("service: not on a trusted Wi-Fi: the VPN goes on")
		s.mu.Lock()
		s.trustedOff = ""
		s.mu.Unlock()
		if err := s.Start(context.Background()); err != nil {
			// The supervisor retries, as after a press of the button.
			log.Printf("service: trusted Wi-Fi: starting the VPN: %s", strings.TrimSpace(err.Error()))
		}
	}
}

// trustedPausedLocked: the VPN is off because the device is on a trusted
// network. Caller holds s.mu.
func (s *Service) trustedPausedLocked() bool {
	return s.trustedOff != "" && s.trustedOff == s.wifiSSID && !s.want.Load()
}

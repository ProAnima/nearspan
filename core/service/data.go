package service

import (
	"context"
	"errors"
	"os"
	"time"

	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/crashreport"
	"github.com/ProAnima/nearspan/core/failover"
	"github.com/ProAnima/nearspan/core/traffic"
	"github.com/ProAnima/nearspan/core/version"
)

// DataFormat names the document ExportData makes.
const DataFormat = "nearspan.data/v1"

// DataExport is a copy of what this device keeps about the person, in one
// JSON document (GET /v1/data; ProAnima Brand rules set-data and
// sec-data-delete). The own routes and subscriptions come with their links
// and a proxy with its password: the copy is the person's, and the API
// gives it to an administrator of the computer only. What only the relay
// gave (its config) is not the person's and is not in it; neither are the
// secrets that only open a session (the relay's token for this device, the
// one-time key of the private network).
type DataExport struct {
	Format     string    `json:"format"`
	ExportedAt time.Time `json:"exported_at"`
	Version    string    `json:"version"`
	// InstallID is the random number the update checks (and the statistics,
	// if the person agreed) send ProAnima Hub.
	InstallID string                 `json:"install_id,omitempty"`
	Settings  contract.LocalSettings `json:"settings"`
	// Relay is this device as its relay knows it.
	Relay *RelayData `json:"relay,omitempty"`
	// CrashReports are the reports of the core's crashes not sent or
	// declined yet, with their text.
	CrashReports []crashreport.Report `json:"crash_reports"`
	// Activity is what the failover did lately; Connections the traffic log
	// of the last day (both live in memory only).
	Activity    []failover.Event `json:"activity"`
	Connections []traffic.Record `json:"connections"`
}

// RelayData is this device as its relay knows it.
type RelayData struct {
	Panel      string `json:"panel"`
	DeviceID   string `json:"device_id"`
	DeviceName string `json:"device_name"`
}

// InstallIDs returns the install's random id ("" without one) and the ones
// replaced because the statistics were turned off, the latest first, until
// caller closes the message about them (ProAnima Brand rules stat-number,
// stat-number-old). They are apart from Settings on purpose: those are
// saved and copied, and a previous id lives in memory only.
func (s *Service) InstallIDs(caller string) (id string, previous []string) {
	if s.opts.InstallID != nil {
		id = s.opts.InstallID()
	}
	if s.opts.PreviousInstallIDs != nil {
		previous = s.opts.PreviousInstallIDs(caller)
	}
	return id, previous
}

// ClosePreviousInstallID: caller has read the message about a previous id.
func (s *Service) ClosePreviousInstallID(caller, id string) {
	if s.opts.ClosePreviousInstallID != nil {
		s.opts.ClosePreviousInstallID(caller, id)
	}
}

// ExportData returns a copy of the person's data (see DataExport).
func (s *Service) ExportData() DataExport {
	out := DataExport{
		Format:       DataFormat,
		ExportedAt:   s.opts.Now().UTC(),
		Version:      version.Version,
		CrashReports: []crashreport.Report{},
	}
	if s.opts.InstallID != nil {
		out.InstallID = s.opts.InstallID()
	}
	s.mu.Lock()
	out.Settings = s.local.Clone()
	s.mu.Unlock()
	s.enroll.mu.Lock()
	if d := s.enroll.device; d != nil {
		out.Relay = &RelayData{Panel: d.PanelBase, DeviceID: d.ID, DeviceName: d.Name}
	}
	s.enroll.mu.Unlock()
	for _, r := range crashreport.List(s.opts.StateDir) {
		if full, err := crashreport.Read(s.opts.StateDir, r.ID); err == nil {
			out.CrashReports = append(out.CrashReports, full)
		}
	}
	out.Connections, out.Activity = s.Traffic(0)
	if out.Connections == nil {
		out.Connections = []traffic.Record{}
	}
	if out.Activity == nil {
		out.Activity = []failover.Event{}
	}
	return out
}

// EraseData deletes what this device keeps about the person (rules set-data
// and sec-data-delete), as if the app had just been installed: the VPN goes
// off, the relay is forgotten with this device's private network node, the
// own routes, subscriptions, rule sets, folders, trusted Wi-Fi networks and
// every other setting go back to their defaults, a private network of the
// person's own goes with its node, and the crash reports, the route reports,
// the activity and traffic history and the logs go too. OnErase then gives
// the install a new id and forgets the statistics not sent. What stays is
// the program, what an administrator set up on the computer beyond the
// VPN (Remote Desktop: its own screen undoes it), and in memory the previous
// install ids nobody has read yet (InstallIDs).
func (s *Service) EraseData(ctx context.Context) error {
	var errs []error
	errs = append(errs, s.Stop())
	s.enroll.applying.Lock()
	defer s.enroll.applying.Unlock()
	s.noteLeft()
	errs = append(errs, s.leaveRelay(ctx))
	errs = append(errs, s.editSettings(ctx, func(next *contract.LocalSettings) error {
		// Not data of the person: without the mark the installer's old answer
		// about the statistics would be taken once more (TakeSetupChoice).
		taken := next.SetupHandoff
		*next = s.defaultSettings()
		next.SetupHandoff = taken
		return nil
	}))
	// The node of a private network of the person's own (Headscale,
	// Tailscale): editSettings stopped it with the network gone.
	errs = append(errs, s.removeOwnNodes())
	if s.serverMode.Load() {
		errs = append(errs, s.keepMachine())
	}
	errs = append(errs, crashreport.RemoveAll(s.opts.StateDir))
	s.noteCrashReports()
	s.traffic.Clear()
	s.mu.Lock()
	s.events = nil
	s.lastError = ""
	s.mu.Unlock()
	// The logs name the routes and addresses used; the core's own log is
	// open for writing (Windows service): it is cut, not removed. core.log.1
	// is the one it started over from.
	for _, name := range []string{"core.log", "sing-box.log"} {
		if err := os.Truncate(s.path(name), 0); err != nil && !errors.Is(err, os.ErrNotExist) {
			errs = append(errs, err)
		}
	}
	for _, name := range []string{"core.log.1", stallLog, stallLog + ".1"} {
		if err := os.Remove(s.path(name)); err != nil && !errors.Is(err, os.ErrNotExist) {
			errs = append(errs, err)
		}
	}
	// The crash log keeps the raw output of earlier crashes; it starts over
	// with this run's mark, so a crash of this run is still found.
	if err := crashreport.StartOver(s.path("crash.log"), version.Version); err != nil {
		errs = append(errs, err)
	}
	if s.opts.OnErase != nil {
		s.opts.OnErase()
	}
	return errors.Join(errs...)
}

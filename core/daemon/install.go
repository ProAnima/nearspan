package daemon

import (
	"log"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/update"
	"github.com/ProAnima/nearspan/core/version"
)

// installerFor returns how this platform installs a verified release, or
// nil where the app does it (Android: the system's package installer).
func installerFor(p configgen.Platform, stateDir string) func(file, ver string, pid int, show bool) error {
	if p == configgen.Linux {
		// The package tool replaces the files and restarts the service; the
		// app starts itself again once the new core answers.
		return func(file, ver string, _ int, _ bool) error {
			log.Printf("update: installing %s (from %s)", ver, version.Version)
			return update.StartInstaller(file)
		}
	}
	if p != configgen.Windows {
		return nil
	}
	return func(file, ver string, pid int, show bool) error {
		// Remember where the window was; the new core brings it back.
		r := update.Relaunch{From: version.Version, To: ver, Session: update.SessionOf(pid), Show: show}
		if err := update.SaveRelaunch(stateDir, r); err != nil {
			return err
		}
		// The window closes itself after asking (its files are replaced):
		// wait for it, then let the installer stop this service.
		update.WaitExit(pid, 15*time.Second)
		log.Printf("update: installing %s (from %s)", ver, version.Version)
		return update.StartInstaller(file)
	}
}

// reopenWindow starts the app in the user's session after an update. The
// user's session may still be settling right after the service restart:
// a few tries.
func reopenWindow(r update.Relaunch) {
	if r.Session == 0 {
		return // no window was open: it comes back at the next sign-in
	}
	var err error
	for range 10 {
		if err = update.LaunchInSession(r.Session, r.Show); err == nil {
			log.Printf("update: %s -> %s, window reopened", r.From, r.To)
			return
		}
		time.Sleep(3 * time.Second)
	}
	log.Printf("update: reopening the window: %v", err)
}

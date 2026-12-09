package service

import (
	"errors"

	"github.com/ProAnima/nearspan/core/update"
)

// UpdateStatus is the updater's state for the UI.
func (s *Service) UpdateStatus() update.Status {
	if s.opts.Updater == nil {
		return update.Status{State: update.StateIdle}
	}
	return s.opts.Updater.Status()
}

// CheckUpdate asks the hub now (the "Check for updates" button).
func (s *Service) CheckUpdate() {
	if s.opts.Updater != nil {
		s.opts.Updater.CheckSoon()
	}
}

// InstallUpdate installs the verified release that is waiting. pid is the
// window that asked (it closes itself; the app comes back after the
// update), show whether it should come back open or in the tray.
func (s *Service) InstallUpdate(pid int, show bool) error {
	u := s.opts.Updater
	if u == nil {
		return errors.New("service: updates are off in this build")
	}
	file, version, ok := u.Ready()
	if !ok {
		return errors.New("service: no update is ready to install")
	}
	if s.opts.InstallUpdate == nil {
		return errors.New("service: this platform installs updates from the app")
	}
	u.MarkInstalling(true, nil)
	go func() {
		if err := s.opts.InstallUpdate(file, version, pid, show); err != nil {
			u.MarkInstalling(false, err)
		}
	}()
	return nil
}

// SettingsChanged lets the updater pick up a new channel at once.
func (s *Service) onUpdateSettings(prev, next string) {
	if prev != next && s.opts.Updater != nil {
		s.opts.Updater.CheckSoon()
	}
}

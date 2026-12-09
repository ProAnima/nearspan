package update

import (
	"encoding/json"
	"os"
	"path/filepath"
)

// Relaunch is what the core remembers across an update it installs itself:
// the installer stops the service (and the window), so the new core brings
// the window back where it was.
type Relaunch struct {
	From string `json:"from"`
	To   string `json:"to"`
	// Session is the Windows session the window ran in (0: none).
	Session uint32 `json:"session"`
	// Show opens the window; otherwise the app comes back in the tray.
	Show bool `json:"show"`
}

const relaunchFile = "update-relaunch.json"

// SaveRelaunch writes the note before the installer starts.
func SaveRelaunch(stateDir string, r Relaunch) error {
	data, err := json.Marshal(r)
	if err != nil {
		return err
	}
	return os.WriteFile(filepath.Join(stateDir, relaunchFile), data, 0o600)
}

// TakeRelaunch reads and removes the note: it applies once.
func TakeRelaunch(stateDir string) (Relaunch, bool) {
	path := filepath.Join(stateDir, relaunchFile)
	data, err := os.ReadFile(path)
	if err != nil {
		return Relaunch{}, false
	}
	_ = os.Remove(path)
	var r Relaunch
	if json.Unmarshal(data, &r) != nil {
		return Relaunch{}, false
	}
	return r, true
}

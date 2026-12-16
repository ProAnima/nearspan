//go:build linux && !android

package update

import (
	"errors"
	"fmt"
	"os/exec"
	"path/filepath"
	"strings"
	"time"
)

// SessionOf has no meaning on Linux: the app starts itself again after an
// update (lib/core/linux_update.dart).
func SessionOf(int) uint32 { return 0 }

// WaitExit is a no-op on Linux: the package manager replaces the app's
// files under the running app, which keeps the ones it has open.
func WaitExit(int, time.Duration) {}

// LaunchInSession is Windows only.
func LaunchInSession(uint32, bool) error {
	return errors.New("update: the app starts itself again on Linux")
}

// StartInstaller installs a verified package with the system's package
// tool, dpkg or rpm by the file's extension. It runs in a transient unit
// of its own (systemd-run), outside the service's cgroup: the package's
// scripts restart nearspan.service, which would otherwise take the install
// down with it halfway. The call returns once the unit has started; the
// new core reports the new version when it is up.
func StartInstaller(file string) error {
	var argv []string
	switch strings.ToLower(filepath.Ext(file)) {
	case ".deb":
		// Keep any configuration file the person changed; never ask.
		argv = []string{"/usr/bin/dpkg", "--force-confdef", "--force-confold", "-i", file}
	case ".rpm":
		argv = []string{"/usr/bin/rpm", "-U", "--replacepkgs", file}
	default:
		return fmt.Errorf("update: %s is not a package this system installs", filepath.Base(file))
	}
	unit := fmt.Sprintf("nearspan-update-%d", time.Now().Unix())
	args := append([]string{
		"--unit=" + unit, "--collect", "--quiet",
		"--description=Nearspan update",
		"--setenv=DEBIAN_FRONTEND=noninteractive",
		"--",
	}, argv...)
	out, err := exec.Command("systemd-run", args...).CombinedOutput()
	if err != nil {
		return fmt.Errorf("update: systemd-run: %v: %s", err, strings.TrimSpace(string(out)))
	}
	return nil
}

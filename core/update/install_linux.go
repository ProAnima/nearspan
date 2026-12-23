//go:build linux && !android

package update

import (
	"context"
	"errors"
	"fmt"
	"log"
	"os"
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
// tool, by the file's extension, and waits for it. It runs in a transient
// unit of its own (systemd-run), outside the service's cgroup: the
// package's scripts restart the service (Unit), which would otherwise take
// the install down with it halfway. A good install ends this process (the
// restart); the call returns only when the install failed or the service
// was not restarted, with what the package tool said in the core's log.
func StartInstaller(file string) error {
	argv, err := installCommand(file, executable)
	if err != nil {
		return err
	}
	// Before the package replaces it: the file this core was started from.
	core, err := ownCore()
	if err != nil {
		return err
	}
	unit := fmt.Sprintf("nearspan-update-%d", time.Now().Unix())
	args := append([]string{
		// No --collect: a failed unit stays until its result is read.
		"--unit=" + unit, "--quiet",
		"--description=Nearspan update",
		"--setenv=DEBIAN_FRONTEND=noninteractive",
		"--",
	}, argv...)
	out, err := exec.Command("systemd-run", args...).CombinedOutput()
	if err != nil {
		return fmt.Errorf("update: systemd-run: %v: %s", err, strings.TrimSpace(string(out)))
	}
	return checkCore(core, waitUnit(unit+".service", installLimit))
}

// ownCore is the installed core's file; tests name another.
var ownCore = os.Executable

// errDoesNotRun: the package leaves the old core running when the new one
// does not start here. A restart is then what takes a server away from
// whoever reaches it through the private network.
var errDoesNotRun = errors.New("update: the new version does not run on this machine; the old one goes on until it is " +
	"restarted: do not restart it or the computer, install the old version again")

// checkCore says so when an install that ended with failure (this process
// still runs) left a core that does not run here. rpm calls such an install
// a success, apt an error of the package's script.
func checkCore(core string, failure error) error {
	ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
	defer cancel()
	if err := exec.CommandContext(ctx, core, "version").Run(); err != nil {
		log.Printf("update: %s version: %v", core, err)
		return errDoesNotRun
	}
	return failure
}

// installLimit is how long an install may take: the wait for another
// package tool's lock (installCommand), dependencies to download, the
// service's restart.
const installLimit = 20 * time.Minute

// installCommand is the package tool's command line for file. apt-get and
// dnf, where the system has them, also install what a new version newly
// depends on; apt-get waits for the lock that unattended-upgrades or
// PackageKit may hold instead of failing at once. dpkg and rpm are the
// fallback.
func installCommand(file string, has func(string) bool) ([]string, error) {
	switch strings.ToLower(filepath.Ext(file)) {
	case ".deb":
		if has("/usr/bin/apt-get") {
			return []string{
				"/usr/bin/apt-get", "install", "--yes", "--no-remove",
				"-o", "DPkg::Lock::Timeout=300",
				// Keep any configuration file the person changed; never ask.
				"-o", "Dpkg::Options::=--force-confdef", "-o", "Dpkg::Options::=--force-confold",
				file,
			}, nil
		}
		return []string{"/usr/bin/dpkg", "--force-confdef", "--force-confold", "-i", file}, nil
	case ".rpm":
		if has("/usr/bin/dnf") {
			// Without the repositories first: dnf asks them all before it
			// looks at the file, and fails where one cannot be reached (a
			// server behind a strict firewall). They are asked when the new
			// version needs something the system does not have.
			const dnf = `/usr/bin/dnf install --assumeyes --disablerepo='*' "$0" || exec /usr/bin/dnf install --assumeyes "$0"`
			return []string{"/bin/sh", "-c", dnf, file}, nil
		}
		if has("/usr/bin/zypper") {
			return []string{"/usr/bin/zypper", "--non-interactive", "install", "--allow-unsigned-rpm", file}, nil
		}
		return []string{"/usr/bin/rpm", "-U", "--replacepkgs", file}, nil
	default:
		return nil, fmt.Errorf("update: %s is not a package this system installs", filepath.Base(file))
	}
}

func executable(path string) bool {
	fi, err := os.Stat(path)
	return err == nil && !fi.IsDir() && fi.Mode()&0o111 != 0
}

// waitUnit waits for the install unit to end. Failed: the error, with the
// tool's last lines logged. Ended well and this process still runs: the
// package did not restart the service.
func waitUnit(unit string, limit time.Duration) error {
	deadline := time.Now().Add(limit)
	for {
		time.Sleep(2 * time.Second)
		out, err := exec.Command("systemctl", "show", "--property=ActiveState,Result,ExecMainStatus",
			"--", unit).Output()
		if err == nil {
			p := properties(string(out))
			switch p["ActiveState"] {
			case "failed":
				tail, _ := exec.Command("journalctl", "--unit="+unit, "--lines=20", "--no-pager",
					"--output=cat").Output()
				log.Printf("update: the package tool failed:\n%s", strings.TrimSpace(string(tail)))
				_ = exec.Command("systemctl", "reset-failed", "--", unit).Run()
				return fmt.Errorf("update: the package tool failed (%s, exit status %s); the log tells why",
					p["Result"], p["ExecMainStatus"])
			case "inactive":
				return errors.New("update: the package was installed, but the service did not restart; " +
					"restart " + Unit() + " or the computer")
			}
		}
		if time.Now().After(deadline) {
			return fmt.Errorf("update: the package tool still runs after %s (%s)", limit, unit)
		}
	}
}

// properties reads `systemctl show` output: one key=value per line.
func properties(out string) map[string]string {
	m := map[string]string{}
	for _, line := range strings.Split(out, "\n") {
		if k, v, ok := strings.Cut(strings.TrimSpace(line), "="); ok {
			m[k] = v
		}
	}
	return m
}

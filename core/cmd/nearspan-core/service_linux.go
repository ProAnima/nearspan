//go:build linux && !android

package main

import (
	"context"
	"errors"
	"fmt"
	"log"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"strings"
	"syscall"
	"time"

	"github.com/ProAnima/nearspan/core/access"
	"github.com/ProAnima/nearspan/core/killswitch"
)

// unitName is the systemd unit the packages install
// (packaging/linux/nearspan.service).
const unitName = "nearspan.service"

// serviceStateDir is where the service keeps its state: the unit's
// StateDirectory, root's alone (0700).
func serviceStateDir() string { return "/var/lib/nearspan/state" }

// accessCheck is how often the users' access files follow logind's list:
// Linux sends the service no event when someone signs in.
const accessCheck = 3 * time.Second

func serviceCommand(args []string) error {
	if len(args) == 0 {
		return errors.New("usage: nearspan-core service run|install|uninstall|start|stop|release")
	}
	switch args[0] {
	case "run":
		return runService()
	case "install":
		return systemctl("enable", "--now", unitName)
	case "uninstall":
		err := systemctl("disable", "--now", unitName)
		// The stop removed the blocker and the users' files; again in case
		// the service was not running.
		return errors.Join(err, killswitch.Release())
	case "start":
		return systemctl("start", unitName)
	case "stop":
		return systemctl("stop", unitName)
	case "release":
		// The unit's ExecStopPost and the package's prerm: the kill switch's
		// table goes whenever the core stops, also after a crash.
		return killswitch.Release()
	}
	return fmt.Errorf("unknown service command %q", args[0])
}

func systemctl(args ...string) error {
	out, err := exec.Command("systemctl", args...).CombinedOutput()
	if err != nil {
		return fmt.Errorf("systemctl %s: %v: %s", strings.Join(args, " "), err, strings.TrimSpace(string(out)))
	}
	return nil
}

// runService is the core under systemd (ExecStart of nearspan.service). It
// exits with an error when the core stops on one, and systemd starts it
// again (Restart=on-failure).
func runService() error {
	if os.Geteuid() != 0 {
		return errors.New("the service runs as root (systemd: " + unitName + ")")
	}
	state := serviceStateDir()
	if err := os.MkdirAll(state, 0o700); err != nil {
		return err
	}
	if err := os.Chmod(state, 0o700); err != nil {
		return err
	}
	if f, err := openLog(filepath.Join(state, "core.log")); err == nil {
		log.SetOutput(f)
		defer f.Close()
	}
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM, syscall.SIGINT)
	defer stop()
	err := serve(ctx, serveOptions{
		state:          state,
		listen:         defaultListen,
		access:         userAccessLinux,
		systemShutdown: systemStopping,
		readyFile:      filepath.Join(state, readyFile),
	})
	// The blocker never outlives the core (as on Windows, where its filters
	// go with the process).
	if rerr := killswitch.Release(); rerr != nil {
		log.Print(rerr)
	}
	if err != nil {
		log.Printf("core stopped: %v", err)
	}
	return err
}

// userAccessLinux gives every user signed in to the computer an access file
// of their own (/run/nearspan/access/<uid>.json, theirs alone) with the
// API's port and a token of their own, and keeps the files in line with
// logind's list (sec-auth-object, sec-net-listen).
func userAccessLinux(port int) (access.Authorizer, func(), error) {
	dir, err := access.OpenDir(access.ServiceDir(), port, access.SessionUsers)
	if err != nil {
		return nil, nil, err
	}
	done := make(chan struct{})
	watching := make(chan struct{})
	go func() {
		defer close(watching)
		dir.Watch(done, nil, accessCheck)
	}()
	return dir, func() {
		close(done)
		<-watching
		dir.Close()
	}, nil
}

// systemStopping reports a shutdown or restart of the computer (systemd
// says "stopping"), as opposed to a stop of the service alone.
func systemStopping() bool {
	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
	defer cancel()
	out, _ := exec.CommandContext(ctx, "systemctl", "is-system-running").Output()
	return strings.TrimSpace(string(out)) == "stopping"
}

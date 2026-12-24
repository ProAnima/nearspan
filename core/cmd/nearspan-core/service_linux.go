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
	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/killswitch"
	"github.com/ProAnima/nearspan/core/preflight"
	"github.com/ProAnima/nearspan/core/servercli"
	"github.com/ProAnima/nearspan/core/update"
)

// unitName is the systemd unit of the package this core came in
// (packaging/linux/nearspan.service, packaging/linux/server/nearspan-server.service).
var unitName = update.Unit()

// serviceStateDir is where the service keeps its state: the unit's
// StateDirectory, root's alone (0700). A server install has one of its own:
// the desktop package deletes the other when it is purged.
func serviceStateDir() string {
	if update.ServerPackage() {
		return "/var/lib/nearspan-server/state"
	}
	return "/var/lib/nearspan/state"
}

// serverJoinFile is the key a server joins with by itself: next to the state,
// in a folder of root's alone, so it is there before the first start and goes
// with the package.
func serverJoinFile() string {
	if update.ServerPackage() {
		return "/var/lib/nearspan-server/join"
	}
	return ""
}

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
		if update.ServerPackage() {
			return err
		}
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
	server := update.ServerPackage()
	err := serve(ctx, serveOptions{
		state:          state,
		listen:         defaultListen,
		access:         userAccessLinux,
		systemShutdown: systemStopping,
		readyFile:      filepath.Join(state, readyFile),
		startedAgain:   true, // Restart=on-failure
		server:         server,
		joinFile:       serverJoinFile(),
	})
	if server {
		// No blocker was ever set, and the firewall is not this core's to
		// touch.
		if err != nil {
			log.Printf("core stopped: %v", err)
		}
		return err
	}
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
// logind's list (sec-auth-object, sec-net-listen). A server install has one
// user, root (access.RootOnly).
func userAccessLinux(port int) (access.Authorizer, func(), error) {
	path, users := access.ServiceDir(), access.SessionUsers
	if update.ServerPackage() {
		path, users = access.ServerDir(), access.RootOnly
	}
	dir, err := access.OpenDir(path, port, users)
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

// ownAccessFile is the file the service of this package gives the user this
// runs as: on a server root alone has one.
func ownAccessFile() string {
	if update.ServerPackage() {
		return filepath.Join(access.ServerDir(), "0.json")
	}
	return access.OwnServiceFile()
}

// serverEnv is what the server commands work with on this machine: the
// service's own access file, and for a template its state and its unit. The
// files of an ordinary install and of a development core are looked for
// too, so `status` works there.
func serverEnv() servercli.Env {
	env := servercli.Env{AccessFiles: append([]string{filepath.Join(access.ServerDir(), "0.json")}, tokenFiles("", "")...)}
	env.Preflight = func() []preflight.Problem { return preflight.Check(configgen.MeshAdapter) }
	if update.ServerPackage() {
		env.StateDir, env.JoinFile = serviceStateDir(), serverJoinFile()
		env.Systemctl = func(action string) error { return systemctl(action, unitName) }
	}
	return env
}

// systemStopping reports a shutdown or restart of the computer (systemd
// says "stopping"), as opposed to a stop of the service alone.
func systemStopping() bool {
	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Second)
	defer cancel()
	out, _ := exec.CommandContext(ctx, "systemctl", "is-system-running").Output()
	return strings.TrimSpace(string(out)) == "stopping"
}

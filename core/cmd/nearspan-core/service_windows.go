//go:build windows

package main

import (
	"context"
	"errors"
	"fmt"
	"log"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"sync/atomic"
	"time"

	"github.com/ProAnima/nearspan/core/access"
	"github.com/ProAnima/nearspan/core/rdp"
	"golang.org/x/sys/windows"
	"golang.org/x/sys/windows/svc"
	"golang.org/x/sys/windows/svc/mgr"
)

const serviceName = "Nearspan"

// serviceStateDir is where the service keeps its state (SYSTEM-owned).
func serviceStateDir() string {
	base := os.Getenv("ProgramData")
	if base == "" {
		base = `C:\ProgramData`
	}
	return filepath.Join(base, "Nearspan", "state")
}

func serviceCommand(args []string) error {
	if len(args) == 0 {
		return errors.New("usage: nearspan-core service install|uninstall|start|stop|run|reset-rdp")
	}
	switch args[0] {
	case "install":
		switch {
		case len(args) == 1:
			return installService(false)
		case len(args) == 2 && args[1] == "--after-restart":
			return installService(true)
		}
		return errors.New("usage: nearspan-core service install [--after-restart]")
	case "uninstall":
		return uninstallService()
	case "start":
		return controlService(true)
	case "stop":
		return controlService(false)
	case "run":
		return svc.Run(serviceName, &coreService{})
	case "reset-rdp":
		// For the uninstaller: remove Nearspan's firewall rules and turn
		// RDP off only if Nearspan turned it on (marker in the state).
		ctx, cancel := context.WithTimeout(context.Background(), time.Minute)
		defer cancel()
		return rdp.NewWindows(serviceStateDir()).Disallow(ctx)
	}
	return fmt.Errorf("unknown service command %q", args[0])
}

// installService registers the service and starts it, or with afterRestart
// leaves its first start to the next start of Windows (restart_windows.go).
func installService(afterRestart bool) error {
	exe, err := os.Executable()
	if err != nil {
		return err
	}
	// Check for administrator rights before touching %ProgramData%: users
	// may create folders there, and a folder a user owns stays theirs.
	m, err := mgr.Connect()
	if err != nil {
		return fmt.Errorf("service manager (run as administrator): %w", err)
	}
	defer m.Disconnect()
	state := serviceStateDir()
	if err := os.MkdirAll(state, 0o700); err != nil {
		return err
	}
	// Only SYSTEM and Administrators may read the state (device token, mesh
	// keys); users find the API in their own access files, in a folder of
	// its own (access.ServiceDir). Only the state folder: %ProgramData%\Nearspan
	// also holds the installer's log.
	if out, err := exec.Command("icacls", state, "/setowner", "*S-1-5-32-544", "/T", "/C").CombinedOutput(); err != nil {
		return fmt.Errorf("take ownership of %s: %v: %s", state, err, out)
	}
	// A folder a user made before the install may carry their own explicit
	// entries: the folder gets exactly SYSTEM and Administrators, and
	// everything in it only what it inherits from there.
	if err := protectStateDir(state); err != nil {
		return err
	}
	var s *mgr.Service
	// The old service goes once it has stopped and nobody has it open, which
	// may take a moment longer than its uninstall waited.
	for deadline := time.Now().Add(15 * time.Second); ; time.Sleep(500 * time.Millisecond) {
		s, err = createService(m, exe)
		if !errors.Is(err, windows.ERROR_SERVICE_MARKED_FOR_DELETE) {
			break
		}
		if time.Now().After(deadline) {
			return fmt.Errorf("Windows has not let go of the old service %s: restart the computer and run the setup again: %w", serviceName, err)
		}
	}
	if errors.Is(err, windows.ERROR_SERVICE_EXISTS) {
		return fmt.Errorf("service %s is already installed", serviceName)
	}
	if err != nil {
		return err
	}
	defer s.Close()
	// Come back fast after a crash (the kill switch's filters leave with the
	// process): 1s, 5s, then every 30s; forget after a day. Also when the
	// core exits with an error rather than crashing.
	if err := s.SetRecoveryActions([]mgr.RecoveryAction{
		{Type: mgr.ServiceRestart, Delay: time.Second},
		{Type: mgr.ServiceRestart, Delay: 5 * time.Second},
		{Type: mgr.ServiceRestart, Delay: 30 * time.Second},
	}, 24*60*60); err != nil {
		return err
	}
	if err := s.SetRecoveryActionsOnNonCrashFailures(true); err != nil {
		return err
	}
	if afterRestart {
		// The service is there, which is what counts: what fails now only
		// makes the app say less.
		if err := noteRestartNeeded(state); err != nil {
			log.Print(err)
		}
		return nil
	}
	return s.Start()
}

// createService registers this program as the service, started with Windows.
func createService(m *mgr.Mgr, exe string) (*mgr.Service, error) {
	return m.CreateService(serviceName, exe, mgr.Config{
		DisplayName: "Nearspan",
		Description: "Nearspan: VPN, private network and remote desktop",
		StartType:   mgr.StartAutomatic,
		// Its own service SID: the kill switch's firewall filters let
		// exactly this service through by it.
		SidType: windows.SERVICE_SID_TYPE_UNRESTRICTED,
	}, "service", "run")
}

func uninstallService() error {
	m, err := mgr.Connect()
	if err != nil {
		return fmt.Errorf("service manager (run as administrator): %w", err)
	}
	defer m.Disconnect()
	s, err := m.OpenService(serviceName)
	if err != nil {
		return fmt.Errorf("service %s is not installed", serviceName)
	}
	defer s.Close()
	_, _ = s.Control(svc.Stop)
	// Wait for the stop: the tunnel is torn down and the files are free
	// before an installer replaces or removes them.
	for deadline := time.Now().Add(30 * time.Second); time.Now().Before(deadline); time.Sleep(300 * time.Millisecond) {
		if st, err := s.Query(); err != nil || st.State == svc.Stopped {
			break
		}
	}
	if err := s.Delete(); err != nil {
		return err
	}
	// The users' access files went with the stop; the folder goes too, if
	// nothing else is in it (never more: os.Remove takes no tree).
	_ = os.Remove(access.ServiceDir())
	return nil
}

func controlService(start bool) error {
	m, err := mgr.Connect()
	if err != nil {
		return err
	}
	defer m.Disconnect()
	s, err := m.OpenService(serviceName)
	if err != nil {
		return err
	}
	defer s.Close()
	if start {
		return s.Start()
	}
	_, err = s.Control(svc.Stop)
	return err
}

// stopLimit is how long a stop of the service may take. The core bounds its
// own (daemon.Run, at most 24 s); this is for what it
// did not think of. uninstallService waits longer.
const stopLimit = 25 * time.Second

// coreService runs serve() under the Windows service manager.
type coreService struct{}

func (coreService) Execute(_ []string, requests <-chan svc.ChangeRequest, status chan<- svc.Status) (bool, uint32) {
	status <- svc.Status{State: svc.StartPending}
	state := serviceStateDir()
	_ = os.MkdirAll(state, 0o700)
	if f, err := openLog(filepath.Join(state, "core.log")); err == nil {
		log.SetOutput(f)
		defer f.Close()
	}
	clearRestartNeeded()
	// The core resolves names itself (the core's own process sends the
	// queries) instead of through the system's DNS client service: with the
	// kill switch on, DNS outside the VPN is blocked for every program but
	// this one (internal/wfp), and the core must still find its relay, the
	// hub and subscriptions while it is held.
	net.DefaultResolver.PreferGo = true
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	var shuttingDown atomic.Bool
	// Sign-ins, unlocks and sign-outs, for the users' access files. Never
	// waited on: when it is full the next check finds the change.
	sessions := make(chan access.SessionEvent, 16)
	done := make(chan error, 1)
	// The installer leaves the choices of its window beside the programs.
	setupDir := ""
	if exe, err := os.Executable(); err == nil {
		setupDir = filepath.Dir(exe)
	}
	go func() {
		done <- serve(ctx, serveOptions{
			setupDir:       setupDir,
			state:          state,
			listen:         defaultListen,
			access:         func(port int) (access.Authorizer, func(), error) { return userAccess(port, sessions) },
			systemShutdown: shuttingDown.Load,
			// The installer waits for it (packaging/windows/setup.toml).
			readyFile:    filepath.Join(state, readyFile),
			startedAgain: true, // the recovery actions
		})
	}()
	status <- svc.Status{State: svc.Running, Accepts: svc.AcceptStop | svc.AcceptShutdown | svc.AcceptSessionChange}
	return attend(requests, status, done, sessions, stopLimit, func(shutdown bool) {
		shuttingDown.Store(shutdown)
		cancel()
	})
}

// attend answers the service manager until the core has ended (done), or has
// not within limit after stop was called, and returns what Execute does.
func attend(requests <-chan svc.ChangeRequest, status chan<- svc.Status, done <-chan error, sessions chan<- access.SessionEvent,
	limit time.Duration, stop func(shutdown bool)) (bool, uint32) {
	// Set at a stop: when it is no longer waited for. Requests are answered
	// until then, or the service manager would wait for its own timeout.
	var giveUp <-chan time.Time
	for {
		select {
		case <-giveUp:
			log.Printf("the core did not stop in %s: the process ends", limit)
			return false, 0
		case err := <-done:
			if err != nil {
				log.Printf("core stopped: %v", err)
			}
			if err != nil && giveUp == nil {
				return true, 1 // non-zero: the recovery actions restart us
			}
			return false, 0
		case r := <-requests:
			switch r.Cmd {
			case svc.Interrogate:
				status <- r.CurrentStatus
			case svc.SessionChange:
				// Only the event's kind is read: its data (the session's
				// number) is the service manager's memory, valid only while
				// it waits for the answer, which svc gives before this runs.
				// Every check reads all the sessions anew.
				if ev, ok := sessionEvent(r.EventType); ok {
					select {
					case sessions <- ev:
					default:
					}
				}
			case svc.Stop, svc.Shutdown:
				if giveUp != nil {
					continue
				}
				status <- svc.Status{State: svc.StopPending, WaitHint: uint32(limit / time.Millisecond)}
				giveUp = time.After(limit)
				stop(r.Cmd == svc.Shutdown)
			}
		}
	}
}

// userAccess gives every user signed in to the computer an access file of
// their own with the API's port and a token of their own, and keeps the
// files in line with the sessions (sec-auth-object, sec-net-listen). The
// tokens tell the API who calls and whether they are an administrator.
func userAccess(port int, sessions <-chan access.SessionEvent) (access.Authorizer, func(), error) {
	dir, err := access.OpenDir(access.ServiceDir(), port, access.SessionUsers)
	if err != nil {
		return nil, nil, err
	}
	stop := make(chan struct{})
	watching := make(chan struct{})
	go func() {
		defer close(watching)
		dir.Watch(stop, sessions, time.Minute)
	}()
	return dir, func() {
		close(stop)
		<-watching
		dir.Close()
	}, nil
}

// sessionEvent is what a session change means for the access files.
func sessionEvent(kind uint32) (access.SessionEvent, bool) {
	switch kind {
	case windows.WTS_SESSION_LOGON, windows.WTS_SESSION_UNLOCK, windows.WTS_CONSOLE_CONNECT,
		windows.WTS_REMOTE_CONNECT, windows.WTS_SESSION_CREATE:
		return access.SessionStarted, true
	case windows.WTS_SESSION_LOGOFF, windows.WTS_SESSION_TERMINATE:
		return access.SessionEnded, true
	}
	return 0, false
}

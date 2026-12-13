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
		return installService()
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

func installService() error {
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
	// keys); the API token file is opened up separately at each start.
	// Only the state folder: %ProgramData%\Nearspan also holds the
	// installer's log.
	if out, err := exec.Command("icacls", state, "/setowner", "*S-1-5-32-544", "/T", "/C").CombinedOutput(); err != nil {
		return fmt.Errorf("take ownership of %s: %v: %s", state, err, out)
	}
	// A folder a user made before the install may carry their own explicit
	// entries: the folder gets exactly SYSTEM and Administrators, and
	// everything in it only what it inherits from there.
	if err := protectStateDir(state); err != nil {
		return err
	}
	if s, err := m.OpenService(serviceName); err == nil {
		s.Close()
		return fmt.Errorf("service %s is already installed", serviceName)
	}
	s, err := m.CreateService(serviceName, exe, mgr.Config{
		DisplayName: "Nearspan",
		Description: "Nearspan: VPN, private network and remote desktop",
		StartType:   mgr.StartAutomatic,
		// Its own service SID: the kill switch's firewall filters let
		// exactly this service through by it.
		SidType: windows.SERVICE_SID_TYPE_UNRESTRICTED,
	}, "service", "run")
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
	return s.Start()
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
	return s.Delete()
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
	// The core resolves names itself (the core's own process sends the
	// queries) instead of through the system's DNS client service: with the
	// kill switch on, DNS outside the VPN is blocked for every program but
	// this one (internal/wfp), and the core must still find its relay, the
	// hub and subscriptions while it is held.
	net.DefaultResolver.PreferGo = true
	ctx, cancel := context.WithCancel(context.Background())
	var shuttingDown atomic.Bool
	done := make(chan error, 1)
	go func() {
		done <- serve(ctx, serveOptions{
			state:          state,
			listen:         "127.0.0.1:47321",
			afterToken:     shareTokenWithUsers,
			systemShutdown: shuttingDown.Load,
		})
	}()
	status <- svc.Status{State: svc.Running, Accepts: svc.AcceptStop | svc.AcceptShutdown}
	for {
		select {
		case err := <-done:
			cancel()
			if err != nil {
				log.Printf("core stopped: %v", err)
				return true, 1 // non-zero: the recovery actions restart us
			}
			return false, 0
		case r := <-requests:
			switch r.Cmd {
			case svc.Interrogate:
				status <- r.CurrentStatus
			case svc.Stop, svc.Shutdown:
				shuttingDown.Store(r.Cmd == svc.Shutdown)
				status <- svc.Status{State: svc.StopPending}
				cancel()
				<-done
				return false, 0
			}
		}
	}
}

// shareTokenWithUsers lets signed-in users' UI read (only) the API token.
func shareTokenWithUsers(path string) error {
	out, err := exec.Command("icacls", path, "/grant", "*S-1-5-32-545:R").CombinedOutput()
	if err != nil {
		return fmt.Errorf("%v: %s", err, out)
	}
	return nil
}

// openLog appends to the core log, starting over above 5 MB.
func openLog(path string) (*os.File, error) {
	if info, err := os.Stat(path); err == nil && info.Size() > 5<<20 {
		_ = os.Rename(path, path+".1")
	}
	return os.OpenFile(path, os.O_CREATE|os.O_APPEND|os.O_WRONLY, 0o600)
}

// Package daemon runs one core instance: the local API on loopback, the
// connection supervisor (auto-connect and retries) and the config refresher.
// The Windows program (console and service) and the Android library share it.
package daemon

import (
	"context"
	"errors"
	"fmt"
	"io"
	"log"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"runtime/debug"
	"strconv"
	"time"

	"github.com/ProAnima/nearspan/core/access"
	"github.com/ProAnima/nearspan/core/api"
	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/crashreport"
	"github.com/ProAnima/nearspan/core/internal/netroute"
	"github.com/ProAnima/nearspan/core/killswitch"
	"github.com/ProAnima/nearspan/core/machine"
	"github.com/ProAnima/nearspan/core/preflight"
	"github.com/ProAnima/nearspan/core/service"
	"github.com/ProAnima/nearspan/core/update"
	"github.com/ProAnima/nearspan/core/version"
	"github.com/ProAnima/nearspan/core/wifi"
)

// Options configure one core instance.
type Options struct {
	StateDir string
	// Listen is the loopback address the local API tries first. When that
	// port is taken it listens on a free one the system picks: another
	// program holding the port never keeps the core (the VPN, the kill
	// switch) from starting. Clients find the port in the access file.
	Listen string
	// FixedPort: Listen or nothing. On iOS the app's core and the packet
	// tunnel's take turns on one state folder, and the port is what keeps
	// a second one from starting while the first still runs (docs/apple.md).
	// Elsewhere a lock file in the state folder does that.
	FixedPort bool
	Platform  configgen.Platform
	// Connect connects right away (in addition to auto-connect).
	Connect bool
	// BaseContext carries platform services into sing-box (Android passes
	// its VpnService bridge here); nil uses context.Background.
	BaseContext context.Context
	// DeviceName names the device at enrollment (see service.Options).
	DeviceName string
	// Access, when set, gives every user of the computer an access file of
	// their own and tells the API who calls (the Windows service:
	// access.Dir). It is called once the API's port is bound, with that
	// port; the function it returns runs at the stop. Unset: one token in
	// <state>/api.json, readable by the owner only, whose holder may do
	// everything (a core run by one person).
	Access func(port int) (access.Authorizer, func(), error)
	// SystemShutdown, asked when the core stops, reports whether the
	// computer is shutting down (the Windows service is told so): the VPN
	// then comes back at the next start only if auto-connect is on. Any other
	// stop (an update, a crash) keeps the user's intent.
	SystemShutdown func() bool
	// Ready is called with the API address once it accepts connections.
	Ready func(addr string)
	// ReadyFile, when set, is written (the port) once the API accepts
	// connections and the access files are there, and removed at the stop:
	// the installer waits for it to know the new service is up.
	ReadyFile string
	// StartedAgain: whoever runs the core starts it again when Run returns an
	// error (Windows' service manager, systemd). The healer may then end it
	// (service.Options.Restart).
	StartedAgain bool
	restart      chan struct{} // the healer's request; tests make their own
	// Started is called with the service once it exists (Android keeps it
	// to pass on what only the system knows, like a revoked VPN).
	Started func(*service.Service)
	// OnHold: see service.Options.
	OnHold func(hold bool)
	// Server: the private network only, no VPN (service.Options.Server).
	Server bool
	// JoinFile: see service.Options.JoinFile.
	JoinFile string
	// SetupDir, when set, is the folder where the installer leaves what was
	// chosen in its window (service.TakeSetupChoice; the Windows service).
	SetupDir string
	// Small: the core runs in a process the system holds to a few tens of
	// megabytes (the iOS packet tunnel, docs/apple.md). No update checks
	// (the App Store updates the app) and no route reports run, and the
	// traffic log keeps fewer connections.
	Small bool
	// NoTunnel: see service.Options.NoTunnel.
	NoTunnel bool
}

// smallTrafficLog is how many connections the traffic log keeps in a Small
// core.
const smallTrafficLog = 500

// Run serves until ctx ends.
func Run(ctx context.Context, o Options) error {
	host, _, err := net.SplitHostPort(o.Listen)
	if err != nil || (host != "127.0.0.1" && host != "::1" && host != "localhost") {
		return fmt.Errorf("the local API must listen on loopback, got %q", o.Listen)
	}
	if err := os.MkdirAll(o.StateDir, 0o700); err != nil {
		return err
	}
	// One core per state folder: while another holds it (on iOS the port
	// tells, see FixedPort) this one gives up before it writes a token or
	// opens anything.
	if !o.FixedPort {
		release, err := lockState(filepath.Join(o.StateDir, lockFile))
		if err != nil {
			return err
		}
		defer release()
	}
	ln, err := listen(o.Listen, o.FixedPort)
	if err != nil {
		return err
	}
	defer ln.Close()
	port := ln.Addr().(*net.TCPAddr).Port
	keepCrashes(o.StateDir)
	var svc *service.Service
	// The usage statistics, when they run (a released build): turning them
	// off or deleting the person's data erases what waits to be sent.
	var stats *update.Stats
	eraseStats := func() {
		if stats == nil {
			// Not running (yet): what an earlier run left on disk goes.
			(&update.Stats{Dir: o.StateDir}).Erase()
			return
		}
		stats.Erase()
	}
	// The statistics and the update checks send the same install id
	// (ProAnima Brand rule stat-updates); turning the statistics off
	// replaces it (stat-switch), and the app shows the one before until the
	// person closes the message (stat-number-old).
	installID := update.LoadInstallID(o.StateDir)
	settings := func() contract.LocalSettings {
		if svc == nil {
			return contract.LocalSettings{}
		}
		return svc.Settings()
	}
	channel := func() string { return settings().UpdateChannel }
	updater, err := update.New(update.Options{
		Hub: update.HubURL, Project: update.Project, Current: version.Version,
		Target: update.Target(), Arch: update.Arch(), Platform: update.PlatformName(),
		Dir:       filepath.Join(o.StateDir, "updates"),
		PublicKey: update.PublicKey, InstallID: installID.Get, Channel: channel,
	})
	if err != nil {
		return err
	}
	trafficLog := 0 // the service's default
	if o.Small {
		trafficLog = smallTrafficLog
	}
	restart := o.restart
	if restart == nil {
		restart = make(chan struct{}, 1)
	}
	var restartCore func()
	if o.StartedAgain {
		restartCore = func() {
			select {
			case restart <- struct{}{}:
			default:
			}
		}
	}
	svc, err = service.New(service.Options{
		Restart:        restartCore,
		StateDir:       o.StateDir,
		Platform:       o.Platform,
		LogPath:        filepath.Join(o.StateDir, "sing-box.log"),
		BaseContext:    o.BaseContext,
		DeviceName:     o.DeviceName,
		KillSwitch:     killswitch.ForPlatform(o.Platform),
		KillSwitchHeld: killswitch.HeldFor(o.Platform),
		RouteOwner:     netroute.ForSystem(),
		WiFi:           wifi.ForPlatform(o.Platform),
		Updater:        updater,
		InstallUpdate:  installerFor(o.Platform, o.StateDir),
		OnHold:         o.OnHold,
		TrafficLog:     trafficLog,
		NoTunnel:       o.NoTunnel,
		OnStatsOff: func() {
			eraseStats()
			if err := installID.Replace(); err != nil {
				log.Printf("stats: the new install id is not saved: %v", err)
			}
		},
		InstallID:              installID.Get,
		PreviousInstallIDs:     installID.Previous,
		ClosePreviousInstallID: installID.ClosePrevious,
		Server:                 o.Server,
		MachineIDs:             machine.IDs,
		JoinFile:               o.JoinFile,
		Preflight:              func() []preflight.Problem { return preflight.Check(configgen.MeshAdapter) },
		OnErase: func() {
			// The app's question has shown the id. Statistics that were on
			// went off with the settings (OnStatsOff), so the other users of
			// the computer still learn it.
			eraseStats()
			if err := installID.Renew(); err != nil {
				log.Printf("erase: the new install id is not saved: %v", err)
			}
		},
	})
	if err != nil {
		return err
	}
	if o.SetupDir != "" {
		// Before anyone can ask for the settings, and before the statistics run.
		if err := svc.TakeSetupChoice(o.SetupDir); err != nil {
			log.Printf("setup: the choice made in the installer is not saved: %v", err)
		}
	}
	if o.Started != nil {
		o.Started(svc)
	}
	// After an update this core installed itself: bring the window back
	// where it was, and tell the hub.
	relaunch, updated := update.TakeRelaunch(o.StateDir)
	if updated && o.Platform == configgen.Windows {
		go reopenWindow(relaunch)
	}
	// The access files only now that the port is bound: they name it, and
	// their tokens are new at every start.
	auth, closeAccess, err := grantAccess(o, port)
	if err != nil {
		return err
	}
	defer closeAccess()
	server := &http.Server{Handler: api.HandlerFor(svc, auth), ReadHeaderTimeout: 5 * time.Second}
	go func() {
		if err := server.Serve(ln); err != nil && !errors.Is(err, http.ErrServerClosed) {
			log.Printf("api: %v", err)
		}
	}()
	log.Printf("local API on http://%s", ln.Addr())
	if o.ReadyFile != "" {
		if err := os.WriteFile(o.ReadyFile, []byte(strconv.Itoa(port)+"\n"), 0o600); err != nil {
			log.Printf("ready file: %v", err)
		}
		defer os.Remove(o.ReadyFile)
	}
	if o.Ready != nil {
		o.Ready(ln.Addr().String())
	}

	bg, stopBG := context.WithCancel(context.Background())
	defer stopBG()
	go svc.RunRefresher(bg)
	go svc.RunSupervisor(bg)
	go svc.RunHealer(bg)
	go svc.RunPeerInfo(bg)
	go svc.RunJoinFile(bg)
	if !o.Small {
		go svc.RunReports(bg)
		go updater.Run(bg)
	}
	if version.Released() {
		s := &update.Stats{
			Hub: update.HubURL, Project: update.Project, Version: version.Version,
			Target: update.Target(), Arch: update.Arch(),
			InstallID: installID.Get, Channel: channel,
			Enabled:          func() bool { return settings().StatsOn() },
			JustUpdatedEvent: updated,
			Dir:              o.StateDir,
		}
		stats = s
		go s.Run(bg)
	}
	if o.Connect {
		if err := svc.Start(bg); err != nil {
			log.Printf("connect: %v (retrying in the background)", err)
		}
	}

	var again error
	select {
	case <-ctx.Done():
		log.Print("shutting down")
	case <-restart:
		again = errRestart
		log.Print("shutting down to be started again")
	}
	stopBG()
	shutdown, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	_ = server.Shutdown(shutdown)
	// A stop of the core is not the user pressing Disconnect: the intent
	// stays, only the engines are torn down. A computer that shuts down is
	// the exception: auto-connect alone decides what happens at its start.
	if o.SystemShutdown != nil && o.SystemShutdown() {
		svc.ForgetIntentUnlessAutoConnect()
	}
	return errors.Join(again, svc.Shutdown())
}

// errRestart: the core ended itself to be started again.
var errRestart = errors.New("the VPN did not recover: the core restarts")

// lockFile in the state folder is held by the core that uses the folder.
const lockFile = "core.lock"

// errStateBusy: another core runs on the same state folder.
var errStateBusy = errors.New("another core runs on this state folder")

// listen binds the local API to addr, or, unless fixed, to a free port of
// the same loopback address when addr's port is taken.
func listen(addr string, fixed bool) (net.Listener, error) {
	ln, err := net.Listen("tcp", addr)
	if err == nil || fixed {
		return ln, err
	}
	host, _, _ := net.SplitHostPort(addr)
	alt, err2 := net.Listen("tcp", net.JoinHostPort(host, "0"))
	if err2 != nil {
		return nil, errors.Join(err, err2)
	}
	log.Printf("local API: %s is taken (%v); listening on %s instead", addr, err, alt.Addr())
	return alt, nil
}

// grantAccess writes the access files for the bound port and returns who
// may call the API. A token file of a core up to 0.5 goes: on Windows the
// service's was readable by every user.
func grantAccess(o Options, port int) (access.Authorizer, func(), error) {
	if err := os.Remove(filepath.Join(o.StateDir, access.LegacyTokenFile)); err == nil {
		log.Printf("access: removed the old shared %s", access.LegacyTokenFile)
	}
	if o.Access != nil {
		auth, stop, err := o.Access(port)
		if err != nil {
			// The VPN and the kill switch keep running; nobody can reach
			// the API until the next start.
			log.Printf("access: %v; the local API refuses every request", err)
			return access.Nobody{}, func() {}, nil
		}
		return auth, stop, nil
	}
	token, err := access.NewToken()
	if err != nil {
		return nil, nil, err
	}
	if err := access.WriteOwnerOnly(filepath.Join(o.StateDir, access.FileName), access.File{Port: port, Token: token}); err != nil {
		return nil, nil, err
	}
	return access.Single(token), func() {}, nil
}

// CrashLog (in the state directory) keeps the trace of a crash: a Windows
// service's stderr goes nowhere, so without it a crash leaves no trace.
const CrashLog = "crash.log"

// keepCrashes sends the runtime's crash output (an unrecovered panic in any
// goroutine, a fatal error) to the crash log in stateDir as well as stderr;
// each run's output comes after a start mark, and a log grown past 1 MB
// starts over. A crash of the run before this one becomes a report for the
// app to ask about first (crashreport.Collect).
func keepCrashes(stateDir string) {
	path := filepath.Join(stateDir, CrashLog)
	if id, err := crashreport.Collect(stateDir, path, filepath.Join(stateDir, "core.log"), time.Now()); err != nil {
		log.Printf("crash report: %v", err)
	} else if id != "" {
		log.Printf("the last run crashed: kept as crash report %s", id)
	}
	if info, err := os.Stat(path); err == nil && info.Size() > 1<<20 {
		_ = os.Remove(path)
	}
	f, err := os.OpenFile(path, os.O_CREATE|os.O_APPEND|os.O_WRONLY, 0o600)
	if err != nil {
		return
	}
	_, _ = io.WriteString(f, crashreport.StartMark(time.Now(), version.Version))
	if err := debug.SetCrashOutput(f, debug.CrashOptions{}); err != nil {
		log.Printf("crash log: %v", err)
	}
	_ = f.Close() // SetCrashOutput keeps its own duplicate
}

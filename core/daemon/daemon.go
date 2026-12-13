// Package daemon runs one core instance: the local API on loopback, the
// connection supervisor (auto-connect and retries) and the config refresher.
// The Windows program (console and service) and the Android library share it.
package daemon

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"errors"
	"fmt"
	"log"
	"net"
	"net/http"
	"os"
	"path/filepath"
	"runtime/debug"
	"time"

	"github.com/ProAnima/nearspan/core/api"
	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/killswitch"
	"github.com/ProAnima/nearspan/core/service"
	"github.com/ProAnima/nearspan/core/update"
	"github.com/ProAnima/nearspan/core/version"
	"github.com/ProAnima/nearspan/core/wifi"
)

// Options configure one core instance.
type Options struct {
	StateDir string
	// Listen is the loopback address of the local API.
	Listen   string
	Platform configgen.Platform
	// Connect connects right away (in addition to auto-connect).
	Connect bool
	// BaseContext carries platform services into sing-box (Android passes
	// its VpnService bridge here); nil uses context.Background.
	BaseContext context.Context
	// DeviceName names the device at enrollment (see service.Options).
	DeviceName string
	// AfterToken runs once the API token file is written (the Windows
	// service makes it readable for the signed-in user's UI).
	AfterToken func(path string) error
	// SystemShutdown, asked when the core stops, reports whether the
	// computer is shutting down (the Windows service is told so): the VPN
	// then comes back at the next start only if auto-connect is on. Any other
	// stop (an update, a crash) keeps the user's intent.
	SystemShutdown func() bool
	// Ready is called with the API address once it accepts connections.
	Ready func(addr string)
	// Started is called with the service once it exists (Android keeps it
	// to pass on what only the system knows, like a revoked VPN).
	Started func(*service.Service)
	// OnHold: see service.Options.
	OnHold func(hold bool)
	// Small: the core runs in a process the system holds to a few tens of
	// megabytes (the iOS packet tunnel, docs/apple.md). No update checks
	// (the App Store updates the app) and no route reports run, and the
	// traffic log keeps fewer connections.
	Small bool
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
	// The port first: while another core holds it (on Apple the app's core
	// until it has handed over to the tunnel) this one gives up before it
	// writes a token or opens anything.
	ln, err := net.Listen("tcp", o.Listen)
	if err != nil {
		return err
	}
	defer ln.Close()
	keepCrashes(filepath.Join(o.StateDir, CrashLog))
	var svc *service.Service
	// The statistics and the update checks send the same install id
	// (ProAnima Brand rule stat-updates); turning the statistics off
	// replaces it (stat-switch).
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
	svc, err = service.New(service.Options{
		StateDir:      o.StateDir,
		Platform:      o.Platform,
		LogPath:       filepath.Join(o.StateDir, "sing-box.log"),
		BaseContext:   o.BaseContext,
		DeviceName:    o.DeviceName,
		KillSwitch:    killswitch.ForPlatform(o.Platform),
		WiFi:          wifi.ForPlatform(o.Platform),
		Updater:       updater,
		InstallUpdate: installerFor(o.Platform, o.StateDir),
		OnHold:        o.OnHold,
		TrafficLog:    trafficLog,
		OnStatsOff: func() {
			if err := installID.Renew(); err != nil {
				log.Printf("stats: the new install id is not saved: %v", err)
			}
		},
	})
	if err != nil {
		return err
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
	tokenPath := filepath.Join(o.StateDir, "api.token")
	token, err := NewToken(tokenPath)
	if err != nil {
		return err
	}
	if o.AfterToken != nil {
		if err := o.AfterToken(tokenPath); err != nil {
			log.Printf("token permissions: %v", err)
		}
	}
	server := &http.Server{Handler: api.Handler(svc, token), ReadHeaderTimeout: 5 * time.Second}
	go func() {
		if err := server.Serve(ln); err != nil && !errors.Is(err, http.ErrServerClosed) {
			log.Printf("api: %v", err)
		}
	}()
	log.Printf("local API on http://%s", ln.Addr())
	if o.Ready != nil {
		o.Ready(ln.Addr().String())
	}

	bg, stopBG := context.WithCancel(context.Background())
	defer stopBG()
	go svc.RunRefresher(bg)
	go svc.RunSupervisor(bg)
	go svc.RunPeerInfo(bg)
	if !o.Small {
		go svc.RunReports(bg)
		go updater.Run(bg)
	}
	if version.Released() {
		stats := &update.Stats{
			Hub: update.HubURL, Project: update.Project, Version: version.Version,
			Target: update.Target(), Arch: update.Arch(),
			InstallID: installID.Get, Channel: channel,
			Enabled:          func() bool { return settings().StatsOn() },
			JustUpdatedEvent: updated,
		}
		go stats.Run(bg)
	}
	if o.Connect {
		if err := svc.Start(bg); err != nil {
			log.Printf("connect: %v (retrying in the background)", err)
		}
	}

	<-ctx.Done()
	log.Print("shutting down")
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
	return svc.Shutdown()
}

// NewToken writes a fresh random API token readable only by the owner.
func NewToken(path string) (string, error) {
	buf := make([]byte, 32)
	if _, err := rand.Read(buf); err != nil {
		return "", err
	}
	token := hex.EncodeToString(buf)
	if err := os.WriteFile(path, []byte(token), 0o600); err != nil {
		return "", err
	}
	return token, nil
}

// CrashLog (in the state directory) keeps the trace of a crash: a Windows
// service's stderr goes nowhere, so without it a crash leaves no trace.
const CrashLog = "crash.log"

// keepCrashes sends the runtime's crash output (an unrecovered panic in any
// goroutine, a fatal error) to path as well as stderr; each crash is
// appended, and a log grown past 1 MB starts over.
func keepCrashes(path string) {
	if info, err := os.Stat(path); err == nil && info.Size() > 1<<20 {
		_ = os.Remove(path)
	}
	f, err := os.OpenFile(path, os.O_CREATE|os.O_APPEND|os.O_WRONLY, 0o600)
	if err != nil {
		return
	}
	fmt.Fprintf(f, "\n== core started %s ==\n", time.Now().Format(time.RFC3339))
	if err := debug.SetCrashOutput(f, debug.CrashOptions{}); err != nil {
		log.Printf("crash log: %v", err)
	}
	_ = f.Close() // SetCrashOutput keeps its own duplicate
}

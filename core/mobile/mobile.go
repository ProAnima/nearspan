// Package mobile is nearspan-core for Android, bound with gomobile into an
// AAR, and for iOS and macOS, bound into an xcframework. The app's
// VpnService (Android) or the Network Extension's packet tunnel provider
// (Apple) implements Platform; Start runs the same core as on Windows
// (package daemon), so the Flutter UI talks to the same local API on
// 127.0.0.1. On Apple the app runs the core itself while the tunnel is off
// and hands it to the extension for the tunnel (docs/apple.md).
//
// Only gomobile-friendly types cross the boundary: strings, ints, bools and
// interfaces with such methods.
package mobile

import (
	"context"
	"errors"
	"io/fs"
	"log"
	"os"
	"path/filepath"
	"runtime/debug"
	"sync"
	"sync/atomic"

	"github.com/sagernet/sing-box/adapter"
	"github.com/sagernet/sing/service"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/daemon"
	coresvc "github.com/ProAnima/nearspan/core/service"
)

// Platform is implemented by the Android VpnService and by the Apple
// packet tunnel provider (and, on Apple, by the app while the tunnel is
// off: its OpenTun hands the core over to the extension).
type Platform interface {
	// OpenTun builds the VPN interface (VpnService.Builder) from options
	// and returns its file descriptor; the core takes ownership.
	OpenTun(options *TunOptions) (int32, error)
	// Protect keeps a socket out of the VPN (VpnService.protect).
	Protect(fd int32) error
	// StartNetworkMonitor reports the default network now and on every
	// change (Wi-Fi, mobile data, none).
	StartNetworkMonitor(listener NetworkListener) error
	CloseNetworkMonitor() error
	// InterfacesJSON lists the device's network interfaces as a JSON array
	// of {name, index, mtu, flags, type, addresses, dns, gateways, metered}.
	InterfacesJSON() (string, error)
	// FindOwnerPackage names the app that owns a connection, for app rules;
	// "" when unknown.
	FindOwnerPackage(ipProtocol int32, sourceAddress string, sourcePort int32,
		destinationAddress string, destinationPort int32) (string, error)
	// Hold says whether the core has, or is trying to get, a VPN interface
	// (the VPN is on or wanted, or the private network is): the app keeps
	// its foreground service and notification exactly while it does.
	Hold(hold bool)
}

// NetworkListener receives default-network changes; index -1 means no
// network.
type NetworkListener interface {
	UpdateDefaultInterface(name string, index int32, expensive bool)
}

// TunOptions describe the VPN interface to build. Address and route lists
// are comma-separated prefixes ("10.0.0.1/30,fd00::1/126").
type TunOptions struct {
	MTU          int32
	Inet4Address string
	Inet6Address string
	Inet4Routes  string
	Inet6Routes  string
	DNSServers   string
	// ExcludePackages are apps left out of the VPN (comma-separated): a
	// package name, a prefix ending in "*" to match against the installed
	// apps, or "!name" for one that stays in although a prefix matches.
	ExcludePackages string
}

// DefaultListen is where the Flutter UI finds the core.
const DefaultListen = "127.0.0.1:47321"

var (
	mu      sync.Mutex
	stop    context.CancelFunc
	stopped chan struct{}
	core    *coresvc.Service
	running string // the state directory of the running core

	// networkExtension: this process is a Network Extension (Apple).
	networkExtension atomic.Bool
	// owner of the state files on macOS, where the system extension runs
	// as root and the app as the signed-in user; -1 leaves them as made.
	ownerMu            sync.Mutex
	ownerUID, ownerGID = -1, -1
)

// SetNetworkExtension says that this process is Apple's packet tunnel
// provider; call it before Start there. sing-box then sizes its tunnel for
// a Network Extension, and on iOS, where the system kills an extension
// that grows past about 50 MB, the Go runtime collects garbage early and
// keeps under a soft limit of its own (docs/apple.md). Not by GOOS: the
// macOS library is built for GOOS ios too (gomobile).
func SetNetworkExtension(on bool) {
	networkExtension.Store(on)
	if on && platformKind == configgen.IOS {
		debug.SetGCPercent(50)
		debug.SetMemoryLimit(iosMemoryLimit)
	}
}

// iosMemoryLimit is the Go runtime's soft limit in the iOS packet tunnel:
// under the system's 50 MB, with room for what is not Go's heap.
const iosMemoryLimit = 36 << 20

// SetStateOwner gives the state files to uid:gid (macOS: the system
// extension runs as root, but the app, which runs the core while the
// tunnel is off and reads the API token, runs as the user). Call it before
// Start; the token is handed over as soon as it is written, the rest when
// the core stops. Negative values leave the files as made.
func SetStateOwner(uid, gid int32) {
	ownerMu.Lock()
	defer ownerMu.Unlock()
	ownerUID, ownerGID = int(uid), int(gid)
}

// giveToOwner hands path, and everything under it, to the state owner.
func giveToOwner(path string) {
	ownerMu.Lock()
	uid, gid := ownerUID, ownerGID
	ownerMu.Unlock()
	if uid < 0 {
		return
	}
	_ = filepath.WalkDir(path, func(p string, _ fs.DirEntry, err error) error {
		if err == nil {
			if err := os.Lchown(p, uid, gid); err != nil {
				log.Printf("mobile: owner of %s: %v", p, err)
			}
		}
		return nil
	})
}

// Start runs the core with its state in stateDir and returns once the local
// API accepts connections. deviceName names the phone at enrollment
// ("Pixel 8", not Android's "localhost"). Calling it while running does
// nothing.
func Start(stateDir, deviceName string, platform Platform) error {
	mu.Lock()
	defer mu.Unlock()
	if stop != nil {
		return nil
	}
	if platform == nil {
		return errors.New("mobile: platform is required")
	}
	if err := os.MkdirAll(stateDir, 0o700); err != nil {
		return err
	}
	// Anything still relative resolves into the app's files, not "/".
	_ = os.Chdir(stateDir)
	if f, err := os.OpenFile(filepath.Join(stateDir, "core.log"), os.O_CREATE|os.O_APPEND|os.O_WRONLY, 0o600); err == nil {
		log.SetOutput(f)
	}
	wrapper := &platformWrapper{p: platform}
	base := service.ContextWith[adapter.PlatformInterface](context.Background(), wrapper)

	ctx, cancel := context.WithCancel(context.Background())
	ready := make(chan error, 1)
	done := make(chan struct{})
	go func() {
		defer close(done)
		err := daemon.Run(ctx, daemon.Options{
			StateDir:    stateDir,
			Listen:      DefaultListen,
			Platform:    platformKind,
			BaseContext: base,
			DeviceName:  deviceName,
			Ready:       func(string) { ready <- nil },
			OnHold:      platform.Hold,
			AfterToken: func(path string) error {
				giveToOwner(path)
				return nil
			},
			// Under mu: Start holds it until the API is up.
			Started: func(s *coresvc.Service) { core = s },
		})
		if err != nil {
			log.Printf("core: %v", err)
		}
		select {
		case ready <- err:
		default:
		}
	}()
	if err := <-ready; err != nil {
		cancel()
		<-done
		return err
	}
	stop, stopped, running = cancel, done, stateDir
	return nil
}

// Stop shuts the core down and waits for it.
func Stop() {
	mu.Lock()
	cancel, done, dir := stop, stopped, running
	stop, stopped, core, running = nil, nil, nil, ""
	mu.Unlock()
	if cancel != nil {
		cancel()
		<-done
		giveToOwner(dir)
	}
}

// Revoked tells the core that Android took the VPN interface away: another
// VPN app took over, or the user disconnected this one in the system
// settings (VpnService.onRevoke). The VPN goes off instead of staying
// "connected" on a dead interface. It returns at once.
func Revoked() {
	mu.Lock()
	s := core
	mu.Unlock()
	if s != nil {
		go func() { _ = s.VPNRevoked() }()
	}
}

// AppsChanged tells the core that an app the VPN leaves out was installed:
// the interface names those apps when it is built, so a running one is
// rebuilt (otherwise the new app would sit inside the VPN until the next
// connect).
func AppsChanged() {
	mu.Lock()
	s := core
	mu.Unlock()
	if s != nil {
		go func() { _ = s.AppsChanged() }()
	}
}

// Running reports whether the core is up.
func Running() bool {
	mu.Lock()
	defer mu.Unlock()
	return stop != nil
}

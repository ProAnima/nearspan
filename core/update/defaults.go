package update

import (
	"crypto/rand"
	"fmt"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"sync"
)

const (
	// HubURL is ProAnima Hub, which decides which release an install runs.
	HubURL = "https://hub.proanima.net"
	// Project is Nearspan's name in the hub.
	Project = "nearspan"
	// PublicKey verifies every release (packaging: nearspan-release sign).
	// Its private half lives only on the release machine
	// (%USERPROFILE%\.proanima\nearspan-update.key). Replacing it means no
	// installed copy accepts an update any more.
	PublicKey = "RWQMfdjf1k04XtEnO6yQKQTrj8sQR/HU17EjS8tbQpZkd/qeMYBlihMd"
)

// Target names this system the way the hub does ("windows", "android").
func Target() string { return runtime.GOOS }

// PlatformName names this build's entry in latest.json. Android builds
// (net.proanima.nearspan) use "android-nearspan-<arch>"; Linux builds name
// their package too, "linux-<arch>-deb" or "linux-<arch>-rpm" (the server
// package "linux-<arch>-server-deb" or "-server-rpm"), so each install gets
// the package its system installs. A Linux build from no
// package (a developer's) names none and finds no update.
func PlatformName() string {
	if Target() == "android" {
		return "android-nearspan-" + Arch()
	}
	key := PlatformKey(Target(), Arch())
	if Target() == "linux" && packageFormat != "" {
		key += "-" + packageFormat
	}
	return key
}

// packageFormat is the Linux package this core came in, "deb" or "rpm", for
// the server package "server-deb" or "server-rpm", set when the package is
// built (packaging/linux: -ldflags -X).
var packageFormat string

// ServerPackage: this core came in the nearspan-server package, so it runs
// in server mode only, under its own unit and with a state folder of its
// own (docs/server.md).
func ServerPackage() bool { return strings.HasPrefix(packageFormat, "server-") }

// Unit is the systemd unit of the package this core came in.
func Unit() string {
	if ServerPackage() {
		return "nearspan-server.service"
	}
	return "nearspan.service"
}

// Arch names this architecture the way the hub (and Tauri) does.
func Arch() string {
	switch runtime.GOARCH {
	case "amd64":
		return "x86_64"
	case "arm64":
		return "aarch64"
	case "arm":
		return "armv7"
	case "386":
		return "i686"
	default:
		return runtime.GOARCH
	}
}

// InstallID is a random id made once per install and kept in dir: the hub
// counts installs and places them in a partial rollout by it. Nothing about
// the device is in it.
func InstallID(dir string) string {
	path := filepath.Join(dir, installIDFile)
	if data, err := os.ReadFile(path); err == nil {
		if id := strings.TrimSpace(string(data)); len(id) == 36 {
			return id
		}
	}
	id, _ := writeNewInstallID(dir)
	return id
}

const installIDFile = "install-id"

// writeNewInstallID makes a new random id (a version 4 UUID) and keeps it
// in dir. The id is good even when it could not be written.
func writeNewInstallID(dir string) (string, error) {
	var b [16]byte
	_, _ = rand.Read(b[:])
	b[6] = b[6]&0x0f | 0x40 // version 4
	b[8] = b[8]&0x3f | 0x80 // RFC 4122 variant
	id := fmt.Sprintf("%x-%x-%x-%x-%x", b[0:4], b[4:6], b[6:8], b[8:10], b[10:16])
	return id, os.WriteFile(filepath.Join(dir, installIDFile), []byte(id+"\n"), 0o600)
}

// InstallIDs holds the install id of a running core: the usage statistics
// and the update checks read it on every request, and turning the
// statistics off replaces it (Renew). Safe for concurrent use.
type InstallIDs struct {
	dir string
	mu  sync.Mutex
	id  string
}

// LoadInstallID reads the install id kept in dir, making one if there is
// none yet (see InstallID).
func LoadInstallID(dir string) *InstallIDs {
	return &InstallIDs{dir: dir, id: InstallID(dir)}
}

// Get returns the current install id.
func (i *InstallIDs) Get() string {
	i.mu.Lock()
	defer i.mu.Unlock()
	return i.id
}

// Renew replaces the install id with a new random one and keeps it, so
// that the events sent before cannot be tied to those sent after (ProAnima
// Brand rule stat-switch: the person turned the statistics off). The new
// id is in use even when it could not be written; the error says so.
func (i *InstallIDs) Renew() error {
	i.mu.Lock()
	defer i.mu.Unlock()
	id, err := writeNewInstallID(i.dir)
	i.id = id
	return err
}

package update

import (
	"crypto/rand"
	"fmt"
	"os"
	"path/filepath"
	"runtime"
	"slices"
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
// statistics off replaces it (Replace). Safe for concurrent use.
type InstallIDs struct {
	dir string
	mu  sync.Mutex
	id  string
	// previous are the ids Replace put away, the latest first. In memory
	// only: never in a file, a log or the copy of the person's data.
	previous []previousID
}

// previousID is an install id the statistics were sent under until they
// were turned off.
type previousID struct {
	id string
	// closed holds the callers of the API who have closed the message about
	// it (access.Caller.SID; "" for the one user of a core of their own).
	closed map[string]bool
}

// maxPrevious bounds the ids kept: somebody turning the statistics on and
// off all day must not fill the memory.
const maxPrevious = 10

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
// that what was sent before cannot be tied to what is sent after. The new
// id is in use even when it could not be written; the error says so.
func (i *InstallIDs) Renew() error {
	i.mu.Lock()
	defer i.mu.Unlock()
	return i.renewLocked()
}

func (i *InstallIDs) renewLocked() error {
	id, err := writeNewInstallID(i.dir)
	i.id = id
	return err
}

// Replace renews the install id because the statistics were turned off
// (ProAnima Brand rule stat-switch) and remembers the one before for the
// person: the studio finds the statistics already sent only by it
// (stat-number-old). See Previous.
func (i *InstallIDs) Replace() error {
	i.mu.Lock()
	defer i.mu.Unlock()
	if i.id != "" {
		i.previous = slices.Insert(i.previous, 0, previousID{id: i.id, closed: map[string]bool{}})
		i.previous = i.previous[:min(len(i.previous), maxPrevious)]
	}
	return i.renewLocked()
}

// Previous returns the ids replaced while this core runs whose message
// caller has not closed, the latest first.
func (i *InstallIDs) Previous(caller string) []string {
	i.mu.Lock()
	defer i.mu.Unlock()
	var ids []string
	for _, p := range i.previous {
		if !p.closed[caller] {
			ids = append(ids, p.id)
		}
	}
	return ids
}

// ClosePrevious: caller has read the message about the previous id. It
// stays for the other users of the computer, whose statistics went under
// the same id.
func (i *InstallIDs) ClosePrevious(caller, id string) {
	i.mu.Lock()
	defer i.mu.Unlock()
	for _, p := range i.previous {
		if p.id == id {
			p.closed[caller] = true
		}
	}
}

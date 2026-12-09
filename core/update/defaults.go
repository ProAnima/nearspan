package update

import (
	"crypto/rand"
	"fmt"
	"os"
	"path/filepath"
	"runtime"
	"strings"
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
// (net.proanima.nearspan) use "android-nearspan-<arch>".
func PlatformName() string {
	if Target() == "android" {
		return "android-nearspan-" + Arch()
	}
	return PlatformKey(Target(), Arch())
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
	path := filepath.Join(dir, "install-id")
	if data, err := os.ReadFile(path); err == nil {
		if id := strings.TrimSpace(string(data)); len(id) == 36 {
			return id
		}
	}
	var b [16]byte
	_, _ = rand.Read(b[:])
	b[6] = b[6]&0x0f | 0x40 // version 4
	b[8] = b[8]&0x3f | 0x80 // RFC 4122 variant
	id := fmt.Sprintf("%x-%x-%x-%x-%x", b[0:4], b[4:6], b[6:8], b[8:10], b[10:16])
	_ = os.WriteFile(path, []byte(id+"\n"), 0o600)
	return id
}

// Package version is the build's version, set by the packaging scripts:
//
//	-ldflags "-X github.com/ProAnima/nearspan/core/version.Version=0.1.2"
//
// "dev" (a local build) never updates itself and sends no statistics.
package version

// Version is the release this binary belongs to, e.g. "0.1.2".
var Version = "dev"

// Released reports whether this is a packaged release, not a dev build.
func Released() bool { return Version != "" && Version != "dev" }

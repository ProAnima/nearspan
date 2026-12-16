//go:build !windows && (!linux || android)

package update

import (
	"errors"
	"time"
)

var errNoInstaller = errors.New("update: the app installs updates on this platform")

// SessionOf has no meaning outside Windows.
func SessionOf(int) uint32 { return 0 }

// WaitExit is a no-op outside Windows.
func WaitExit(int, time.Duration) {}

// StartInstaller: on Android the app hands the APK to the system installer.
func StartInstaller(string) error { return errNoInstaller }

// LaunchInSession is Windows only.
func LaunchInSession(uint32, bool) error { return errNoInstaller }

//go:build !darwin

package service

import "time"

// bootTime: wantedBefore asks it on macOS only. A variable so tests can set it.
var bootTime = func() (time.Time, bool) { return time.Time{}, false }

//go:build !darwin

package service

import "time"

// bootTime: wantedBefore asks it on macOS only. A variable so tests can set it.
var bootTime = func() (time.Time, bool) { return time.Time{}, false }

// bootID: as bootTime.
var bootID = func() (string, bool) { return "", false }

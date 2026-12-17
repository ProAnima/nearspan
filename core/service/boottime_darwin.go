//go:build darwin

package service

import (
	"strings"
	"time"

	"golang.org/x/sys/unix"
)

// bootTime is when the system started (kern.boottime), for wantedBefore.
// A variable so tests can set it.
var bootTime = func() (time.Time, bool) {
	tv, err := unix.SysctlTimeval("kern.boottime")
	if err != nil || tv == nil {
		return time.Time{}, false
	}
	return time.Unix(tv.Unix()), true
}

// bootID names this run of the system (kern.bootsessionuuid): unlike
// kern.boottime it does not move when the clock is set. A variable so
// tests can set it.
var bootID = func() (string, bool) {
	id, err := unix.Sysctl("kern.bootsessionuuid")
	id = strings.TrimSpace(id)
	if err != nil || id == "" {
		return "", false
	}
	return id, true
}

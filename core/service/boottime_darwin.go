//go:build darwin

package service

import (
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

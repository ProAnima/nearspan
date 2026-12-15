//go:build windows

package main

import (
	"testing"

	"github.com/ProAnima/nearspan/core/access"
	"golang.org/x/sys/windows"
)

// Which session changes bring the users' access files in line, and how.
func TestSessionEvent(t *testing.T) {
	for kind, want := range map[uint32]access.SessionEvent{
		windows.WTS_SESSION_LOGON:     access.SessionStarted,
		windows.WTS_SESSION_UNLOCK:    access.SessionStarted,
		windows.WTS_CONSOLE_CONNECT:   access.SessionStarted,
		windows.WTS_REMOTE_CONNECT:    access.SessionStarted,
		windows.WTS_SESSION_CREATE:    access.SessionStarted,
		windows.WTS_SESSION_LOGOFF:    access.SessionEnded,
		windows.WTS_SESSION_TERMINATE: access.SessionEnded,
	} {
		if got, ok := sessionEvent(kind); !ok || got != want {
			t.Errorf("event %d: %v %v", kind, got, ok)
		}
	}
	for _, kind := range []uint32{windows.WTS_SESSION_LOCK, windows.WTS_CONSOLE_DISCONNECT, windows.WTS_REMOTE_DISCONNECT} {
		if _, ok := sessionEvent(kind); ok {
			t.Errorf("event %d brings a check", kind)
		}
	}
}

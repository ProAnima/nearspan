//go:build windows

package main

import (
	"errors"
	"fmt"
	"os"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/access"
	"golang.org/x/sys/windows"
	"golang.org/x/sys/windows/registry"
	"golang.org/x/sys/windows/svc"
)

// attended runs attend the way the service manager sees it.
type attended struct {
	requests chan svc.ChangeRequest
	status   chan svc.Status
	core     chan error
	stopped  chan bool // stop was called; for a shutdown
	ended    chan uint32
}

func startAttend(limit time.Duration) *attended {
	a := &attended{make(chan svc.ChangeRequest), make(chan svc.Status, 8), make(chan error, 1), make(chan bool, 8), make(chan uint32, 1)}
	go func() {
		_, code := attend(a.requests, a.status, a.core, make(chan access.SessionEvent, 1), limit, func(shutdown bool) { a.stopped <- shutdown })
		a.ended <- code
	}()
	return a
}

func (a *attended) end(t *testing.T) uint32 {
	t.Helper()
	select {
	case code := <-a.ended:
		return code
	case <-time.After(10 * time.Second):
		t.Fatal("the service did not end")
		return 0
	}
}

// A core that does not stop does not keep the service from stopping, and the
// service manager gets its answers meanwhile.
func TestServiceStopsWithoutTheCore(t *testing.T) {
	a := startAttend(500 * time.Millisecond)
	a.requests <- svc.ChangeRequest{Cmd: svc.Stop}
	if st := <-a.status; st.State != svc.StopPending || st.WaitHint != 500 {
		t.Fatalf("status: %+v", st)
	}
	if <-a.stopped {
		t.Fatal("a stop is not the computer's shutdown")
	}
	a.requests <- svc.ChangeRequest{Cmd: svc.Interrogate, CurrentStatus: svc.Status{State: svc.StopPending}}
	if st := <-a.status; st.State != svc.StopPending {
		t.Fatalf("status: %+v", st)
	}
	a.requests <- svc.ChangeRequest{Cmd: svc.Stop} // once is enough
	if code := a.end(t); code != 0 || len(a.stopped) != 0 {
		t.Fatalf("code %d, stopped again: %v", code, len(a.stopped) != 0)
	}
}

// The mark that a restart is needed must not outlive the restart. (Under the
// user's own registry, with a name of this process.)
func TestRestartMarkIsVolatile(t *testing.T) {
	path := fmt.Sprintf(`Software\NearspanTest%d`, os.Getpid())
	t.Cleanup(func() { _ = registry.DeleteKey(registry.CURRENT_USER, path) })
	for range 2 { // again: the mark may be there already
		if err := createVolatileKey(registry.CURRENT_USER, path); err != nil {
			t.Fatal(err)
		}
	}
	k, err := registry.OpenKey(registry.CURRENT_USER, path, registry.READ|registry.CREATE_SUB_KEY)
	if err != nil {
		t.Fatal(err)
	}
	defer k.Close()
	// Windows refuses a lasting key under a volatile one.
	if sub, _, err := registry.CreateKey(k, "lasting", registry.READ); !errors.Is(err, windows.ERROR_CHILD_MUST_BE_VOLATILE) {
		if err == nil {
			sub.Close()
			_ = registry.DeleteKey(k, "lasting")
		}
		t.Fatalf("the key is not volatile: %v", err)
	}
}

// Only an end nobody asked for makes the recovery actions start the service
// again.
func TestServiceExitCode(t *testing.T) {
	a := startAttend(time.Minute)
	a.core <- errors.New("the core restarts")
	if code := a.end(t); code == 0 {
		t.Error("an error of the core must start it again")
	}
	a = startAttend(time.Minute)
	a.requests <- svc.ChangeRequest{Cmd: svc.Shutdown}
	if !<-a.stopped {
		t.Error("the computer shuts down")
	}
	a.core <- errors.New("the engines did not stop in time")
	if code := a.end(t); code != 0 {
		t.Error("a stop that was asked for must stay one")
	}
}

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

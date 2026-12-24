//go:build windows

package main

import (
	"errors"
	"fmt"
	"log"
	"unsafe"

	"github.com/ProAnima/nearspan/core/update"
	"golang.org/x/sys/windows"
	"golang.org/x/sys/windows/registry"
)

// An update whose old process Windows cannot end (it is stuck in a driver)
// only works after a restart of the computer: the old process keeps its
// adapters. The installer then runs "service install --after-restart": the
// service is registered for the next start of Windows, and the app, which
// finds no core, says what to do.

// restartNeededKey tells the app so. It is a key without values under the
// service's own, which every user may read and which goes with the service.
// It is volatile: Windows drops it when it restarts, and keeps it over a
// "shut down" with fast startup, which does not end a stuck driver either.
const restartNeededKey = `SYSTEM\CurrentControlSet\Services\` + serviceName + `\RestartNeeded`

var procRegCreateKeyEx = windows.NewLazySystemDLL("advapi32.dll").NewProc("RegCreateKeyExW")

// createVolatileKey creates path under root, gone at the next restart of
// Windows. (The registry package only makes lasting keys.)
func createVolatileKey(root registry.Key, path string) error {
	name, err := windows.UTF16PtrFromString(path)
	if err != nil {
		return err
	}
	const optionVolatile = 1
	var key windows.Handle
	r, _, _ := procRegCreateKeyEx.Call(uintptr(root), uintptr(unsafe.Pointer(name)), 0, 0, optionVolatile,
		uintptr(windows.KEY_READ), 0, uintptr(unsafe.Pointer(&key)), 0)
	if r != 0 {
		return windows.Errno(r)
	}
	return windows.RegCloseKey(key)
}

// noteRestartNeeded leaves the mark, and opens the app when this is an update
// it asked for: it closed itself, and nobody else would say that the computer
// must be restarted. What the next core does after an update stays noted,
// but for the window: its session is over by then.
func noteRestartNeeded(state string) error {
	if err := createVolatileKey(registry.LOCAL_MACHINE, restartNeededKey); err != nil {
		return fmt.Errorf("mark that a restart is needed: %w", err)
	}
	r, ok := update.TakeRelaunch(state)
	if !ok {
		return nil
	}
	session := r.Session
	r.Session = 0
	err := update.SaveRelaunch(state, r)
	if session != 0 {
		err = errors.Join(err, update.LaunchInSession(session, true))
	}
	return err
}

// clearRestartNeeded removes the mark: a core that runs needs no restart.
func clearRestartNeeded() {
	if err := registry.DeleteKey(registry.LOCAL_MACHINE, restartNeededKey); err != nil && !errors.Is(err, registry.ErrNotExist) {
		log.Printf("the mark that a restart is needed stays: %v", err)
	}
}

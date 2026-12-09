package update

import (
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"syscall"
	"time"
	"unsafe"

	"golang.org/x/sys/windows"
)

// SessionOf is the Windows session a process runs in (the window that
// asked for the update).
func SessionOf(pid int) uint32 {
	var session uint32
	if pid <= 0 || windows.ProcessIdToSessionId(uint32(pid), &session) != nil {
		return 0
	}
	return session
}

// WaitExit waits up to timeout for a process to end (the window closing
// before the installer replaces its files).
func WaitExit(pid int, timeout time.Duration) {
	if pid <= 0 {
		return
	}
	h, err := windows.OpenProcess(windows.SYNCHRONIZE, false, uint32(pid))
	if err != nil {
		return // already gone
	}
	defer windows.CloseHandle(h)
	_, _ = windows.WaitForSingleObject(h, uint32(timeout/time.Millisecond))
}

// StartInstaller runs the verified installer silently, detached from the
// service: the installer stops this service, replaces the files and starts
// the new one, which reads the Relaunch note.
func StartInstaller(file string) error {
	const (
		detachedProcess        = 0x00000008
		createNewProcessGroup  = 0x00000200
		createBreakawayFromJob = 0x01000000
	)
	run := func(flags uint32) error {
		cmd := exec.Command(file, "/S")
		cmd.Dir = filepath.Dir(file)
		cmd.SysProcAttr = &syscall.SysProcAttr{CreationFlags: flags, HideWindow: true}
		if err := cmd.Start(); err != nil {
			return err
		}
		return cmd.Process.Release()
	}
	err := run(detachedProcess | createNewProcessGroup | createBreakawayFromJob)
	if err != nil {
		// Not allowed to leave the job: still detached from the service.
		err = run(detachedProcess | createNewProcessGroup)
	}
	if err != nil {
		return fmt.Errorf("update: start the installer: %w", err)
	}
	return nil
}

// LaunchInSession starts the app (next to this core) in the user's session
// as that user: the service runs as SYSTEM in session 0, where a window
// would be invisible.
func LaunchInSession(session uint32, show bool) error {
	if session == 0 {
		session = windows.WTSGetActiveConsoleSessionId()
	}
	if session == 0 || session == 0xFFFFFFFF {
		return errors.New("update: no user session")
	}
	core, err := os.Executable()
	if err != nil {
		return err
	}
	app := filepath.Join(filepath.Dir(core), "nearspan.exe")
	if _, err := os.Stat(app); err != nil {
		return err
	}
	var token windows.Token
	if err := windows.WTSQueryUserToken(session, &token); err != nil {
		return fmt.Errorf("update: user token: %w", err)
	}
	defer token.Close()
	var env *uint16
	if err := windows.CreateEnvironmentBlock(&env, token, false); err != nil {
		return fmt.Errorf("update: environment: %w", err)
	}
	defer windows.DestroyEnvironmentBlock(env)

	line := `"` + app + `"`
	if !show {
		line += " --tray"
	}
	cmdLine, err := windows.UTF16PtrFromString(line)
	if err != nil {
		return err
	}
	dir, err := windows.UTF16PtrFromString(filepath.Dir(app))
	if err != nil {
		return err
	}
	desktop, _ := windows.UTF16PtrFromString(`winsta0\default`)
	si := windows.StartupInfo{Desktop: desktop}
	si.Cb = uint32(unsafe.Sizeof(si))
	var pi windows.ProcessInformation
	const createUnicodeEnvironment = 0x00000400
	if err := windows.CreateProcessAsUser(token, nil, cmdLine, nil, nil, false,
		createUnicodeEnvironment, env, dir, &si, &pi); err != nil {
		return fmt.Errorf("update: start the app: %w", err)
	}
	windows.CloseHandle(pi.Thread)
	windows.CloseHandle(pi.Process)
	return nil
}

//go:build linux || darwin

package daemon

import (
	"os"
	"syscall"
)

// lockState holds lockFile in the state folder for as long as the core
// runs: a second core on the same state finds it taken and gives up. The
// lock goes with the process, also after a crash.
func lockState(path string) (release func(), err error) {
	f, err := os.OpenFile(path, os.O_CREATE|os.O_RDWR, 0o600)
	if err != nil {
		return nil, err
	}
	if err := syscall.Flock(int(f.Fd()), syscall.LOCK_EX|syscall.LOCK_NB); err != nil {
		f.Close()
		return nil, errStateBusy
	}
	return func() {
		_ = syscall.Flock(int(f.Fd()), syscall.LOCK_UN)
		f.Close()
	}, nil
}

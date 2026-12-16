package main

import "os"

// readyFile in the service's state says that its API is up (the port).
const readyFile = "api.ready"

// openLog appends to the core log, starting over above 5 MB.
func openLog(path string) (*os.File, error) {
	if info, err := os.Stat(path); err == nil && info.Size() > 5<<20 {
		_ = os.Rename(path, path+".1")
	}
	return os.OpenFile(path, os.O_CREATE|os.O_APPEND|os.O_WRONLY, 0o600)
}

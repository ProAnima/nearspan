//go:build !windows && !linux && !darwin

package daemon

// lockState: no lock on other systems (the core ships for Windows,
// Android and Apple).
func lockState(string) (func(), error) {
	return func() {}, nil
}

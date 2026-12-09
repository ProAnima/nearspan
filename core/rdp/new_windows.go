//go:build windows

package rdp

// New returns the platform manager.
func New(stateDir string) Manager { return NewWindows(stateDir) }

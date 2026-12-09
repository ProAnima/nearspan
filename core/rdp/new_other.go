//go:build !windows

package rdp

// New returns the platform manager.
func New(string) Manager { return Unsupported{} }

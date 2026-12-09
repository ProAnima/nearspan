//go:build !android

package mobile

// Only Android hands the core a TUN file descriptor; elsewhere the package
// compiles for tests and vet.

func tunnelName(int32) (string, error) { return "", errUnsupported }

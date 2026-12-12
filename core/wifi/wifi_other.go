//go:build !windows

package wifi

func current() (string, error) { return "", nil }

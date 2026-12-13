//go:build !windows

package wifi

func current() (Network, error) { return Network{}, nil }

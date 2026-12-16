//go:build !windows && (!linux || android)

package wifi

func current() (Network, error) { return Network{}, nil }

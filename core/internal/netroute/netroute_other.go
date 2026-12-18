//go:build !windows

package netroute

func systemOwner() Owner { return nil }

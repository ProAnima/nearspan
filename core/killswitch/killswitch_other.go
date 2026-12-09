//go:build !windows

package killswitch

func platformFunc() Func { return nil }

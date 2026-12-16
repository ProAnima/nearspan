//go:build !windows && (!linux || android)

package killswitch

func platformFunc() Func { return nil }

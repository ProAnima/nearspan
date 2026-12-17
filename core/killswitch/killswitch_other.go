//go:build !windows && (!linux || android)

package killswitch

func platformFunc() Func { return nil }

func platformHeld() func() bool { return nil }

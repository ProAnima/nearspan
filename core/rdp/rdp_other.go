//go:build !windows

package rdp

import "context"

// Unsupported is the Manager on platforms that cannot host RDP (Android).
type Unsupported struct{}

func (Unsupported) Status(context.Context, string) (Status, error) { return Status{}, nil }
func (Unsupported) Allow(context.Context, string) error            { return ErrUnsupported }
func (Unsupported) Disallow(context.Context) error                 { return nil }
func (Unsupported) CloseBuiltin(context.Context) error             { return ErrUnsupported }

// EnsurePeerRule is a Windows firewall matter.
func EnsurePeerRule(context.Context, int) error { return nil }

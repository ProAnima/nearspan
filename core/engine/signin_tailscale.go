//go:build with_tailscale

package engine

import (
	"github.com/sagernet/sing-box/adapter"
	"github.com/sagernet/tailscale/health"
	"github.com/sagernet/tailscale/tsnet"
)

// MeshSignIn asks the private network's engine how its last sign-in went.
// Its status says only that a login is needed, the same for a key the
// server refused and for a server that was never reached.
func MeshSignIn(mesh adapter.TailscaleEndpoint) SignIn {
	ep, ok := mesh.(interface{ Server() *tsnet.Server })
	if !ok {
		return SignIn{}
	}
	backend := ep.Server().ExportLocalBackend()
	if backend == nil {
		return SignIn{}
	}
	state := backend.HealthTracker().CurrentState()
	if state == nil {
		return SignIn{}
	}
	return signIn(state.Warnings[health.LoginStateWarnable.Code].Args[health.ArgError])
}

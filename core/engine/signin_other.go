//go:build !with_tailscale

package engine

import "github.com/sagernet/sing-box/adapter"

// MeshSignIn: there is no private network in this build.
func MeshSignIn(adapter.TailscaleEndpoint) SignIn { return SignIn{} }

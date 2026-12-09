// Package rdp implements "Allow connections to this PC" (requirement T1):
// enable Remote Desktop with NLA and open TCP/UDP 3389 to mesh addresses only.
// It never widens access: the built-in Windows rules, which accept any
// address, are reported and closed only on an explicit user action.
package rdp

import (
	"context"
	"errors"
)

// RuleName is our firewall rule; it only admits mesh addresses.
const RuleName = "Nearspan: RDP from mesh only"

// PeerRuleName lets mesh devices ask this PC how to sign in to it (the
// core's peer info, service.PeerPort).
const PeerRuleName = "Nearspan: device info from mesh"

// PingRuleName lets mesh devices ping this PC (the "Check connection" button).
const PingRuleName = "Nearspan: ping from mesh"

// MeshRemote is the remote-address list for RuleName.
const MeshRemote = "100.64.0.0/10,fd7a:115c:a1e0::/48"

// BuiltinGroup is the locale-independent id of Windows' "Remote Desktop"
// firewall rule group.
const BuiltinGroup = "@FirewallAPI.dll,-28752"

// ErrUnsupported is returned where RDP hosting is impossible (Windows Home,
// non-Windows platforms).
var ErrUnsupported = errors.New("rdp: this system cannot accept Remote Desktop connections")

// ErrNeedsAdmin is returned when the core lacks the rights to change the
// system: it must run as the Nearspan service or as administrator.
var ErrNeedsAdmin = errors.New("rdp: administrator rights are required")

// Status is what the Devices screen shows for this PC.
type Status struct {
	// Supported is false on Windows Home and on non-Windows platforms.
	Supported bool   `json:"supported"`
	Edition   string `json:"edition"`
	// Allowed means RDP is enabled, the service runs and our mesh-only rule exists.
	Allowed        bool `json:"allowed"`
	RDPEnabled     bool `json:"rdp_enabled"`
	ServiceRunning bool `json:"service_running"`
	NLA            bool `json:"nla"`
	MeshRule       bool `json:"mesh_rule"`
	// BuiltinOpen means Windows' own rules accept RDP from any address.
	BuiltinOpen bool `json:"builtin_open"`
	// PingRule: mesh devices may ping this PC.
	PingRule bool `json:"ping_rule"`
	// UserAllowed: the given account is an administrator or a member of
	// Remote Desktop Users (only reported when a user was named).
	UserAllowed bool   `json:"user_allowed"`
	User        string `json:"user,omitempty"`
	// UserNoPassword: that account has no password; Windows refuses remote
	// sign-in without one (only reported when a user was named).
	UserNoPassword bool `json:"user_no_password,omitempty"`
	// Listening: something accepts TCP on 3389 right now.
	Listening bool `json:"listening"`
}

// Manager changes and reports RDP state.
type Manager interface {
	// Status reports the state; user ("PC\\name" or "name") may be empty.
	Status(ctx context.Context, user string) (Status, error)
	// Allow sets up everything for incoming RDP over the mesh, including
	// letting user sign in remotely.
	Allow(ctx context.Context, user string) error
	Disallow(ctx context.Context) error
	CloseBuiltin(ctx context.Context) error
}

// ValidUser accepts local and Microsoft account names and rejects anything
// that could smuggle commands.
func ValidUser(user string) bool {
	if user == "" || len(user) > 104 {
		return false
	}
	for _, r := range user {
		ok := r == '\\' || r == '.' || r == '-' || r == '_' || r == '@' || r == ' ' ||
			(r >= '0' && r <= '9') || (r >= 'a' && r <= 'z') || (r >= 'A' && r <= 'Z') || r > 127
		if !ok {
			return false
		}
	}
	return true
}

// homeEditions cannot host RDP sessions.
var homeEditions = map[string]bool{
	"Core": true, "CoreN": true, "CoreSingleLanguage": true, "CoreCountrySpecific": true,
}

// SupportsHosting reports whether a Windows EditionID can accept RDP.
func SupportsHosting(edition string) bool {
	return edition != "" && !homeEditions[edition]
}

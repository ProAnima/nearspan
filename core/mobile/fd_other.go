//go:build !android && !darwin

package mobile

import "github.com/ProAnima/nearspan/core/configgen"

// Only Android and Apple hand the core a tunnel file descriptor; elsewhere
// the package compiles for tests and vet, as the Android build.

const platformKind = configgen.Android

const (
	platformInterfaces = true
	platformOwners     = true
)

func tunnelName(int32) (string, error) { return "", errUnsupported }

func ownTunnel(int32) (int, error) { return -1, errUnsupported }

//go:build darwin && macos

package mobile

import "github.com/ProAnima/nearspan/core/configgen"

// The macOS library: gomobile builds it for GOOS ios with the tag macos.
const platformKind = configgen.MacOS

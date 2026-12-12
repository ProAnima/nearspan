//go:build darwin && !macos

package mobile

import "github.com/ProAnima/nearspan/core/configgen"

// The iPhone and iPad library (gomobile -target ios,iossimulator).
const platformKind = configgen.IOS

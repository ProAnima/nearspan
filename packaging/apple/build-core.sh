#!/usr/bin/env bash
# Builds nearspan-core for iOS and macOS with gomobile into
# app/apple/Frameworks/NearspanCore.xcframework, which the Xcode projects of
# app/ios and app/macos link (the app and its packet tunnel). The Apple
# counterpart of the AAR step in packaging/android/build.ps1; see
# docs/apple.md.
#
# Needs macOS with Xcode, and Go (the version of core/go.mod). gomobile and
# gobind are installed at the version core/go.mod pins.
#
#   packaging/apple/build-core.sh            # iOS device, iOS simulator, macOS
#   TARGETS=iossimulator,macos packaging/apple/build-core.sh
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
targets="${TARGETS:-ios,iossimulator,macos}"
out="$root/app/apple/Frameworks/NearspanCore.xcframework"
export GOTOOLCHAIN=local

version="$(sed -n 's/^version:[[:space:]]*\([0-9][0-9.]*\).*/\1/p' "$root/app/pubspec.yaml")"
[ -n "$version" ] || { echo "no version in app/pubspec.yaml" >&2; exit 1; }

cd "$root/core"
mobile="$(go list -m -f '{{.Version}}' golang.org/x/mobile)"
gobin="$(go env GOPATH)/bin"
if [ ! -x "$gobin/gomobile" ] || [ ! -x "$gobin/gobind" ]; then
  go install "golang.org/x/mobile/cmd/gomobile@$mobile" "golang.org/x/mobile/cmd/gobind@$mobile"
fi
export PATH="$gobin:$PATH"

echo "Building NearspanCore.xcframework ($targets), version $version..."
rm -rf "$out"
mkdir -p "$(dirname "$out")"
# The same engine parts as the Windows and Android builds.
gomobile bind -target="$targets" -iosversion 15.0 \
  -tags with_tailscale,with_utls,with_quic,with_gvisor \
  -ldflags "-s -w -X github.com/ProAnima/nearspan/core/version.Version=$version" -trimpath \
  -o "$out" ./mobile
echo "Core: $out"

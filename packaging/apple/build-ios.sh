#!/usr/bin/env bash
# Builds the iOS app with its packet tunnel for a device, without an Apple
# account, and checks what came out:
#
#   app/build/ios/archive/Runner.xcarchive      what the TestFlight workflow
#                                               signs for the store
#   build/ios/Nearspan-<version>-ios-unsigned.ipa
#
# Both carry an ad hoc signature: it names no developer, but it keeps the
# entitlements (the packet tunnel, the App Group), which Xcode takes from it
# when the archive is signed later. An iPhone does not install such a file:
# it has to be signed with a team of the paid Apple Developer Program first
# (docs/apple.md).
#
# Needs packaging/apple/build-core.sh and "flutter pub get" first.
#
#   packaging/apple/build-ios.sh
#   BUILD_NUMBER=28.3 packaging/apple/build-ios.sh   # instead of pubspec's
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
version="$(sed -n 's/^version:[[:space:]]*\([0-9.]*\)+.*/\1/p' "$root/app/pubspec.yaml")"
number="${BUILD_NUMBER:-$(sed -n 's/^version:[[:space:]]*[0-9.]*+\([0-9]*\).*/\1/p' "$root/app/pubspec.yaml")}"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && "$number" =~ ^[0-9]+(\.[0-9]+){0,2}$ ]] \
  || { echo "version \"$version\", build \"$number\": not what the App Store takes" >&2; exit 1; }

cd "$root/app"
flutter build ipa --release --no-codesign --build-number "$number"
app="$root/app/build/ios/archive/Runner.xcarchive/Products/Applications/Runner.app"
tunnel="$app/PlugIns/NearspanTunnel.appex"

fail() { echo "build-ios: $*" >&2; exit 1; }
[ -d "$tunnel" ] || fail "no packet tunnel in the app"

# --- What App Store Connect would refuse, found here ------------------------

plist() { /usr/libexec/PlistBuddy -c "Print :$2" "$1/Info.plist"; }
[ "$(plist "$app" CFBundleIdentifier)" = net.proanima.nearspan ] || fail "the app's id"
[ "$(plist "$tunnel" CFBundleIdentifier)" = net.proanima.nearspan.tunnel ] || fail "the tunnel's id"

# <category> <the calls of it>: Apple's list of calls that need a reason
# (App privacy configuration, NSPrivacyAccessedAPIType).
reasons="FileTimestamp stat|fstat|fstatat|lstat|getattrlist|getattrlistbulk|fgetattrlist|getattrlistat
SystemBootTime mach_absolute_time
DiskSpace statfs|fstatfs|statvfs|fstatvfs"

for bundle in "$app" "$tunnel"; do
  name="$(basename "$bundle")"
  binary="$bundle/$(plist "$bundle" CFBundleExecutable)"
  [ "$(plist "$bundle" CFBundleShortVersionString)" = "$version" ] || fail "$name: version $(plist "$bundle" CFBundleShortVersionString)"
  [ "$(plist "$bundle" CFBundleVersion)" = "$number" ] || fail "$name: build $(plist "$bundle" CFBundleVersion)"
  [ "$(lipo -archs "$binary")" = arm64 ] || fail "$name: $(lipo -archs "$binary"), not arm64"
  xcrun vtool -show-build "$binary" | grep -q 'platform IOS$' || fail "$name is not built for a device"
  [ -f "$bundle/PrivacyInfo.xcprivacy" ] || fail "$name has no privacy manifest"
  plutil -lint -s "$bundle/PrivacyInfo.xcprivacy"
  symbols="$(nm -u "$binary")"
  while read -r category calls; do
    used="$(printf '%s\n' "$symbols" | grep -xE "_($calls)" | sed 's/^_//' | tr '\n' ' ' || true)"
    [ -n "$used" ] || continue
    echo "$name: $category: $used"
    grep -q "NSPrivacyAccessedAPICategory$category<" "$bundle/PrivacyInfo.xcprivacy" \
      || fail "$name uses $used without a reason in app/apple/PrivacyInfo.xcprivacy"
  done <<< "$reasons"
done

# --- The entitlements, in an ad hoc signature: from the inside out ----------

for framework in "$app"/Frameworks/*.framework; do
  codesign --force --sign - "$framework"
done
codesign --force --sign - --entitlements "$root/app/apple/Tunnel/iOS/Tunnel.entitlements" "$tunnel"
codesign --force --sign - --entitlements "$root/app/ios/Runner/Runner.entitlements" "$app"
codesign --verify --deep --strict "$app"
for bundle in "$app" "$tunnel"; do
  codesign -d --entitlements - --xml "$bundle" 2>/dev/null | grep -q packet-tunnel-provider \
    || fail "$(basename "$bundle") lost its entitlements"
done

# --- The file ---------------------------------------------------------------

out="$root/build/ios"
ipa="$out/Nearspan-$version-ios-unsigned.ipa"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir -p "$out" "$stage/Payload"
rm -f "$ipa"
ditto "$app" "$stage/Payload/Runner.app"
(cd "$stage" && zip -qry "$ipa" Payload)
echo "Nearspan $version ($number)"
du -sh "$app" "$tunnel" "$ipa"
shasum -a 256 "$ipa"

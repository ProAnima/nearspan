#!/usr/bin/env bash
# Checks what the iOS app makes of a copy that somebody signed with an Apple
# account of their own (docs/apple.md, "The unsigned .ipa"): the tunnel is
# found under its new id, the App Group under its new name, and a signature
# without the right to a VPN is told apart. It runs the app's own code
# (app/apple/Shared/NearspanShared.swift) on this Mac, on a copy of the built
# app with made-up profiles; whether an iPhone then starts the tunnel is not
# checked here.
#
# Needs packaging/apple/build-ios.sh first.
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
app="$root/app/build/ios/archive/Runner.xcarchive/Products/Applications/Runner.app"
[ -d "$app" ] || { echo "no app at $app: run packaging/apple/build-ios.sh" >&2; exit 1; }
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
ditto "$app" "$work/Runner.app"

cat > "$work/main.swift" <<'SWIFT'
import Foundation

func check(_ ok: Bool, _ what: String) {
  if !ok {
    FileHandle.standardError.write(Data("check-resigned: not so: \(what)\n".utf8))
    exit(1)
  }
  print("ok: \(what)")
}

let app = URL(fileURLWithPath: CommandLine.arguments[1])
let plugIns = app.appendingPathComponent("PlugIns")
let tunnel = plugIns.appendingPathComponent("NearspanTunnel.appex")

/// A profile as Apple writes it: the list between the bytes of its envelope.
func sign(_ bundle: URL, groups: [String], vpn: Bool) throws {
  var rights: [String: Any] = ["com.apple.security.application-groups": groups]
  if vpn { rights["com.apple.developer.networking.networkextension"] = ["packet-tunnel-provider"] }
  let list = try PropertyListSerialization.data(
    fromPropertyList: ["Entitlements": rights, "Name": "check"], format: .xml, options: 0)
  let profile = Data([0x30, 0x82, 0xff, 0x00]) + list + Data([0xa0, 0x82, 0x00, 0xff])
  try profile.write(to: bundle.appendingPathComponent("embedded.mobileprovision"))
}
func allowed() -> Bool { NearspanShared.tunnelAllowed(app: app, plugIns: plugIns) }

check(NearspanShared.packetTunnel(in: plugIns)?.id == "net.proanima.nearspan.tunnel", "the tunnel is found under its own id")
check(allowed(), "without a profile (the App Store) the tunnel may start")

let file = tunnel.appendingPathComponent("Info.plist")
var info = try PropertyListSerialization.propertyList(from: Data(contentsOf: file), format: nil) as! [String: Any]
info["CFBundleIdentifier"] = "org.example.copy.tunnel"
try PropertyListSerialization.data(fromPropertyList: info, format: .binary, options: 0).write(to: file)
check(NearspanShared.packetTunnel(in: plugIns)?.id == "org.example.copy.tunnel", "the tunnel is found under the id a signing tool gave it")

let group = "group.net.proanima.nearspan.TEAM123456"
try sign(app, groups: [group], vpn: false)
try sign(tunnel, groups: [group], vpn: false)
check(!allowed(), "a free Apple ID: no right to a VPN")
try sign(app, groups: ["group.org.example.other", group], vpn: true)
check(!allowed(), "the right only in the app's profile is not enough")
try sign(tunnel, groups: ["group.org.example.other", group], vpn: true)
check(allowed(), "a paid account: the tunnel may start")
check(SigningProfile(of: app)?.ownGroups == [group], "the App Group is Nearspan's own, not another one of the account")

try Data("not a profile".utf8).write(to: app.appendingPathComponent("embedded.mobileprovision"))
check(SigningProfile(of: app) == nil, "a file that is no profile is no profile")
try FileManager.default.removeItem(at: tunnel)
check(!allowed(), "a tool took the tunnel out: no VPN")
SWIFT

xcrun swiftc -o "$work/check" "$root/app/apple/Shared/NearspanShared.swift" "$work/main.swift"
"$work/check" "$work/Runner.app"

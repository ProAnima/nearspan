import Foundation

#if os(iOS)
import UIKit
#endif

/// What the app and its packet tunnel share (docs/apple.md): the names of
/// the extension and of the App Group, the folder of the core's state, and
/// the name the device takes in the private network.
enum NearspanShared {
  /// The packet tunnel: an app extension on iOS, a system extension on
  /// macOS. On iOS its name is read from the extension itself: a copy signed
  /// with somebody else's Apple account has other ids (docs/apple.md,
  /// "The unsigned .ipa").
  static let tunnelBundle: String = {
    #if os(iOS)
    if let found = packetTunnel(in: Bundle.main.builtInPlugInsURL)?.id { return found }
    #endif
    return "net.proanima.nearspan.tunnel"
  }()

  /// The packet tunnel among an app's extensions; nil when there is none
  /// (some signing tools take the extensions out).
  static func packetTunnel(in plugIns: URL?) -> (id: String, url: URL)? {
    guard let plugIns,
      let all = try? FileManager.default.contentsOfDirectory(at: plugIns, includingPropertiesForKeys: nil)
    else { return nil }
    for url in all where url.pathExtension == "appex" {
      if let data = try? Data(contentsOf: url.appendingPathComponent("Info.plist")),
        let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
        let point = (info["NSExtension"] as? [String: Any])?["NSExtensionPointIdentifier"] as? String,
        point == "com.apple.networkextension.packet-tunnel",
        let id = info["CFBundleIdentifier"] as? String
      {
        return (id, url)
      }
    }
    return nil
  }

  /// Whether the app in this folder may start its tunnel: the tunnel is
  /// there, and the profile of the app and of the tunnel give the right to
  /// it. A free Apple ID cannot give it. Without a profile (the App Store,
  /// a simulator) nothing speaks against it.
  static func tunnelAllowed(app: URL, plugIns: URL?) -> Bool {
    guard let tunnel = packetTunnel(in: plugIns) else { return false }
    return [app, tunnel.url].allSatisfy { SigningProfile(of: $0)?.packetTunnel ?? true }
  }

  /// The port the core's local API tries first, the same as on Windows and
  /// Android, and the one to use when an access file names none. On iOS the
  /// core always takes it (it keeps the app's core and the tunnel's from
  /// running at once); on macOS the core takes a free port when another
  /// program holds this one, and says which in its access file.
  static let apiPort: UInt16 = 47321

  /// The core's access file in its state folder: {"port": N, "token": "..."}.
  static let accessFile = "api.json"

  /// The port an access file names; apiPort when there is none or it names
  /// none.
  static func port(ofAccess data: Data?) -> UInt16 {
    guard let data,
      let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let port = object["port"] as? Int, port > 0, port <= 65535
    else { return apiPort }
    return UInt16(port)
  }

  /// The App Group, from Info.plist (NearspanAppGroup): "group.net.proanima.nearspan"
  /// on iOS, "<team id>.net.proanima.nearspan" on macOS, where the team id
  /// comes in front ($(TeamIdentifierPrefix), empty in an unsigned build).
  ///
  /// iOS: a copy signed with another Apple account has a group of another
  /// name; the app and the tunnel then find it in their profiles.
  static let appGroup: String = {
    let named = (Bundle.main.object(forInfoDictionaryKey: "NearspanAppGroup") as? String) ?? "group.net.proanima.nearspan"
    #if os(iOS)
    let opens = { (group: String) in
      FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil
    }
    if !opens(named), let other = SigningProfile(of: Bundle.main.bundleURL)?.ownGroups.first(where: opens) {
      return other
    }
    #endif
    return named
  }()

  /// The app's state folder: the App Group container. On iOS the core's
  /// state (settings, keys, the API token) is there, and the app and the
  /// extension both reach it; on macOS only the app's own files (ui.json),
  /// as the core keeps its state in the system extension (coreStateDir).
  /// Outside a group (a build without one) the app's own Application
  /// Support.
  static func stateDir() -> String {
    if let group = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) {
      return group.appendingPathComponent("state", isDirectory: true).path
    }
    let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
      ?? URL(fileURLWithPath: NSTemporaryDirectory())
    return support.appendingPathComponent("Nearspan/state", isDirectory: true).path
  }

  /// Where the core keeps its state. iOS: the App Group (stateDir). macOS:
  /// the system extension's own Application Support, under root's home in
  /// its sandbox container: a fixed folder that only root reaches, never
  /// one the app names (sec-shell-rights).
  static func coreStateDir() -> String {
    #if os(macOS)
    let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
      ?? URL(fileURLWithPath: "/Library/Application Support", isDirectory: true)
    return support.appendingPathComponent("Nearspan/state", isDirectory: true).path
    #else
    return stateDir()
    #endif
  }

  /// The one message the app sends the tunnel: "the API's port and token,
  /// please" (the answer is the core's access file).
  static let tokenMessage = Data("nearspan.token".utf8)

  /// "MacBook Pro of Anna" -> "macbook-pro-of-anna": a readable name in the
  /// private network, as on Android. iOS gives apps no device name of the
  /// person's own, so an iPhone is named by its model ("iphone15-2").
  static func deviceName() -> String {
    #if os(iOS)
    var info = utsname()
    uname(&info)
    let machine = withUnsafeBytes(of: &info.machine) { raw in
      String(decoding: raw.prefix(while: { $0 != 0 }), as: UTF8.self)
    }
    let full = machine.isEmpty ? UIDevice.current.model : machine
    return slug(full, fallback: "iphone")
    #else
    return slug(Host.current().localizedName ?? "", fallback: "mac")
    #endif
  }

  static func slug(_ name: String, fallback: String) -> String {
    let lower = name.lowercased()
    var out = ""
    var dash = false
    for scalar in lower.unicodeScalars {
      let ok = (scalar >= "a" && scalar <= "z") || (scalar >= "0" && scalar <= "9")
      if ok {
        out.unicodeScalars.append(scalar)
        dash = false
      } else if !dash && !out.isEmpty {
        out.append("-")
        dash = true
      }
    }
    while out.hasSuffix("-") { out.removeLast() }
    out = String(out.prefix(40))
    while out.hasSuffix("-") { out.removeLast() }
    return out.isEmpty ? fallback : out
  }

  /// Whether something answers on the API's port (the core in the app or
  /// in the extension).
  static func apiAnswers(port: UInt16 = apiPort) -> Bool {
    let fd = socket(AF_INET, SOCK_STREAM, 0)
    if fd < 0 { return false }
    defer { close(fd) }
    var addr = sockaddr_in()
    addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
    addr.sin_family = sa_family_t(AF_INET)
    addr.sin_port = port.bigEndian
    addr.sin_addr.s_addr = inet_addr("127.0.0.1")
    let result = withUnsafePointer(to: &addr) { pointer in
      pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
        connect(fd, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
      }
    }
    return result == 0
  }
}

/// What the Apple account that signed an app or an extension lets it do: its
/// embedded.mobileprovision, a property list inside a signed envelope. The
/// system has checked the signature before it started the app; here the list
/// is only read, and what it says grants nothing.
struct SigningProfile {
  let appGroups: [String]
  let packetTunnel: Bool

  /// nil when the bundle has no profile (the App Store takes it out).
  init?(of bundle: URL) {
    guard let data = try? Data(contentsOf: bundle.appendingPathComponent("embedded.mobileprovision")) else { return nil }
    self.init(data)
  }

  init?(_ data: Data) {
    guard let start = data.range(of: Data("<?xml".utf8)),
      let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
      let list = try? PropertyListSerialization.propertyList(
        from: data.subdata(in: start.lowerBound..<end.upperBound), format: nil) as? [String: Any],
      let rights = list["Entitlements"] as? [String: Any]
    else { return nil }
    appGroups = rights["com.apple.security.application-groups"] as? [String] ?? []
    packetTunnel = (rights["com.apple.developer.networking.networkextension"] as? [String] ?? [])
      .contains("packet-tunnel-provider")
  }

  /// The groups that are Nearspan's by their name, in one order for the app
  /// and the tunnel. Another group of the same account is never taken: the
  /// other apps in it could read the device's keys (sec-shell-files).
  var ownGroups: [String] {
    appGroups.filter { $0.lowercased().contains("nearspan") }.sorted()
  }
}

/// A value a callback fills in or changes (a callback may not change a
/// captured variable).
final class Box<Value> {
  var value: Value
  init(_ value: Value) { self.value = value }
}

/// An error with a message the app shows or logs.
struct NearspanError: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}

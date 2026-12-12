import Foundation
import NearspanCore
import NetworkExtension

#if os(iOS)
import Flutter
import UIKit
#else
import FlutterMacOS
import AppKit
import SystemExtensions
#endif

/// The app's side of nearspan-core on iOS and macOS, behind the same
/// channels as Android's MainActivity.kt: "nearspan/core" (the Dart side is
/// lib/core/android_bridge.dart) and "nearspan/links".
///
/// The core has one home at a time (docs/apple.md): while the tunnel is off
/// it runs here, in the app, so the UI can read and change everything; for
/// the tunnel it runs in the packet tunnel extension. "prepareVpn", which
/// the app calls before every connect, hands it over: the core here stops,
/// the tunnel starts, the extension starts the core on the same state, and
/// the UI's next call reaches it on the same port. When the tunnel ends,
/// the core comes back here.
final class CoreHost: NSObject {
  static let shared = CoreHost()

  private let work = DispatchQueue(label: "net.proanima.nearspan.core")
  private var coreChannel: FlutterMethodChannel?
  private var linksChannel: FlutterMethodChannel?
  private var pendingLink: String?
  private var linksReady = false
  private var platform: AppCorePlatform?
  private var observing = false
  /// While true the app keeps its own core down (the app is in the
  /// background on iOS, or hands over to the tunnel).
  private var paused = false

  static let maxLinkLength = 8192

  // MARK: - Channels

  func attach(_ messenger: FlutterBinaryMessenger) {
    let links = FlutterMethodChannel(name: "nearspan/links", binaryMessenger: messenger)
    links.setMethodCallHandler { [weak self] call, result in
      guard let self else { return }
      if call.method == "take" {
        self.linksReady = true
        result(self.pendingLink)
        self.pendingLink = nil
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    linksChannel = links

    let core = FlutterMethodChannel(name: "nearspan/core", binaryMessenger: messenger)
    core.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result)
    }
    coreChannel = core
    observeTunnel()
  }

  /// A nearspan: link the system opened the app with; the app reads it
  /// again as untrusted (EnrollLinks).
  func open(_ url: URL) {
    let link = url.absoluteString
    guard url.scheme?.lowercased() == "nearspan", link.count <= Self.maxLinkLength else { return }
    if linksReady, let channel = linksChannel {
      channel.invokeMethod("link", arguments: link)
    } else {
      pendingLink = link
    }
  }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "start":
      // Off the main thread: Start waits until the API answers.
      work.async {
        let outcome = self.ensureCore()
        DispatchQueue.main.async {
          if let outcome {
            // The folder still goes back: the app opens and shows that the
            // core is not running.
            result(FlutterError(code: "core", message: outcome, details: NearspanShared.stateDir()))
          } else {
            result(NearspanShared.stateDir())
          }
        }
      }
    case "prepareVpn":
      Task { @MainActor in result(await self.prepareVpn()) }
    // iOS shows no ongoing notification for a VPN, and the app sends none
    // yet: nothing to ask (sys-ntf-permission).
    case "notifications":
      result("granted")
    case "requestNotifications":
      result(true)
    case "declineNotifications":
      result(nil)
    case "openUrl":
      openWebPage(args["url"] as? String ?? "")
      result(nil)
    case "openRdp":
      // TODO(apple): Microsoft's Windows App takes rdp:// links on iOS and
      // macOS; until then the address goes to the clipboard.
      copyToClipboard(args["address"] as? String ?? "")
      result(false)
    case "installedApps":
      // A packet tunnel cannot leave single apps out.
      result([Any]())
    default:
      // exportFiles (iOS: TODO in lib/core/rule_set_files.dart),
      // installUpdate (the App Store and, on macOS, a signed download
      // update the app: docs/apple.md).
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - The core in the app

  /// Runs the core here unless the tunnel has it; nil when it runs (here or
  /// there), else why not.
  private func ensureCore() -> String? {
    if MobileRunning() { return nil }
    if tunnelActive() {
      // The extension serves the API; wait for it rather than take the port.
      return waitForAPI(seconds: 10) ? nil : "the tunnel's core does not answer"
    }
    if paused { return "paused" }
    // The tunnel's status may not be known yet at launch: a core that
    // already answers is the extension's.
    if NearspanShared.apiAnswers() { return nil }
    let platform = self.platform ?? AppCorePlatform()
    self.platform = platform
    var failure: NSError?
    if MobileStart(NearspanShared.stateDir(), NearspanShared.deviceName(), platform, &failure) {
      return nil
    }
    return failure?.localizedDescription ?? "the core did not start"
  }

  private func stopCore() {
    if MobileRunning() { MobileStop() }
  }

  /// iOS suspends an app in the background with the API's port still
  /// bound; the extension could not take it then. So the app's core stops
  /// with the app and comes back with it.
  func appWentToBackground() {
    work.async {
      self.paused = true
      self.stopCore()
    }
  }

  func appCameToForeground() {
    work.async {
      self.paused = false
      _ = self.ensureCore()
    }
  }

  private func waitForAPI(seconds: Int) -> Bool {
    for _ in 0..<(seconds * 4) {
      if NearspanShared.apiAnswers() { return true }
      Thread.sleep(forTimeInterval: 0.25)
    }
    return false
  }

  // MARK: - The tunnel

  private var manager: NETunnelProviderManager?
  private var lastStatus: NEVPNStatus = .invalid

  private func tunnelActive() -> Bool {
    switch lastStatus {
    case .connecting, .connected, .reasserting: return true
    default: return false
    }
  }

  private func observeTunnel() {
    if observing { return }
    observing = true
    _ = NotificationCenter.default.addObserver(forName: .NEVPNStatusDidChange, object: nil, queue: .main) { [weak self] note in
      guard let self, let connection = note.object as? NEVPNConnection else { return }
      self.statusChanged(connection.status)
    }
    Task { @MainActor in
      if let manager = try? await self.loadManager() {
        self.manager = manager
        self.statusChanged(manager.connection.status)
      }
    }
  }

  private func statusChanged(_ status: NEVPNStatus) {
    lastStatus = status
    work.async {
      switch status {
      case .connecting, .connected, .reasserting:
        // The extension takes the core; this one gives the port up.
        self.stopCore()
      case .disconnected, .invalid:
        // The tunnel ended: the core comes back to the app.
        if !self.paused { _ = self.ensureCore() }
      default:
        break
      }
    }
  }

  private func loadManager() async throws -> NETunnelProviderManager? {
    let all = try await NETunnelProviderManager.loadAllFromPreferences()
    return all.first {
      ($0.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier == NearspanShared.tunnelBundle
    }
  }

  /// The VPN configuration in the system's settings, saved (the system asks
  /// the person the first time) with what the extension needs to find the
  /// core's state.
  private func savedManager() async throws -> NETunnelProviderManager {
    let manager = try await loadManager() ?? NETunnelProviderManager()
    let proto = (manager.protocolConfiguration as? NETunnelProviderProtocol) ?? NETunnelProviderProtocol()
    proto.providerBundleIdentifier = NearspanShared.tunnelBundle
    proto.serverAddress = "Nearspan"
    var config: [String: Any] = [
      "stateDir": NearspanShared.stateDir(),
      "deviceName": NearspanShared.deviceName(),
    ]
    #if os(macOS)
    // The system extension runs as root; the files stay the person's.
    config["uid"] = NSNumber(value: getuid())
    config["gid"] = NSNumber(value: getgid())
    #endif
    proto.providerConfiguration = config
    // TODO(apple): the kill switch (includeAllNetworks) and connect on
    // demand (onDemandRules) from the core's settings.
    manager.protocolConfiguration = proto
    manager.localizedDescription = "Nearspan"
    manager.isEnabled = true
    try await manager.saveToPreferences()
    // Apple: load again after a save before starting.
    try await manager.loadFromPreferences()
    self.manager = manager
    return manager
  }

  /// Before a connect: the system extension (macOS) and the VPN
  /// configuration (the system's own question, once), then the hand-over
  /// of the core to the tunnel. True once the tunnel's core answers.
  @MainActor
  private func prepareVpn() async -> Bool {
    if tunnelActive() { return true }
    #if os(macOS)
    guard await SystemExtensionActivator.activate() else { return false }
    #endif
    let manager: NETunnelProviderManager
    do {
      manager = try await savedManager()
    } catch {
      NSLog("nearspan: VPN configuration: \(error.localizedDescription)")
      return false
    }
    return await withCheckedContinuation { continuation in
      work.async {
        self.paused = true
        self.stopCore()
        do {
          try manager.connection.startVPNTunnel()
        } catch {
          NSLog("nearspan: the tunnel did not start: \(error.localizedDescription)")
          self.paused = false
          _ = self.ensureCore()
          continuation.resume(returning: false)
          return
        }
        let up = self.waitForAPI(seconds: 30)
        self.paused = false
        if !up { _ = self.ensureCore() }
        continuation.resume(returning: up)
      }
    }
  }

  // MARK: - Small things

  private func openWebPage(_ text: String) {
    // Web pages only: the sign-in address comes from the network's control
    // server.
    guard let url = URL(string: text), let scheme = url.scheme?.lowercased(),
      scheme == "https" || scheme == "http", !(url.host ?? "").isEmpty
    else { return }
    DispatchQueue.main.async {
      #if os(iOS)
      UIApplication.shared.open(url)
      #else
      _ = NSWorkspace.shared.open(url)
      #endif
    }
  }

  private func copyToClipboard(_ text: String) {
    DispatchQueue.main.async {
      #if os(iOS)
      UIPasteboard.general.string = text
      #else
      NSPasteboard.general.clearContents()
      NSPasteboard.general.setString(text, forType: .string)
      #endif
    }
  }
}

/// Platform for the core while it runs in the app: it has no tunnel to
/// give. A connect goes through "prepareVpn" first, which hands the core to
/// the extension; a start the core begins by itself here (auto-connect, the
/// always-on private network) fails until the person connects (TODO(apple):
/// connect on demand).
final class AppCorePlatform: NSObject, MobilePlatformProtocol {
  private var monitor: PathMonitor?

  func openTun(_ options: MobileTunOptions?, ret0_: UnsafeMutablePointer<Int32>?) throws {
    throw NearspanError("VPN permission is not granted")
  }

  func protect(_ fd: Int32) throws {}

  func startNetworkMonitor(_ listener: MobileNetworkListenerProtocol?) throws {
    monitor?.stop()
    guard let listener else { return }
    monitor = PathMonitor(listener: listener)
    monitor?.start()
  }

  func closeNetworkMonitor() throws {
    monitor?.stop()
    monitor = nil
  }

  func interfacesJSON(_ ret0_: AutoreleasingUnsafeMutablePointer<NSString>?) throws {
    ret0_?.pointee = "[]"
  }

  func findOwnerPackage(
    _ ipProtocol: Int32, sourceAddress: String?, sourcePort: Int32,
    destinationAddress: String?, destinationPort: Int32,
    ret0_: AutoreleasingUnsafeMutablePointer<NSString>?
  ) throws {
    ret0_?.pointee = ""
  }

  func hold(_ hold: Bool) {}
}

#if os(macOS)
/// Activates the system extension that carries the tunnel (once; the person
/// allows it in System Settings, Privacy & Security). The app must run from
/// /Applications for this.
final class SystemExtensionActivator: NSObject, OSSystemExtensionRequestDelegate {
  private var done: ((Bool) -> Void)?
  private static var current: SystemExtensionActivator?

  @MainActor
  static func activate() async -> Bool {
    await withCheckedContinuation { continuation in
      let activator = SystemExtensionActivator()
      current = activator
      activator.done = { ok in
        current = nil
        continuation.resume(returning: ok)
      }
      let request = OSSystemExtensionRequest.activationRequest(
        forExtensionWithIdentifier: NearspanShared.tunnelBundle, queue: .main)
      request.delegate = activator
      OSSystemExtensionManager.shared.submitRequest(request)
    }
  }

  private func finish(_ ok: Bool) {
    let callback = done
    done = nil
    callback?(ok)
  }

  func request(
    _ request: OSSystemExtensionRequest,
    actionForReplacingExtension existing: OSSystemExtensionProperties,
    withExtension ext: OSSystemExtensionProperties
  ) -> OSSystemExtensionRequest.ReplacementAction {
    .replace
  }

  func requestNeedsUserApproval(_ request: OSSystemExtensionRequest) {
    // The request finishes once the person allows it in System Settings.
    NSLog("nearspan: the system extension waits for approval in System Settings")
  }

  func request(_ request: OSSystemExtensionRequest, didFinishWithResult result: OSSystemExtensionRequest.Result) {
    finish(result == .completed)
  }

  func request(_ request: OSSystemExtensionRequest, didFailWithError error: Error) {
    NSLog("nearspan: the system extension: \(error.localizedDescription)")
    finish(false)
  }
}
#endif

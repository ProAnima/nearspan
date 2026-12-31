import Foundation
import NetworkExtension

#if os(iOS)
import Flutter
import NearspanCore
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
/// iOS: the core has one home at a time (docs/apple.md). While the tunnel
/// is off it runs here, in the app, so the UI can read and change
/// everything; for the tunnel it runs in the packet tunnel extension.
/// "prepareVpn", which the app calls before every connect, hands it over:
/// the core here stops, the tunnel starts, the extension starts the core on
/// the same state, and the UI's next call reaches it on the same port. When
/// the tunnel ends, the core comes back here.
///
/// macOS: the core runs only in the system extension, as root, like the
/// Windows service. "start" brings the tunnel up (with no routes until the
/// core asks for them) and "token" asks the extension for the API's port
/// and token (the core's access file, JSON); the app keeps none of the
/// core's state.
final class CoreHost: NSObject {
  static let shared = CoreHost()

  private let work = DispatchQueue(label: "net.proanima.nearspan.core")
  private var coreChannel: FlutterMethodChannel?
  private var linksChannel: FlutterMethodChannel?
  private var pendingLink: String?
  private var linksReady = false
  private var observing = false
  #if os(iOS)
  private var platform: AppCorePlatform?
  /// The export sheet on screen: the picker holds its delegate weakly.
  private var exporter: FileExporter?
  /// While true the app keeps its own core down (the app is in the
  /// background, or hands over to the tunnel).
  private var paused = false
  #else
  /// The start in progress: the app asks again every few seconds while
  /// the person has not allowed the system extension yet.
  private var starting: Task<String?, Never>?
  #endif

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
      #if os(iOS)
      // Off the main thread: Start waits until the API answers.
      work.async {
        let outcome = self.ensureCore()
        DispatchQueue.main.async { Self.answerStart(result, outcome) }
      }
      #else
      Task { @MainActor in
        let outcome = await self.startTunnelCore()
        Self.answerStart(result, outcome)
      }
      #endif
    case "prepareVpn":
      #if os(iOS)
      guard NearspanShared.tunnelAllowed(app: Bundle.main.bundleURL, plugIns: Bundle.main.builtInPlugInsURL) else {
        result(FlutterError(code: "vpn_not_signed", message: "this copy is signed without the right to a VPN", details: nil))
        return
      }
      Task { @MainActor in
        let ready = await self.prepareVpn()
        result(ready)
      }
      #else
      Task { @MainActor in
        let outcome = await self.startTunnelCore()
        result(outcome == nil)
      }
      #endif
    case "token":
      #if os(macOS)
      Task { @MainActor in
        let token = await self.tunnelToken()
        result(token)
      }
      #else
      // iOS: the token is in the App Group, where the app reads it.
      result(FlutterMethodNotImplemented)
      #endif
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
    case "exportFiles":
      #if os(iOS)
      let files = args["files"] as? [[String: Any]] ?? []
      DispatchQueue.main.async { self.exportFiles(files, result) }
      #else
      // macOS: the app saves through file_selector's panels.
      result(FlutterMethodNotImplemented)
      #endif
    case "clipStamp":
      // Changes whenever the clipboard does: the app reads the clipboard
      // only then (iOS asks the person on every read).
      #if os(iOS)
      result(UIPasteboard.general.changeCount)
      #else
      result(NSPasteboard.general.changeCount)
      #endif
    default:
      // installUpdate (the App Store and, on macOS, a signed download
      // update the app: docs/apple.md), and the Android-only saveFile,
      // pickFiles, scanQr, location and requestLocation: the Dart side
      // asks them on Android only.
      result(FlutterMethodNotImplemented)
    }
  }

  /// "start" answers with the app's state folder; on an error too, so the
  /// app opens and shows that the core is not running.
  private static func answerStart(_ result: FlutterResult, _ outcome: String?) {
    if let outcome {
      result(FlutterError(code: "core", message: outcome, details: NearspanShared.stateDir()))
    } else {
      result(NearspanShared.stateDir())
    }
  }

  /// iOS: the core's port is fixed there (daemon.Options.FixedPort).
  private func waitForAPI(seconds: Int) -> Bool {
    for _ in 0..<(seconds * 4) {
      if NearspanShared.apiAnswers() { return true }
      Thread.sleep(forTimeInterval: 0.25)
    }
    return false
  }

  // MARK: - The core in the app (iOS)

  #if os(iOS)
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
  /// with the app and comes back with it. The stop takes a moment (the
  /// engines close): the app asks for that time first.
  func appWentToBackground() {
    let app = UIApplication.shared
    let task = Box(UIBackgroundTaskIdentifier.invalid)
    // Both run on the main queue: whichever comes first ends the task.
    let end = {
      if task.value != .invalid {
        app.endBackgroundTask(task.value)
        task.value = .invalid
      }
    }
    task.value = app.beginBackgroundTask(withName: "nearspan.core.stop", expirationHandler: end)
    work.async {
      self.paused = true
      self.stopCore()
      DispatchQueue.main.async(execute: end)
    }
  }

  func appCameToForeground() {
    work.async {
      self.paused = false
      _ = self.ensureCore()
    }
  }
  #endif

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
    #if os(iOS)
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
    #endif
    // macOS: a tunnel the person stopped in System Settings stays stopped;
    // the app shows that the core is not running until the next connect.
  }

  private func loadManager() async throws -> NETunnelProviderManager? {
    let all = try await NETunnelProviderManager.loadAllFromPreferences()
    return all.first {
      ($0.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier == NearspanShared.tunnelBundle
    }
  }

  /// The VPN configuration in the system's settings, saved (the system asks
  /// the person the first time). It carries nothing for the extension: the
  /// extension finds its state itself (sec-shell-rights).
  private func savedManager() async throws -> NETunnelProviderManager {
    let manager = try await loadManager() ?? NETunnelProviderManager()
    let proto = (manager.protocolConfiguration as? NETunnelProviderProtocol) ?? NETunnelProviderProtocol()
    proto.providerBundleIdentifier = NearspanShared.tunnelBundle
    proto.serverAddress = "Nearspan"
    proto.providerConfiguration = nil
    #if os(macOS)
    // No kill switch on the Mac yet (docs/apple.md): includeAllNetworks
    // stays in the system's configuration across restarts, while the
    // core's intent does not, so a Mac could be left without internet
    // behind an idle tunnel. Off, also for a configuration an earlier
    // build saved with it on.
    proto.includeAllNetworks = false
    // Started with the system, as the Windows service is: the "always" rule
    // brings the tunnel, and with it the core in the system extension, up
    // at boot and again after the system ended it. A person who disconnects
    // it in System Settings turns the rule off with it; the app's next
    // start turns it on again.
    manager.onDemandRules = [NEOnDemandRuleConnect()]
    manager.isOnDemandEnabled = true
    #endif
    // iOS: TODO(apple), the kill switch and connect on demand need the
    // hand-over at launch (docs/apple.md).
    manager.protocolConfiguration = proto
    manager.localizedDescription = "Nearspan"
    manager.isEnabled = true
    try await manager.saveToPreferences()
    // Apple: load again after a save before starting.
    try await manager.loadFromPreferences()
    self.manager = manager
    return manager
  }

  #if os(iOS)
  /// Before a connect: the VPN configuration (the system's own question,
  /// once), then the hand-over of the core to the tunnel. True once the
  /// tunnel's core answers.
  @MainActor
  private func prepareVpn() async -> Bool {
    if tunnelActive() { return true }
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
  #else
  /// The core in the system extension: the extension allowed (once, in
  /// System Settings), the VPN configuration saved (once), the tunnel up.
  /// nil once its API answers, else why not. Calls while one runs wait for
  /// it instead of asking the system again.
  @MainActor
  private func startTunnelCore() async -> String? {
    if let starting { return await starting.value }
    let task = Task { @MainActor () -> String? in
      defer { self.starting = nil }
      if await self.tunnelCoreAnswers() { return nil }
      if self.tunnelActive() {
        return await self.waitForTunnelCore(seconds: 10) ? nil : "the tunnel's core does not answer"
      }
      guard await SystemExtensionActivator.activate() else {
        return "the system extension is not allowed (System Settings, Privacy & Security)"
      }
      let manager: NETunnelProviderManager
      do {
        manager = try await self.savedManager()
      } catch {
        return "VPN configuration: \(error.localizedDescription)"
      }
      do {
        try manager.connection.startVPNTunnel()
      } catch {
        return "the tunnel did not start: \(error.localizedDescription)"
      }
      return await self.waitForTunnelCore(seconds: 30) ? nil : "the tunnel's core does not answer"
    }
    starting = task
    return await task.value
  }

  /// Whether the extension's core answers, on the port it says it took
  /// (another program may hold the usual one).
  @MainActor
  private func tunnelCoreAnswers() async -> Bool {
    guard let access = await tunnelToken() else { return false }
    let port = NearspanShared.port(ofAccess: access.data(using: .utf8))
    return await withCheckedContinuation { continuation in
      work.async { continuation.resume(returning: NearspanShared.apiAnswers(port: port)) }
    }
  }

  @MainActor
  private func waitForTunnelCore(seconds: Int) async -> Bool {
    let deadline = Date().addingTimeInterval(TimeInterval(seconds))
    repeat {
      if await tunnelCoreAnswers() { return true }
      try? await Task.sleep(nanoseconds: 250_000_000)
    } while Date() < deadline
    return false
  }

  /// The API's port and token of the core in the system extension (its
  /// access file, JSON), asked of the extension itself (its state is
  /// root's); nil while it does not run.
  @MainActor
  private func tunnelToken() async -> String? {
    var current = manager
    if current == nil { current = try? await loadManager() }
    guard let session = current?.connection as? NETunnelProviderSession else { return nil }
    // A tunnel that is down has no core to ask: no message, no wait.
    switch session.status {
    case .connecting, .connected, .reasserting: break
    default: return nil
    }
    return await withCheckedContinuation { continuation in
      let once = OneShot<String?> { continuation.resume(returning: $0) }
      do {
        try session.sendProviderMessage(NearspanShared.tokenMessage) { data in
          once.fire(data.flatMap { String(data: $0, encoding: .utf8) })
        }
      } catch {
        once.fire(nil)
      }
      // The system does not promise an answer from a tunnel that is going
      // down.
      DispatchQueue.main.asyncAfter(deadline: .now() + 5) { once.fire(nil) }
    }
  }
  #endif

  // MARK: - Files (iOS)

  #if os(iOS)
  /// Saves copies of JSON files (rule sets, the copy of the data) where the
  /// person picks, with the system's export sheet: a folder in Files, iCloud
  /// Drive or another app's provider, which asks before it replaces a file.
  /// The files are written into a fresh temporary folder first, under their
  /// own names, and removed once the sheet closes (the copy of the data holds
  /// the passwords of the person's routes). Answers how many were saved, or
  /// nil when the person cancelled.
  private func exportFiles(_ files: [[String: Any]], _ result: @escaping FlutterResult) {
    exporter?.finish(nil)
    let manager = FileManager.default
    let temporary = manager.temporaryDirectory
    // Folders an earlier sheet left behind: the app ended while it was open.
    for old in (try? manager.contentsOfDirectory(at: temporary, includingPropertiesForKeys: nil)) ?? []
    where old.lastPathComponent.hasPrefix(Self.exportPrefix) {
      try? manager.removeItem(at: old)
    }
    let folder = temporary.appendingPathComponent("\(Self.exportPrefix)\(UUID().uuidString)", isDirectory: true)
    var urls: [URL] = []
    do {
      try manager.createDirectory(at: folder, withIntermediateDirectories: true)
      for file in files {
        guard let name = file["name"] as? String, let content = file["content"] as? String else { continue }
        // A bare file name: nothing the app sends names a folder.
        let bare = (name as NSString).lastPathComponent
        guard !bare.isEmpty, bare != ".", bare != "..", !urls.contains(where: { $0.lastPathComponent == bare })
        else { continue }
        let url = folder.appendingPathComponent(bare, isDirectory: false)
        try Data(content.utf8).write(to: url, options: .atomic)
        urls.append(url)
      }
    } catch {
      try? manager.removeItem(at: folder)
      result(FlutterError(code: "export", message: error.localizedDescription, details: nil))
      return
    }
    guard !urls.isEmpty else {
      try? manager.removeItem(at: folder)
      result(0)
      return
    }
    guard let presenter = Self.topViewController() else {
      try? manager.removeItem(at: folder)
      result(FlutterError(code: "export", message: "No view controller to present the export sheet", details: nil))
      return
    }
    let exporter = FileExporter { [weak self] saved in
      try? FileManager.default.removeItem(at: folder)
      self?.exporter = nil
      result(saved)
    }
    self.exporter = exporter
    let picker = UIDocumentPickerViewController(forExporting: urls, asCopy: true)
    picker.delegate = exporter
    presenter.present(picker, animated: true)
  }

  private static let exportPrefix = "nearspan-export-"

  /// The view controller on top of the key window, to present a sheet from.
  private static func topViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let windows = scenes.flatMap { $0.windows }
    var top = (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }
  #endif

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

/// Calls its action once, with the first value it is given.
final class OneShot<Value> {
  private let lock = NSLock()
  private var action: ((Value) -> Void)?

  init(_ action: @escaping (Value) -> Void) {
    self.action = action
  }

  func fire(_ value: Value) {
    lock.lock()
    let run = action
    action = nil
    lock.unlock()
    run?(value)
  }
}

#if os(iOS)
/// The delegate of the export sheet: answers once, with how many files were
/// saved or nil when the person cancelled.
final class FileExporter: NSObject, UIDocumentPickerDelegate {
  private var done: ((Int?) -> Void)?

  init(_ done: @escaping (Int?) -> Void) {
    self.done = done
  }

  func finish(_ saved: Int?) {
    let callback = done
    done = nil
    callback?(saved)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    finish(urls.count)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    finish(nil)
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

  // gomobile: a Go string result is a nonnull NSString, not "throws".
  func interfacesJSON(_ error: NSErrorPointer) -> String {
    "[]"
  }

  func findOwnerPackage(
    _ ipProtocol: Int32, sourceAddress: String?, sourcePort: Int32,
    destinationAddress: String?, destinationPort: Int32, error: NSErrorPointer
  ) -> String {
    ""
  }

  func hold(_ hold: Bool) {}
}
#endif

#if os(macOS)
/// Activates the system extension that carries the tunnel (once; the person
/// allows it in System Settings, Privacy & Security). The app must run from
/// /Applications for this.
final class SystemExtensionActivator: NSObject, OSSystemExtensionRequestDelegate {
  /// How long the app waits for the person to allow the extension; the next
  /// start asks again.
  static let approvalTimeout: TimeInterval = 120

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
      DispatchQueue.main.asyncAfter(deadline: .now() + approvalTimeout) { [weak activator] in
        activator?.finish(false)
      }
    }
  }

  /// One answer per request, on the main queue (the request's own).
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
    // The request finishes once the person allows it in System Settings,
    // or the timeout ends the wait.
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

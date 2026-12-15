import Foundation
import NearspanCore
import NetworkExtension

/// The packet tunnel: an app extension on iOS, a system extension on macOS
/// (docs/apple.md). It runs nearspan-core, the same core as the Windows
/// service and the Android app, and serves the local API on 127.0.0.1.
///
/// iOS: the state is in the App Group, shared with the app; the tunnel runs
/// while the core needs the interface (OpenTun) and ends when it needs none
/// any more (Hold(false)): then the app runs the core again.
///
/// macOS: the extension runs as root and is the core's only home, like the
/// Windows service; its state is in its own folder, which the app never
/// names, and the app asks it for the API's port and token
/// (handleAppMessage). The
/// tunnel stays up without routes while the core needs no interface.
final class PacketTunnelProvider: NEPacketTunnelProvider {
  private var platform: TunnelPlatform?
  private var stateDir: String?

  override func startTunnel(options: [String: NSObject]?, completionHandler: @escaping (Error?) -> Void) {
    // Found here, never taken from the VPN configuration the app saved: on
    // macOS this process is root and must not act on a path or an owner
    // the user's side gives it (sec-shell-rights).
    let stateDir = NearspanShared.coreStateDir()
    self.stateDir = stateDir
    let deviceName = NearspanShared.deviceName()
    MobileSetNetworkExtension(true)

    let platform = TunnelPlatform(provider: self, started: completionHandler)
    self.platform = platform
    DispatchQueue.global(qos: .userInitiated).async {
      // iOS: the app stops its own core when it sees the tunnel start; until
      // it has, the API's port is taken.
      var failure: NSError?
      for _ in 0..<TunnelPlatform.portAttempts {
        failure = nil
        if MobileStart(stateDir, deviceName, platform, &failure) { break }
        Thread.sleep(forTimeInterval: 0.5)
      }
      if let failure {
        platform.finishStart(NearspanError("the core did not start: \(failure.localizedDescription)"))
        return
      }
      platform.waitForInterface()
    }
  }

  override func stopTunnel(with reason: NEProviderStopReason, completionHandler: @escaping () -> Void) {
    platform?.stopping = true
    DispatchQueue.global(qos: .userInitiated).async {
      MobileStop()
      completionHandler()
    }
  }

  /// The app talks to the core over its local API; the one thing it asks
  /// here is the API's port and token (the core's access file, api.json),
  /// which on macOS sit where it cannot read them. Only while the core runs:
  /// a file a stopped core left names a port another program may hold now.
  /// Only the app that saved this VPN configuration reaches this (the
  /// system loads a configuration only for the app that made it), and the
  /// message is matched exactly: no other request is answered
  /// (sec-shell-ipc).
  override func handleAppMessage(_ messageData: Data, completionHandler: ((Data?) -> Void)?) {
    guard messageData == NearspanShared.tokenMessage, MobileRunning(), let stateDir,
      let access = try? Data(contentsOf: URL(fileURLWithPath: stateDir).appendingPathComponent(NearspanShared.accessFile))
    else {
      completionHandler?(nil)
      return
    }
    completionHandler?(access)
  }
}

/// Gives the core what only the Network Extension can: the tunnel
/// interface (from setTunnelNetworkSettings), the default network, and the
/// end of the tunnel when the core needs it no more.
final class TunnelPlatform: NSObject, MobilePlatformProtocol {
  /// Tries to start the core while the app still holds the port (0.5 s each).
  static let portAttempts = 40
  /// How long the core may take to ask for the interface after it started:
  /// the app sends "connect" as soon as the API answers.
  static let startTimeout: TimeInterval = 60
  /// A restart closes the interface and opens it again: wait that long
  /// before the tunnel goes idle.
  static let idleGrace: TimeInterval = 3
  /// macOS: the extension is the core's home, so the tunnel stays up
  /// without routes while the core needs no interface. iOS: it ends, and
  /// the core goes back to the app.
  #if os(macOS)
  static let keepsCore = true
  #else
  static let keepsCore = false
  #endif

  private weak var provider: NEPacketTunnelProvider?
  private let lock = NSLock()
  private var started: ((Error?) -> Void)?
  private var held = false
  private var idleTimer: DispatchWorkItem?
  private var monitor: PathMonitor?
  var stopping = false

  init(provider: NEPacketTunnelProvider, started: @escaping (Error?) -> Void) {
    self.provider = provider
    self.started = started
  }

  /// Ends the system's "connecting": nil once the interface is up, an error
  /// when the core cannot start or asked for nothing.
  func finishStart(_ error: Error?) {
    lock.lock()
    let done = started
    started = nil
    lock.unlock()
    guard let done else { return }
    if error != nil { MobileStop() }
    done(error)
  }

  private var isStarting: Bool {
    lock.lock()
    defer { lock.unlock() }
    return started != nil
  }

  func waitForInterface() {
    if Self.keepsCore {
      // The core runs: the tunnel is up, with no routes until it asks
      // (unless it already has: auto-connect at start).
      lock.lock()
      let busy = held
      lock.unlock()
      let delay: TimeInterval = busy ? Self.startTimeout : 0
      DispatchQueue.global().asyncAfter(deadline: .now() + delay) { [weak self] in
        guard let self, self.isStarting else { return }
        self.goIdle { [weak self] error in self?.finishStart(error) }
      }
      return
    }
    DispatchQueue.global().asyncAfter(deadline: .now() + Self.startTimeout) { [weak self] in
      self?.finishStart(NearspanError("nothing to connect"))
    }
  }

  // MARK: - MobilePlatform

  func openTun(_ options: MobileTunOptions?, ret0_: UnsafeMutablePointer<Int32>?) throws {
    guard let options, let provider else { throw NearspanError("no tunnel options") }
    cancelIdle()
    let settings = Self.networkSettings(options)
    let done = DispatchSemaphore(value: 0)
    let failure = Box<Error?>(nil)
    provider.setTunnelNetworkSettings(settings) { error in
      failure.value = error
      done.signal()
    }
    done.wait()
    if let error = failure.value { throw error }
    let fd = MobileTunnelFileDescriptor()
    if fd < 0 { throw NearspanError("the tunnel interface has no file descriptor") }
    ret0_?.pointee = fd
    hold(true)
    finishStart(nil)
  }

  func protect(_ fd: Int32) throws {
    // The provider's own sockets never enter its tunnel.
  }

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

  // gomobile returns a Go string as a nonnull NSString with an NSError**
  // after it, which Swift does not turn into "throws".
  func interfacesJSON(_ error: NSErrorPointer) -> String {
    // Not asked on Apple: Go reads the interfaces itself there.
    "[]"
  }

  func findOwnerPackage(
    _ ipProtocol: Int32, sourceAddress: String?, sourcePort: Int32,
    destinationAddress: String?, destinationPort: Int32, error: NSErrorPointer
  ) -> String {
    // A packet tunnel is not told which app a connection belongs to.
    ""
  }

  func hold(_ hold: Bool) {
    lock.lock()
    held = hold
    idleTimer?.cancel()
    idleTimer = nil
    let starting = started != nil
    if !hold && !starting && !stopping {
      let timer = DispatchWorkItem { [weak self] in self?.endIfIdle() }
      idleTimer = timer
      DispatchQueue.global().asyncAfter(deadline: .now() + Self.idleGrace, execute: timer)
    }
    lock.unlock()
  }

  private func cancelIdle() {
    lock.lock()
    idleTimer?.cancel()
    idleTimer = nil
    lock.unlock()
  }

  /// The VPN and the private network are both off. iOS: the tunnel ends,
  /// and the app takes the core back. macOS: the tunnel stays, with no
  /// routes, so nothing is sent into an interface nobody reads.
  private func endIfIdle() {
    lock.lock()
    let idle = !held && !stopping
    lock.unlock()
    guard idle else { return }
    if Self.keepsCore {
      goIdle { error in
        if let error { NSLog("nearspan: idle tunnel settings: \(error.localizedDescription)") }
      }
    } else {
      provider?.cancelTunnelWithError(nil)
    }
  }

  /// A tunnel with no addresses, routes or DNS: up, carrying nothing.
  private func goIdle(_ done: @escaping (Error?) -> Void) {
    guard let provider else {
      done(NearspanError("the tunnel is gone"))
      return
    }
    provider.setTunnelNetworkSettings(NEPacketTunnelNetworkSettings(tunnelRemoteAddress: "127.0.0.1"), completionHandler: done)
  }

  // MARK: - Network settings

  static let meshRoutes: Set<String> = ["100.64.0.0/10", "fd7a:115c:a1e0::/48"]

  /// The tunnel the core asked for: its addresses, routes, DNS and MTU.
  static func networkSettings(_ o: MobileTunOptions) -> NEPacketTunnelNetworkSettings {
    let settings = NEPacketTunnelNetworkSettings(tunnelRemoteAddress: "127.0.0.1")
    settings.mtu = NSNumber(value: o.mtu)

    let v4 = prefixes(o.inet4Address)
    if !v4.isEmpty {
      let ipv4 = NEIPv4Settings(addresses: v4.map { $0.address }, subnetMasks: v4.map { mask4($0.length) })
      ipv4.includedRoutes = prefixes(o.inet4Routes).map {
        NEIPv4Route(destinationAddress: $0.address, subnetMask: mask4($0.length))
      }
      settings.ipv4Settings = ipv4
    }
    let v6 = prefixes(o.inet6Address)
    if !v6.isEmpty {
      let ipv6 = NEIPv6Settings(addresses: v6.map { $0.address }, networkPrefixLengths: v6.map { NSNumber(value: $0.length) })
      ipv6.includedRoutes = prefixes(o.inet6Routes).map {
        NEIPv6Route(destinationAddress: $0.address, networkPrefixLength: NSNumber(value: $0.length))
      }
      settings.ipv6Settings = ipv6
    }

    let dns = o.dnsServers.split(separator: ",").map { String($0) }.filter { !$0.isEmpty }
    if !dns.isEmpty {
      let dnsSettings = NEDNSSettings(servers: dns)
      // The whole VPN takes every name; the private network alone leaves
      // the system's DNS as it is (TODO(apple): its own domain, as
      // matchDomains, once the core passes it).
      let routes = Set((o.inet4Routes + "," + o.inet6Routes).split(separator: ",").map { String($0) })
      if !routes.isSubset(of: meshRoutes) {
        dnsSettings.matchDomains = [""]
      }
      settings.dnsSettings = dnsSettings
    }
    return settings
  }

  /// "10.0.0.1/30,10.1.0.0/16" -> [(10.0.0.1, 30), (10.1.0.0, 16)].
  static func prefixes(_ list: String) -> [(address: String, length: Int)] {
    list.split(separator: ",").compactMap { item in
      let parts = item.split(separator: "/")
      guard parts.count == 2, let length = Int(parts[1]) else { return nil }
      return (address: String(parts[0]), length: length)
    }
  }

  static func mask4(_ length: Int) -> String {
    let bits: UInt32 = length <= 0 ? 0 : (length >= 32 ? 0xFFFF_FFFF : ~(UInt32(0xFFFF_FFFF) >> UInt32(length)))
    return "\(bits >> 24 & 0xFF).\(bits >> 16 & 0xFF).\(bits >> 8 & 0xFF).\(bits & 0xFF)"
  }
}

import Foundation
import NearspanCore
import NetworkExtension

/// The packet tunnel: an app extension on iOS, a system extension on macOS
/// (docs/apple.md). It runs nearspan-core, the same core as the Windows
/// service and the Android app, with its state in the App Group, and serves
/// the local API on 127.0.0.1 while the tunnel is up. The core decides when
/// it needs the tunnel interface (OpenTun) and when it needs none any more
/// (Hold(false)): then the tunnel stops and the app runs the core again.
final class PacketTunnelProvider: NEPacketTunnelProvider {
  private var platform: TunnelPlatform?

  override func startTunnel(options: [String: NSObject]?, completionHandler: @escaping (Error?) -> Void) {
    let config = (protocolConfiguration as? NETunnelProviderProtocol)?.providerConfiguration ?? [:]
    // The app writes these when it saves the VPN configuration; on macOS
    // the system extension runs as root and must not take root's group
    // container, so the app's folder comes from there.
    let stateDir = (config["stateDir"] as? String) ?? NearspanShared.stateDir()
    let deviceName = (config["deviceName"] as? String) ?? NearspanShared.deviceName()
    #if os(macOS)
    if let uid = (config["uid"] as? NSNumber)?.int32Value, let gid = (config["gid"] as? NSNumber)?.int32Value {
      MobileSetStateOwner(uid, gid)
    }
    #endif
    MobileSetNetworkExtension(true)

    let platform = TunnelPlatform(provider: self, started: completionHandler)
    self.platform = platform
    DispatchQueue.global(qos: .userInitiated).async {
      // The app stops its own core when it sees the tunnel start; until it
      // has, the API's port is taken.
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

  override func handleAppMessage(_ messageData: Data, completionHandler: ((Data?) -> Void)?) {
    // The app talks to the core over its local API, not here.
    completionHandler?(nil)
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
  /// before the tunnel goes for good.
  static let idleGrace: TimeInterval = 3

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

  func waitForInterface() {
    DispatchQueue.global().asyncAfter(deadline: .now() + Self.startTimeout) { [weak self] in
      self?.finishStart(NearspanError("nothing to connect"))
    }
  }

  // MARK: - MobilePlatform

  func openTun(_ options: MobileTunOptions?, ret0_: UnsafeMutablePointer<Int32>?) throws {
    guard let options, let provider else { throw NearspanError("no tunnel options") }
    let settings = Self.networkSettings(options)
    let done = DispatchSemaphore(value: 0)
    var failure: Error?
    provider.setTunnelNetworkSettings(settings) { error in
      failure = error
      done.signal()
    }
    done.wait()
    if let failure { throw failure }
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

  func interfacesJSON(_ ret0_: AutoreleasingUnsafeMutablePointer<NSString>?) throws {
    // Not asked on Apple: Go reads the interfaces itself there.
    ret0_?.pointee = "[]"
  }

  func findOwnerPackage(
    _ ipProtocol: Int32, sourceAddress: String?, sourcePort: Int32,
    destinationAddress: String?, destinationPort: Int32,
    ret0_: AutoreleasingUnsafeMutablePointer<NSString>?
  ) throws {
    // A packet tunnel is not told which app a connection belongs to.
    ret0_?.pointee = ""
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

  /// The VPN and the private network are both off: the tunnel ends, and
  /// the app takes the core back.
  private func endIfIdle() {
    lock.lock()
    let idle = !held
    lock.unlock()
    if idle { provider?.cancelTunnelWithError(nil) }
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

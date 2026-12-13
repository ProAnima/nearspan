import Foundation
import Network
import NearspanCore

/// Tells the core the default network now and on every change (Wi-Fi,
/// cellular, wired, none), as NetworkMonitor.kt does on Android, so
/// sing-box binds its sockets to the network that works.
final class PathMonitor {
  private let monitor = NWPathMonitor()
  private let queue = DispatchQueue(label: "net.proanima.nearspan.path")
  private let listener: MobileNetworkListenerProtocol

  init(listener: MobileNetworkListenerProtocol) {
    self.listener = listener
  }

  func start() {
    monitor.pathUpdateHandler = { [weak self] path in self?.report(path) }
    monitor.start(queue: queue)
  }

  func stop() {
    monitor.cancel()
  }

  private func report(_ path: NWPath) {
    // The tunnel's own utun is never the way out.
    let way = path.availableInterfaces.first { !$0.name.hasPrefix("utun") && $0.type != .loopback }
    guard path.status == .satisfied, let way else {
      listener.updateDefaultInterface("", index: -1, expensive: false)
      return
    }
    listener.updateDefaultInterface(way.name, index: Int32(way.index), expensive: path.isExpensive)
  }
}

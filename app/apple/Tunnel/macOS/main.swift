import Foundation
import NetworkExtension

// The macOS packet tunnel is a system extension (Developer ID, outside the
// App Store): a process of its own that the system starts as root and that
// serves PacketTunnelProvider (Info.plist, NEProviderClasses).
autoreleasepool {
  NEProvider.startSystemExtensionMode()
}
dispatchMain()

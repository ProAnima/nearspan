import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  /// The menu bar item (lib/core/tray.dart); it keeps the app running after
  /// the window is closed.
  private(set) var statusItem: StatusItemController?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    // Closed to the menu bar, opened again from there.
    self.isReleasedWhenClosed = false

    RegisterGeneratedPlugins(registry: flutterViewController)

    // The channels to the core and for nearspan: links, as on Android and iOS.
    let messenger = flutterViewController.registrar(forPlugin: "NearspanCore").messenger
    CoreHost.shared.attach(messenger)
    statusItem = StatusItemController(messenger: messenger, window: self)

    super.awakeFromNib()
  }
}

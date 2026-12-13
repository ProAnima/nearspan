import AppKit
import FlutterMacOS

/// The menu bar item on macOS, the counterpart of the Windows tray icon
/// (flutter_window.cpp), behind the same channel "nearspan/tray" and driven
/// by the same lib/core/tray.dart: the brand's state mark (sys-tray: a
/// template image, <state>Template.png from icons/platform/nearspan/tray/macos),
/// the tooltip and the menu. The window can be closed; the app stays in the
/// menu bar.
final class StatusItemController: NSObject {
  private let channel: FlutterMethodChannel
  private weak var window: NSWindow?
  private var item: NSStatusItem?

  init(messenger: FlutterBinaryMessenger, window: NSWindow) {
    channel = FlutterMethodChannel(name: "nearspan/tray", binaryMessenger: messenger)
    self.window = window
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call)
      result(nil)
    }
    let center = NotificationCenter.default
    center.addObserver(self, selector: #selector(hidden), name: NSWindow.willCloseNotification, object: window)
    center.addObserver(self, selector: #selector(hidden), name: NSWindow.didMiniaturizeNotification, object: window)
    center.addObserver(self, selector: #selector(shown), name: NSWindow.didDeminiaturizeNotification, object: window)
    center.addObserver(self, selector: #selector(shown), name: NSWindow.didBecomeKeyNotification, object: window)
  }

  @objc private func hidden() { channel.invokeMethod("visible", arguments: false) }
  @objc private func shown() { channel.invokeMethod("visible", arguments: true) }

  private func handle(_ call: FlutterMethodCall) {
    switch call.method {
    case "update":
      if let args = call.arguments as? [String: Any] { update(args) }
    case "show":
      show()
    case "quit":
      NSApp.terminate(nil)
    default:
      break
    }
  }

  func show() {
    NSApp.activate(ignoringOtherApps: true)
    window?.makeKeyAndOrderFront(nil)
  }

  private func update(_ args: [String: Any]) {
    let item = self.item ?? NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    self.item = item
    let mark = args["mark"] as? String ?? "offline"
    if let image = NSImage(named: "\(mark)Template") {
      image.isTemplate = true
      item.button?.image = image
    }
    item.button?.toolTip = args["tooltip"] as? String
    item.button?.setAccessibilityLabel(args["tooltip"] as? String)

    let menu = NSMenu()
    menu.autoenablesItems = false
    for entry in args["items"] as? [[String: Any]] ?? [] {
      if entry["separator"] as? Bool == true {
        menu.addItem(.separator())
        continue
      }
      let entryItem = NSMenuItem(title: entry["label"] as? String ?? "", action: #selector(picked(_:)), keyEquivalent: "")
      entryItem.target = self
      entryItem.tag = entry["id"] as? Int ?? 0
      entryItem.isEnabled = entry["enabled"] as? Bool ?? true
      if entry["bold"] as? Bool == true {
        entryItem.attributedTitle = NSAttributedString(
          string: entryItem.title, attributes: [.font: NSFont.boldSystemFont(ofSize: NSFont.systemFontSize)])
      }
      menu.addItem(entryItem)
    }
    item.menu = menu
  }

  @objc private func picked(_ sender: NSMenuItem) {
    channel.invokeMethod("menu", arguments: sender.tag)
  }
}

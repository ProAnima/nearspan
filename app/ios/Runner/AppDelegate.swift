import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let sceneEvents = NearspanSceneEvents()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // iOS keeps a suspended app's sockets: the core here gives the API's
    // port up in the background, so the tunnel's core can take it.
    let center = NotificationCenter.default
    _ = center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { _ in
      CoreHost.shared.appWentToBackground()
    }
    _ = center.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { _ in
      CoreHost.shared.appCameToForeground()
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // The channels to the core and for nearspan: links (lib/core/android_bridge.dart,
    // lib/core/link_channel.dart): the same as on Android.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NearspanCore") {
      CoreHost.shared.attach(registrar.messenger())
      registrar.addSceneDelegate(sceneEvents)
    }
  }
}

/// nearspan: links that open the app (Info.plist, CFBundleURLTypes): at a
/// cold start and while it runs.
final class NearspanSceneEvents: NSObject, FlutterSceneLifeCycleDelegate {
  func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions?) -> Bool {
    for context in connectionOptions?.urlContexts ?? [] {
      CoreHost.shared.open(context.url)
    }
    return false
  }

  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
    var handled = false
    for context in URLContexts where context.url.scheme?.lowercased() == "nearspan" {
      CoreHost.shared.open(context.url)
      handled = true
    }
    return handled
  }
}

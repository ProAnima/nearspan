import 'package:flutter/services.dart';

/// The Android side of the app (MainActivity / CoreBridge.kt): the core runs
/// inside the app, the VPN interface comes from NearspanVpnService.
///
/// iOS and macOS answer on the same channel (app/apple/App/CoreHost.swift).
/// On iOS the core runs in the app while the tunnel is off and in the
/// packet tunnel extension while it is on; prepareVpn hands it over. On
/// macOS it runs only in the system extension, and the token comes from
/// there ([token]; docs/apple.md). The Android-only methods (installed
/// apps, the APK installer, export to a folder) are not answered there.
class AndroidBridge {
  static const _channel = MethodChannel('nearspan/core');

  /// Starts the core if needed; returns its state directory (api.token,
  /// ui.json; on macOS ui.json only).
  static Future<String> start() async => await _channel.invokeMethod<String>('start') ?? '';

  /// macOS: the API token of the core in the system extension, which keeps
  /// its state where the app cannot read it.
  static Future<String> token() async => await _channel.invokeMethod<String>('token') ?? '';

  /// Asks Android for VPN permission (the system dialog, once); true when
  /// granted.
  static Future<bool> prepareVpn() async => await _channel.invokeMethod<bool>('prepareVpn') ?? false;

  /// Whether the app may post notifications (Android 13+ asks):
  /// 'granted', 'ask' while it has not asked yet, or 'off' once it has
  /// and the answer was no (it does not ask again).
  static Future<String> notifications() async => await _channel.invokeMethod<String>('notifications') ?? 'granted';

  /// Asks the system for notifications (its own dialog, once); true when
  /// allowed.
  static Future<bool> requestNotifications() async =>
      await _channel.invokeMethod<bool>('requestNotifications') ?? false;

  /// The person chose to go on without notifications: the app does not ask.
  static Future<void> declineNotifications() => _channel.invokeMethod<void>('declineNotifications');

  /// Opens a Remote Desktop client on [address]; false when none is
  /// installed (the store page opens instead).
  /// Hands the verified APK to the system installer: 'started', or
  /// 'permission' when the user must first allow installs from this app.
  static Future<String> installUpdate(String path) async =>
      await _channel.invokeMethod<String>('installUpdate', {'path': path}) ?? '';

  /// Opens a web page in the browser.
  static Future<void> openUrl(String url) => _channel.invokeMethod<void>('openUrl', {'url': url});

  static Future<bool> openRdp(String address) async =>
      await _channel.invokeMethod<bool>('openRdp', {'address': address}) ?? false;

  /// Asks for a folder (the Storage Access Framework) and writes the files
  /// there; a name that is taken gets the system's suffix, nothing is
  /// replaced. How many were written, or null when no folder was chosen.
  static Future<int?> exportFiles(List<({String name, String content})> files) => _channel.invokeMethod<int>(
    'exportFiles',
    {
      'files': [
        for (final f in files) {'name': f.name, 'content': f.content},
      ],
    },
  );

  /// Installed apps with a launcher icon, by name: (package, label).
  static Future<List<({String package, String label})>> installedApps() async {
    final raw = await _channel.invokeMethod<List<Object?>>('installedApps') ?? const [];
    return [
      for (final e in raw.whereType<Map<Object?, Object?>>())
        (package: '${e['package'] ?? ''}', label: '${e['label'] ?? ''}'),
    ];
  }
}

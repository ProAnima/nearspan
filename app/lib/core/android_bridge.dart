import 'package:flutter/services.dart';

/// The Android side of the app (MainActivity / CoreBridge.kt): the core runs
/// inside the app, the VPN interface comes from NearspanVpnService.
class AndroidBridge {
  static const _channel = MethodChannel('nearspan/core');

  /// Starts the core if needed; returns its state directory (api.token).
  static Future<String> start() async => await _channel.invokeMethod<String>('start') ?? '';

  /// Asks Android for VPN permission (the system dialog, once); true when
  /// granted.
  static Future<bool> prepareVpn() async => await _channel.invokeMethod<bool>('prepareVpn') ?? false;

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

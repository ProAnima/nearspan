import 'package:flutter/services.dart';

import 'core_client.dart' show CoreException;

/// The Android side of the app (MainActivity / CoreBridge.kt): the core runs
/// inside the app, the VPN interface comes from NearspanVpnService.
///
/// iOS and macOS answer on the same channel (app/apple/App/CoreHost.swift).
/// On iOS the core runs in the app while the tunnel is off and in the
/// packet tunnel extension while it is on; prepareVpn hands it over. On
/// macOS it runs only in the system extension, and its port and token come
/// from there ([token]; docs/apple.md). The Android-only methods (installed
/// apps, the APK installer, save and pick files) are not answered there; iOS
/// answers [exportFiles] with its export sheet.
class AndroidBridge {
  static const _channel = MethodChannel('nearspan/core');

  /// Starts the core if needed; returns its state directory (api.json,
  /// ui.json; on macOS ui.json only).
  static Future<String> start() async => await _channel.invokeMethod<String>('start') ?? '';

  /// macOS: the access file (the API's port and token, JSON) of the core in
  /// the system extension, which keeps its state where the app cannot read
  /// it; empty while the core does not run.
  static Future<String> token() async => await _channel.invokeMethod<String>('token') ?? '';

  /// Asks the system for VPN permission (its own dialog, once); true when
  /// granted. An iPhone copy whose signature has no right to a VPN (a free
  /// Apple ID) is told apart: no permission of the person's helps there.
  static Future<bool> prepareVpn() async {
    try {
      return await _channel.invokeMethod<bool>('prepareVpn') ?? false;
    } on PlatformException catch (e) {
      if (e.code != 'vpn_not_signed') rethrow;
      throw CoreException(e.message ?? e.code, code: e.code);
    }
  }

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

  /// Opens the app's notification settings in the system, where they are
  /// turned on or off once the app has asked.
  static Future<void> openNotificationSettings() => _channel.invokeMethod<void>('openNotificationSettings');

  /// Opens a Remote Desktop client on [address]; false when none is
  /// installed (the store page opens instead).
  /// Hands the verified APK to the system installer: 'started', or
  /// 'permission' when the user must first allow installs from this app.
  static Future<String> installUpdate(String path) async =>
      await _channel.invokeMethod<String>('installUpdate', {'path': path}) ?? '';

  /// Opens a web page in the browser.
  /// macOS: the system's kill switch for the tunnel (includeAllNetworks),
  /// on while the VPN is wanted with the kill switch on (AppState). True once
  /// the VPN configuration says so; a running tunnel restarts to take it.

  static Future<void> openUrl(String url) => _channel.invokeMethod<void>('openUrl', {'url': url});

  static Future<bool> openRdp(String address) async =>
      await _channel.invokeMethod<bool>('openRdp', {'address': address}) ?? false;

  /// Android: asks for a folder (the Storage Access Framework) and writes the
  /// files there; a name that is taken gets the system's suffix, nothing is
  /// replaced. iOS: the system's export sheet saves copies of the files where
  /// the person picks. How many were written, or null when no place was
  /// chosen.
  static Future<int?> exportFiles(List<({String name, String content})> files) => _channel.invokeMethod<int>(
    'exportFiles',
    {
      'files': [
        for (final f in files) {'name': f.name, 'content': f.content},
      ],
    },
  );

  /// Android: the system's "save as" (ACTION_CREATE_DOCUMENT) for one JSON
  /// file, [name] offered; true once written, false when cancelled.
  static Future<bool> saveFile(String name, String content) async =>
      await _channel.invokeMethod<bool>('saveFile', {'name': name, 'content': content}) ?? false;

  /// Android: files the person picks (ACTION_OPEN_DOCUMENT, of any type), each
  /// read up to [maxBytes]: maps with the name and either "bytes" or a "code"
  /// (too_large, unreadable); see file_dialogs.dart. Null when none.
  static Future<List<Object?>?> pickFiles({required int maxBytes}) =>
      _channel.invokeMethod<List<Object?>>('pickFiles', {'maxBytes': maxBytes});

  /// When the clipboard's content was set (ClipDescription's timestamp), or
  /// null when it holds nothing: the app reads the clipboard only when this
  /// changed, so Android does not report a read on every return to the app.
  static Future<int?> clipStamp() => _channel.invokeMethod<int>('clipStamp');

  /// Opens the camera to read a QR code (QrScanActivity); the text it held,
  /// or null when the person closed it or the camera was not allowed. The
  /// texts are the screen's words in the app's language.
  static Future<String?> scanQr({required String hint, required String denied}) =>
      _channel.invokeMethod<String>('scanQr', {'hint': hint, 'denied': denied});

  /// The location permission, which Android needs to name the Wi-Fi network
  /// (trusted networks): 'always', 'granted' (while the app is in use) or
  /// 'denied'.
  static Future<String> location() async => await _channel.invokeMethod<String>('location') ?? 'denied';

  /// Asks for it (the system's dialogs), then for "all the time"; answers
  /// the state as [location] does.
  static Future<String> requestLocation() async =>
      await _channel.invokeMethod<String>('requestLocation') ?? 'denied';

  /// Installed apps with a launcher icon, by name: (package, label).
  static Future<List<({String package, String label})>> installedApps() async {
    final raw = await _channel.invokeMethod<List<Object?>>('installedApps') ?? const [];
    return [
      for (final e in raw.whereType<Map<Object?, Object?>>())
        (package: '${e['package'] ?? ''}', label: '${e['label'] ?? ''}'),
    ];
  }
}

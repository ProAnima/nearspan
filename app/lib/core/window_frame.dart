import 'dart:io';

import 'package:flutter/services.dart';

/// The title bar of the Windows window follows the app's theme, not only the
/// system's (flutter_window.cpp, "frame" on the nearspan/tray channel).
abstract final class WindowFrame {
  static const _channel = MethodChannel('nearspan/tray');

  static Future<void> set({required bool dark}) async {
    if (!Platform.isWindows) return;
    try {
      await _channel.invokeMethod<void>('frame', {'dark': dark});
    } on MissingPluginException {
      // Tests and a runner without the call: the system's frame stays.
    } on PlatformException {
      // The same.
    }
  }
}

import 'dart:io';

import 'package:flutter/services.dart';

/// The title bar of the Windows and Linux window follows the app's theme,
/// not only the system's ("frame" on the nearspan/tray channel:
/// flutter_window.cpp, my_application.cc).
abstract final class WindowFrame {
  static const _channel = MethodChannel('nearspan/tray');

  static Future<void> set({required bool dark}) async {
    if (!Platform.isWindows && !Platform.isLinux) return;
    try {
      await _channel.invokeMethod<void>('frame', {'dark': dark});
    } on MissingPluginException {
      // Tests and a runner without the call: the system's frame stays.
    } on PlatformException {
      // The same.
    }
  }
}

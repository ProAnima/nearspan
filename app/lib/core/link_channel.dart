import 'package:flutter/services.dart';

/// Links the system opens the app with, from the runner ("nearspan/links"):
/// Android's MainActivity.kt (an intent, at a cold start or while running)
/// and Windows' flutter_window.cpp (the command line, or a second start that
/// forwards its link to the running window). The runner passes only
/// nearspan: links; the app still reads each one as untrusted
/// (EnrollLinks).
class LinkChannel {
  static const _channel = MethodChannel('nearspan/links');

  /// Calls [onLink] with the link the app was started with, if any, and with
  /// every link that arrives later.
  static Future<void> listen(void Function(String link) onLink) async {
    _channel.setMethodCallHandler((call) async {
      final link = call.arguments;
      if (call.method == 'link' && link is String) onLink(link);
    });
    try {
      // From now on the runner sends links as they come.
      final first = await _channel.invokeMethod<String>('take');
      if (first != null && first.isNotEmpty) onLink(first);
    } on MissingPluginException {
      // A runner without links (a test or development build).
    } on PlatformException {
      // Nothing to take.
    }
  }
}

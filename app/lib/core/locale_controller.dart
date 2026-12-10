import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';

/// Remembers the UI language (null = follow the system), the theme (mode and
/// palette, ProAnima Brand's `theme.mode` and `theme.palette`) and whether the
/// introduction tour is still owed, in a small file.
class LocaleController extends ChangeNotifier {
  LocaleController(this._file);

  factory LocaleController.forUser() {
    final env = Platform.environment;
    final base = env['APPDATA'] ?? env['HOME'] ?? '.';
    final sep = Platform.pathSeparator;
    return LocaleController(File('$base${sep}Nearspan${sep}ui.json'));
  }

  static const supported = ['ru', 'en', 'es', 'zh', 'ja', 'hi'];
  static const nativeNames = {
    'ru': 'Русский',
    'en': 'English',
    'es': 'Español',
    'zh': '中文',
    'ja': '日本語',
    'hi': 'हिन्दी',
  };

  final File _file;
  Locale? locale;

  /// The modes of `theme.mode`: as the system (the default), dark, light.
  static const themeModes = ['system', 'dark', 'light'];

  /// `theme.mode`.
  String themeMode = 'system';

  /// `theme.palette`: an id of Pa.palettes; the product default is Graphite.
  String palette = 'graphite';

  /// The introduction tour (ui/tour.dart) was started and neither finished
  /// nor skipped: the next start shows it again. A device set up before the
  /// tour existed has no mark and is not shown it.
  bool tourPending = false;

  /// The tour was finished or skipped once: setting the device up again does
  /// not bring it back by itself (Settings still can).
  bool tourDone = false;

  Future<void> load() async {
    try {
      final j = jsonDecode(await _file.readAsString()) as Map<String, dynamic>;
      tourPending = j['tour'] == 'pending';
      tourDone = j['tour'] == 'done';
      final code = j['locale'];
      if (code is String && supported.contains(code)) locale = Locale(code);
      final mode = j['theme.mode'];
      if (mode is String && themeModes.contains(mode)) themeMode = mode;
      final pal = j['theme.palette'];
      if (pal is String && pal.isNotEmpty) palette = pal;
    } catch (_) {
      // First start or unreadable file: follow the system language.
    }
  }

  Future<void> set(String? code) async {
    locale = code == null ? null : Locale(code);
    notifyListeners();
    await _save();
  }

  Future<void> setThemeMode(String mode) async {
    if (!themeModes.contains(mode) || mode == themeMode) return;
    themeMode = mode;
    notifyListeners();
    await _save();
  }

  Future<void> setPalette(String id) async {
    if (id == palette) return;
    palette = id;
    notifyListeners();
    await _save();
  }

  /// The tour is on screen. Nobody listens for this: the shell that shows
  /// the tour is who says it.
  Future<void> tourStarted() async {
    if (tourPending) return;
    tourPending = true;
    await _save();
  }

  /// The tour was finished or skipped.
  Future<void> tourClosed() async {
    if (!tourPending && tourDone) return;
    tourPending = false;
    tourDone = true;
    await _save();
  }

  // One write at a time: the tour started and skipped at once must not
  // leave "pending" in the file.
  Future<void> _saving = Future.value();
  Future<void> _save() => _saving = _saving.then((_) => _write());

  Future<void> _write() async {
    try {
      await _file.parent.create(recursive: true);
      await _file.writeAsString(
        jsonEncode({
          'locale': locale?.languageCode,
          'theme.mode': themeMode,
          'theme.palette': palette,
          if (tourPending) 'tour': 'pending' else if (tourDone) 'tour': 'done',
        }),
      );
    } catch (_) {
      // Not being able to remember the choice must not break the UI.
    }
  }
}

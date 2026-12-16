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

  /// The brand's language set (ProAnima Brand, `standard.languages`), in its
  /// order and with its BCP 47 codes (`l10n-codes`). Flutter names the
  /// translation files by the base language: `zh-Hans` is app_zh.arb,
  /// `pt-BR` app_pt.arb.
  static const supported = ['ru', 'en', 'de', 'fr', 'es', 'pt-BR', 'zh-Hans', 'ja', 'ko', 'hi', 'ar'];

  /// Each language named in itself (`l10n-complete`), from the brand's
  /// dist/l10n/languages.json.
  static const nativeNames = {
    'ru': 'Русский',
    'en': 'English',
    'de': 'Deutsch',
    'fr': 'Français',
    'es': 'Español',
    'pt-BR': 'Português (Brasil)',
    'zh-Hans': '简体中文',
    'ja': '日本語',
    'ko': '한국어',
    'hi': 'हिन्दी',
    'ar': 'العربية',
  };

  /// Older codes of the same language: what earlier versions stored.
  static const _aliases = {'zh': 'zh-Hans', 'pt': 'pt-BR'};

  /// The Flutter locale of a code of [supported].
  static Locale localeOf(String code) => Locale(code.split('-').first);

  final File _file;

  /// The person's choice (`language`): a code of [supported], or null to
  /// follow the system.
  String? code;

  Locale? get locale => code == null ? null : localeOf(code!);

  /// Chooses by a Flutter locale (tests, and a locale from the system).
  set locale(Locale? l) => code = l == null ? null : codeOf(l);

  /// The code of [supported] for a locale, by its base language; null for
  /// a language outside the set.
  static String? codeOf(Locale l) {
    final base = l.languageCode.split(RegExp('[-_]')).first;
    for (final c in supported) {
      if (c.split('-').first == base) return c;
    }
    return null;
  }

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

  /// `crash_reports` (ProAnima Brand `stat-crash`): what happens with a
  /// report after a crash: ask (the default), always send, never send.
  static const crashModes = ['ask', 'always', 'never'];
  String crashReports = 'ask';

  /// `tours`: guided tours open by themselves (ProAnima Brand 2.13.9). Off,
  /// the introduction is not shown after the first setup; "Show the
  /// introduction" in Settings works either way.
  bool tours = true;

  Future<void> load() async {
    try {
      final j = jsonDecode(await _file.readAsString()) as Map<String, dynamic>;
      tourPending = j['tour'] == 'pending';
      tourDone = j['tour'] == 'done';
      // `language` since 0.5; `locale` (a base language) before.
      var lang = j['language'] ?? j['locale'];
      if (lang is String) lang = _aliases[lang] ?? lang;
      if (lang is String && supported.contains(lang)) code = lang;
      if (j['tours'] == false) tours = false;
      final mode = j['theme.mode'];
      if (mode is String && themeModes.contains(mode)) themeMode = mode;
      final pal = j['theme.palette'];
      if (pal is String && pal.isNotEmpty) palette = pal;
      final crash = j['crash_reports'];
      if (crash is String && crashModes.contains(crash)) crashReports = crash;
    } catch (_) {
      // First start or unreadable file: follow the system language.
    }
  }

  Future<void> set(String? code) async {
    if (code != null && !supported.contains(code)) return;
    this.code = code;
    notifyListeners();
    await _save();
  }

  Future<void> setTours(bool on) async {
    if (on == tours) return;
    tours = on;
    notifyListeners();
    await _save();
  }

  Future<void> setThemeMode(String mode) async {
    if (!themeModes.contains(mode) || mode == themeMode) return;
    themeMode = mode;
    notifyListeners();
    await _save();
  }

  Future<void> setCrashReports(String mode) async {
    if (!crashModes.contains(mode) || mode == crashReports) return;
    crashReports = mode;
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
          'language': code ?? 'system',
          'tours': tours,
          'theme.mode': themeMode,
          'theme.palette': palette,
          'crash_reports': crashReports,
          if (tourPending) 'tour': 'pending' else if (tourDone) 'tour': 'done',
        }),
      );
    } catch (_) {
      // Not being able to remember the choice must not break the UI.
    }
  }
}

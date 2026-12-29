import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';

import 'user_dirs.dart';

/// Remembers the UI language (null = follow the system), the theme (mode and
/// palette, ProAnima Brand's `theme.mode` and `theme.palette`) and whether the
/// introduction tour is still owed, in a small file.
class LocaleController extends ChangeNotifier {
  LocaleController(this._file);

  factory LocaleController.forUser() => LocaleController(File('${userConfigDir()}${Platform.pathSeparator}ui.json'));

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

  /// The Devices page (`devices.sort`): the list by name, online first, or
  /// by system.
  static const deviceSorts = ['name', 'online', 'os'];
  String devicesSort = 'name';

  /// `devices.online_only`: the list shows only the devices online.
  bool devicesOnlineOnly = false;

  /// `devices.collapsed`: the folded sections of the device list for each
  /// folder mode ("relay", "local"): "favorites", "none" (no folder) or
  /// `folder:<name>`.
  Map<String, Set<String>> devicesCollapsed = {};

  /// `setup.handoff` (ProAnima Brand `standard.handoff`): the `written_at`
  /// of the installer's choice already taken, so it is taken once.
  int? setupHandoff;

  /// The installer's choice (rule `inst-handoff`): `setup-choice.json` next
  /// to the app, with the language when the person picked another one in the
  /// installer's window. The answer about statistics in the same file is the
  /// core's (core/service/setupchoice.go): it is one for the computer.
  /// Windows only; elsewhere there is no installer.
  static File? setupChoiceFile() {
    if (!Platform.isWindows) return null;
    return File('${File(Platform.resolvedExecutable).parent.path}${Platform.pathSeparator}setup-choice.json');
  }

  /// Takes the language of the installer's choice in [file] if it is one
  /// not taken yet: from then on the language changes only in Settings.
  /// A language outside the set is ignored, but the choice still counts as
  /// taken. Returns whether anything was taken.
  Future<bool> takeSetupChoice(File? file) async {
    if (file == null) return false;
    try {
      // A few short fields: anything larger is not the installer's.
      if (await file.length() > 4096) return false;
      final j = jsonDecode(await file.readAsString());
      if (j is! Map) return false;
      final at = j['written_at'];
      if (at is! int || at <= 0 || at == setupHandoff) return false;
      setupHandoff = at;
      var lang = j['language'];
      if (lang is String) lang = _aliases[lang] ?? lang;
      if (lang is String && supported.contains(lang)) code = lang;
      notifyListeners();
      await _save();
      return true;
    } catch (_) {
      // No choice from the installer, or not readable: nothing to take.
      return false;
    }
  }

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
      final handoff = j['setup.handoff'];
      if (handoff is int) setupHandoff = handoff;
      final sort = j['devices.sort'];
      if (sort is String && deviceSorts.contains(sort)) devicesSort = sort;
      devicesOnlineOnly = j['devices.online_only'] == true;
      final collapsed = j['devices.collapsed'];
      if (collapsed is Map) {
        devicesCollapsed = {
          for (final e in collapsed.entries)
            if (e.key is String && e.value is List) e.key as String: (e.value as List).whereType<String>().toSet(),
        };
      }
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

  /// The order of the device list. The list redraws itself: nobody else
  /// listens for this.
  Future<void> setDevicesSort(String sort) async {
    if (!deviceSorts.contains(sort) || sort == devicesSort) return;
    devicesSort = sort;
    await _save();
  }

  Future<void> setDevicesOnlineOnly(bool on) async {
    if (on == devicesOnlineOnly) return;
    devicesOnlineOnly = on;
    await _save();
  }

  /// Folds or unfolds a section of the device list in a folder [mode].
  Future<void> setDeviceSectionCollapsed(String mode, String section, bool collapsed) async {
    final set = devicesCollapsed.putIfAbsent(mode, () => <String>{});
    if (!(collapsed ? set.add(section) : set.remove(section))) return;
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

  /// The choices kept in the file, under their ProAnima Brand keys.
  Map<String, dynamic> toJson() => {
    'language': code ?? 'system',
    'tours': tours,
    'theme.mode': themeMode,
    'theme.palette': palette,
    'crash_reports': crashReports,
    'setup.handoff': ?setupHandoff,
    if (devicesSort != 'name') 'devices.sort': devicesSort,
    if (devicesOnlineOnly) 'devices.online_only': true,
    if (devicesCollapsed.values.any((s) => s.isNotEmpty))
      'devices.collapsed': {
        for (final e in devicesCollapsed.entries)
          if (e.value.isNotEmpty) e.key: e.value.toList(),
      },
    if (tourPending) 'tour': 'pending' else if (tourDone) 'tour': 'done',
  };

  /// Forgets every choice (the person deleted their data): the file goes,
  /// and the app is as on a fresh install.
  Future<void> erase() async {
    await _saving;
    code = null;
    themeMode = 'system';
    palette = 'graphite';
    tourPending = false;
    tourDone = false;
    crashReports = 'ask';
    tours = true;
    setupHandoff = null;
    devicesSort = 'name';
    devicesOnlineOnly = false;
    devicesCollapsed = {};
    try {
      await _file.delete();
    } on Object {
      // Never written, or already gone.
    }
    notifyListeners();
  }

  // One write at a time: the tour started and skipped at once must not
  // leave "pending" in the file.
  Future<void> _saving = Future.value();
  Future<void> _save() => _saving = _saving.then((_) => _write());

  Future<void> _write() async {
    try {
      await _file.parent.create(recursive: true);
      await _file.writeAsString(jsonEncode(toJson()));
    } catch (_) {
      // Not being able to remember the choice must not break the UI.
    }
  }
}

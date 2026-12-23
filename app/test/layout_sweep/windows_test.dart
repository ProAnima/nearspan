// The windows of the app (dialogs, sheets, menus and full-screen pages) in
// every language on a narrow phone, a common one and the smallest computer
// window, with the text up to 200 %: nothing may overflow. The pages behind
// them are sweep.dart's.
@Tags(['screenshots', 'sweep'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/locale_controller.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/main.dart';

import '../fixtures.dart';
import '../platforms.dart';
import '../real_fonts.dart';
import '../rule_sets_test.dart' show SetCore, setsState, work;
import '../screens_test.dart' show fakeState;
import 'sweep.dart' show sweepLanguages;

const _sizes = [(Size(320, 640), 1.0), (Size(320, 640), 2.0), (Size(390, 844), 1.3), (Size(900, 600), 2.0)];

const _sections = [
  Icons.shield_outlined,
  Icons.desktop_windows_outlined,
  Icons.alt_route_rounded,
  Icons.receipt_long_outlined,
  Icons.tune_rounded,
];

/// Groups of routes, own folders and groups of devices: every menu has all
/// its items.
AppState _full() {
  final folders = [
    {
      'name': 'Офис на Большой Конюшенной, третий этаж',
      'devices': ['home-pc'],
    },
  ];
  return fakeState()
    ..status = CoreStatus.fromJson({...statusJson(), 'route_groups': routeGroupsJson()})
    ..settings = LocalSettings.fromJson({
      ...settingsJson(),
      'route_groups': routeGroupsJson(),
      'folder_source': 'local',
      'folders': folders,
      'device_groups': ['Серверы и хранилища на третьем', 'Семья'],
    })
    ..mesh = MeshInfo.fromJson({...meshJson(), 'folder_source': 'local', 'folders': folders})
    ..settingsLoaded = true;
}

/// A window: the section it opens from and the taps that open it. A tap
/// names where to look, in order: on a phone or with a large font some
/// buttons are items of a menu.
class _Window {
  const _Window(this.name, this.section, this.taps, {this.state = _full, this.phoneOnly = false});
  final String name;
  final int section;
  final List<List<Finder>> Function(AppLocalizations l) taps;
  final AppState Function() state;
  final bool phoneOnly;
}

Finder _key(String key) => find.byKey(Key(key));
Finder _icon(IconData icon) => find.byIcon(icon);

final _windows = [
  _Window(
    'routes actions',
    0,
    (_) => [
      [_key('routes-actions')],
    ],
  ),
  _Window(
    'route groups',
    0,
    (_) => [
      [_key('routes-actions')],
      [_key('groups-edit')],
    ],
  ),
  _Window(
    'route menu',
    0,
    (_) => [
      [_icon(Icons.more_vert_rounded)],
    ],
  ),
  _Window(
    'what a route is for',
    4,
    (_) => [
      [_icon(Icons.settings_outlined), _key('route-row-menu')],
    ],
  ),
  _Window(
    'add a proxy',
    4,
    (l) => [
      [find.text(l.proxyAdd)],
    ],
  ),
  _Window(
    'technical log',
    4,
    (_) => [
      [_key('settings-debug-log')],
    ],
  ),
  _Window(
    'feedback',
    4,
    (_) => [
      [_key('about-feedback')],
    ],
  ),
  _Window(
    'erase data',
    4,
    (_) => [
      [_key('data-erase')],
    ],
  ),
  _Window(
    'leave the relay',
    4,
    (l) => [
      [find.text(l.leaveRelay)],
    ],
  ),
  _Window(
    'trusted network',
    4,
    (l) => [
      [find.text(l.trustedAddByName)],
    ],
  ),
  _Window(
    'language',
    4,
    (_) => [
      [_key('settings-language')],
    ],
    phoneOnly: true,
  ),
  _Window(
    'device menu',
    1,
    (_) => [
      [_key('device-menu-home-pc')],
    ],
  ),
  _Window(
    'device name',
    1,
    (_) => [
      [_key('device-menu-home-pc')],
      [_key('menu-edit')],
    ],
  ),
  _Window(
    'device groups',
    1,
    (_) => [
      [_key('device-menu-home-pc')],
      [_key('menu-groups')],
    ],
  ),
  _Window(
    'device folder',
    1,
    (_) => [
      [_key('device-menu-home-pc')],
      [_key('menu-move')],
    ],
  ),
  _Window(
    'all groups',
    1,
    (_) => [
      [_key('groups-manage')],
    ],
  ),
  _Window(
    'new folder',
    1,
    (l) => [
      [find.text(l.folderNew)],
    ],
  ),
  _Window(
    'add device',
    1,
    (l) => [
      [find.text(l.addDevice)],
    ],
  ),
  _Window(
    'turn off remote access',
    1,
    (_) => [
      [_key('rdp-turn-off')],
    ],
  ),
  _Window(
    'new rule set',
    2,
    (_) => [
      [_key('set-new')],
    ],
  ),
  _Window(
    'rule set',
    2,
    (_) => [
      [_icon(Icons.edit_outlined)],
    ],
    state: () => setsState(SetCore(own: [work])),
  ),
  _Window(
    'delete a rule set',
    2,
    (_) => [
      [_icon(Icons.delete_outline_rounded)],
    ],
    state: () => setsState(SetCore(own: [work])),
  ),
];

void main() {
  setUpAll(loadRealFonts);

  for (final lang in sweepLanguages) {
    for (final (size, scale) in _sizes) {
      testWidgets('windows fit: $lang ${size.width.toInt()}px at ${(scale * 100).round()} %', (tester) async {
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        final l = await AppLocalizations.delegate.load(Locale(lang));
        final problems = <String>{};
        var where = '';
        final previous = FlutterError.onError;
        FlutterError.onError = (details) {
          final text = details.exceptionAsString();
          if (!text.contains('overflowed')) return previous?.call(details);
          final source = RegExp(r'lib/ui/\w+\.dart:\d+').firstMatch('$details')?.group(0) ?? '?';
          final by = RegExp(r'overflowed by ([\d.]+) pixels on the (\w+)').firstMatch(text);
          problems.add('$where: $source +${by?.group(1)}px ${by?.group(2)}');
        };
        addTearDown(() => FlutterError.onError = previous);

        Future<void> settle() async {
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pump(const Duration(milliseconds: 400));
        }

        for (final window in _windows) {
          if (window.phoneOnly && size.width >= 600) continue;
          where = window.name;
          // The page is opened at its full height, so whatever opens the
          // window is on screen; the window then gets the real one.
          tester.view.physicalSize = Size(size.width, 16000);
          final locale = LocaleController(File('${Directory.systemTemp.path}/pa-windows-$lang.json'))
            ..locale = Locale(lang);
          await tester.pumpWidget(
            KeyedSubtree(
              key: UniqueKey(),
              child: NearspanApp(state: window.state(), locale: locale),
            ),
          );
          await settle();
          if (window.section > 0) {
            final icon = find.byIcon(_sections[window.section]);
            await tester.tap(size.width >= 900 ? icon.first : icon.last);
            await settle();
          }
          for (final places in window.taps(l)) {
            final target = places.where((f) => f.evaluate().isNotEmpty).firstOrNull;
            if (target == null) {
              problems.add('$where: nothing opens it');
              break;
            }
            await tester.ensureVisible(target.first);
            await tester.pump();
            await tester.tap(target.first);
            await settle();
          }
          tester.view.physicalSize = size;
          await settle();
          if (!tester.state<NavigatorState>(find.byType(Navigator).first).canPop()) {
            problems.add('$where: it did not open');
          }
        }
        expect(problems, isEmpty);
      }, variant: variantAt(size.width));
    }
  }
}

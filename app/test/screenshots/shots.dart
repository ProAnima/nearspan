// Renders every main screen with the real Windows fonts into PNG files for a
// visual review (spike C11). Not a regression test: it always writes the
// files and never compares them (they show the time of day), so a plain
// `flutter test` passes whatever the pictures were before. The three sets of
// pictures are three test files in this folder, run side by side. Run
// explicitly:
//
//   flutter test --tags screenshots test/screenshots
//
// Output: build/screenshots/<screen>_<lang>_<width>.png, and the folders
// states/ and themes/ there.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/locale_controller.dart';
import 'package:nearspan/main.dart';
import 'package:nearspan/theme/tokens.dart';

import 'package:nearspan/core/models.dart';

import '../fixtures.dart';
import '../platforms.dart';
import '../real_fonts.dart';
import '../rule_sets_test.dart' show SetCore, setsState, work;
import '../screens_test.dart' show fakeState;

const _screens = [
  (Icons.shield_outlined, 'home'),
  (Icons.desktop_windows_outlined, 'devices'),
  (Icons.alt_route_rounded, 'exceptions'),
  (Icons.receipt_long_outlined, 'activity'),
  (Icons.tune_rounded, 'settings'),
];

/// What every file of the screenshots does first.
void setUpShots() {
  // Always (re)write the pictures; see the note at the top.
  autoUpdateGoldenFiles = true;
  setUpAll(loadRealFonts);
}

/// Every main screen in every language, on a computer and a phone.
void screensShots() {
  for (final lang in ['ru', 'en', 'de', 'fr', 'es', 'pt', 'zh', 'ja', 'ko', 'hi', 'ar']) {
    for (final size in [const Size(1280, 800), const Size(390, 844)]) {
      testWidgets('screenshots $lang ${size.width.toInt()}', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final locale = LocaleController(File('${Directory.systemTemp.path}/pa-shot.json'))
          ..locale = Locale(lang)
          ..themeMode = 'dark';
        await tester.pumpWidget(NearspanApp(state: fakeState(), locale: locale));
        await tester.pump(const Duration(milliseconds: 500));
        for (final (icon, name) in _screens) {
          // Settings is long: a tall canvas shows every card at once.
          if (name == 'settings') tester.view.physicalSize = Size(size.width, 1900);
          final target = size.width >= 900 ? find.byIcon(icon).first : find.byIcon(icon).last;
          await tester.tap(target);
          await tester.pump(); // the tap's frame starts the transition
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pump();
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('../../build/screenshots/${name}_${lang}_${size.width.toInt()}.png'),
          );
        }
      }, variant: variantAt(size.width));
    }
  }
}


/// The states around the relay: first start (each way in), the introduction
/// tour, only a private network, devices in folders, and rule sets (none,
/// own beside the relay's, the editor); Russian and English, desktop and two
/// phone widths. Output: `build/screenshots/states/<state>_<lang>_<width>.png`.
void statesShots() {
  for (final lang in ['ru', 'en']) {
    for (final size in [const Size(1280, 800), const Size(390, 844), const Size(360, 740)]) {
      final w = size.width.toInt();
      Future<void> shot(WidgetTester tester, String name) => expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('../../build/screenshots/states/${name}_${lang}_$w.png'),
      );
      Future<void> settle(WidgetTester tester) async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump();
      }

      Future<LocaleController> start(WidgetTester tester, AppState Function() make, {bool tour = false}) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final locale = LocaleController(File('${Directory.systemTemp.path}/pa-shot-states.json'))
          ..locale = Locale(lang)
          ..themeMode = 'dark'
          ..tourPending = tour;
        await tester.pumpWidget(NearspanApp(state: make(), locale: locale));
        await tester.runAsync(
          () => precacheImage(const AssetImage('assets/brand/mark.png'), tester.element(find.byType(MaterialApp))),
        );
        await tester.pump(const Duration(milliseconds: 500));
        return locale;
      }

      testWidgets('states onboarding $lang $w', (tester) async {
        await start(tester, () => fakeState(enrolled: false));
        await tester.tap(find.byType(FilledButton).first);
        await settle(tester);
        await shot(tester, 'onboarding_choose');
        for (final (i, name) in [(1, 'onboarding_server'), (2, 'onboarding_network')]) {
          await tester.tap(find.byIcon(Icons.chevron_right_rounded).at(i));
          await settle(tester);
          await shot(tester, name);
          await tester.tap(find.byType(OutlinedButton).last);
          await settle(tester);
        }
      }, variant: variantAt(w));

      // What only a restart of the computer cures.
      testWidgets('states restart $lang $w', (tester) async {
        final stuck = {...statusJson(connected: false, wanted: true), 'adapter_stuck': true, 'blocking': true};
        final dead = {...statusJson(mode: 'primary'), 'not_recovering': true, 'dns_error': 'timeout'};
        for (final (name, status) in [('stuck', stuck), ('not_recovering', dead)]) {
          await start(tester, () => fakeState()..status = CoreStatus.fromJson(status));
          await settle(tester);
          await shot(tester, 'restart_$name');
          await tester.pumpWidget(const SizedBox());
        }
        await start(
          tester,
          () => fakeState()
            ..error = 'core-not-running'
            ..restartNeeded = true,
        );
        await settle(tester);
        await shot(tester, 'restart_update');
      }, variant: variantAt(w));

      // The statistics question, last step of the first start.
      testWidgets('states consent $lang $w', (tester) async {
        await start(
          tester,
          () => fakeState()
            ..settings = LocalSettings.fromJson({...settingsJson(), 'statistics.asked': ''})
            ..settingsLoaded = true,
        );
        await settle(tester);
        await shot(tester, 'consent');
      }, variant: variantAt(w));

      // The install's number in Privacy, the previous one in its place after
      // the statistics went off, and the question about deleting the data.
      testWidgets('states install number $lang $w', (tester) async {
        final off = {
          ...settingsJson(),
          'statistics.enabled': false,
          'previous_install_ids': ['0b9d5a11-7c42-4e0f-8d36-52f1c7a9e604'],
        };
        Future<void> privacy(Map<String, dynamic> settings, String key, String name) async {
          await tester.pumpWidget(const SizedBox());
          await start(tester, () => fakeState()..settings = LocalSettings.fromJson(settings));
          final icon = find.byIcon(Icons.tune_rounded);
          await tester.tap(w >= 900 ? icon.first : icon.last);
          await settle(tester);
          await tester.ensureVisible(find.byKey(Key(key)));
          await settle(tester);
          await shot(tester, name);
        }

        await privacy(settingsJson(), 'install-id', 'install_number');
        await privacy(off, 'previous-install-id', 'install_number_previous');
        await tester.ensureVisible(find.byKey(const Key('data-erase')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('data-erase')));
        await settle(tester);
        await shot(tester, 'install_number_erase');
      }, variant: variantAt(w));

      // The introduction tour: the welcome, the button, the routes, each
      // section and the end.
      testWidgets('states tour $lang $w', (tester) async {
        await start(tester, fakeState, tour: true);
        await settle(tester);
        for (final name in [
          'tour_welcome',
          'tour_connect',
          'tour_routes',
          'tour_devices',
          'tour_exceptions',
          'tour_activity',
          'tour_settings',
          'tour_done',
        ]) {
          await settle(tester);
          // The light glides to its place.
          await tester.pump(const Duration(milliseconds: 600));
          await shot(tester, name);
          await tester.tap(find.byKey(const Key('tour-next')));
        }
        await settle(tester);
      }, variant: variantAt(w));

      testWidgets('states share $lang $w', (tester) async {
        await start(tester, fakeState);
        final settings = find.byIcon(Icons.tune_rounded);
        await tester.tap(size.width >= 900 ? settings.first : settings.last);
        await settle(tester);
        // Sharing is an icon of the row on a computer, an item of the row's
        // menu on a phone.
        final share = find.byIcon(Icons.qr_code_2_rounded);
        final menus = find.byKey(const Key('route-row-menu'));
        final viaMenu = share.evaluate().isEmpty;
        final buttons = viaMenu ? menus : share;
        for (final (button, name) in [(buttons.first, 'share_route'), (buttons.last, 'share_subscription')]) {
          await tester.ensureVisible(button);
          await tester.pump();
          await tester.tap(button);
          await settle(tester);
          if (viaMenu) {
            await tester.tap(find.byIcon(Icons.qr_code_2_rounded).last);
            await settle(tester);
          }
          await shot(tester, name);
          // On a short screen the dialog scrolls: the button may be below.
          await tester.ensureVisible(find.byKey(const Key('share-close')));
          await tester.pump();
          await tester.tap(find.byKey(const Key('share-close')));
          await settle(tester);
        }
      }, variant: variantAt(w));

      testWidgets('states network only $lang $w', (tester) async {
        await start(tester, () {
          final s = fakeState(enrolled: false);
          s.status = CoreStatus.fromJson({
            ...statusJson(enrolled: false, connected: false),
            'can_connect': false,
            'network': 'tailscale',
            'routes': [],
          });
          s.enrollment = const EnrollmentInfo.none();
          s.mesh = MeshInfo.fromJson({...meshJson(), 'network': 'tailscale', 'name': 'user@example.com'});
          return s;
        });
        await shot(tester, 'home_network_only');
      }, variant: variantAt(w));

      testWidgets('states folders $lang $w', (tester) async {
        await start(tester, () {
          final s = fakeState();
          s.mesh = MeshInfo.fromJson({
            ...meshJson(),
            'folders': [
              {'name': 'Офис / Office', 'devices': ['home-pc']},
              {'name': 'Дом / Home', 'devices': []},
            ],
            'folder_source': 'local',
            'relay_folders': true,
          });
          return s;
        });
        final target = size.width >= 900
            ? find.byIcon(Icons.desktop_windows_outlined).first
            : find.byIcon(Icons.desktop_windows_outlined).last;
        await tester.tap(target);
        await settle(tester);
        tester.view.physicalSize = Size(size.width, size.width >= 900 ? 1100 : 1750);
        await settle(tester);
        await shot(tester, 'devices_folders');
      }, variant: variantAt(w));

      Future<void> openSets(WidgetTester tester) async {
        final target = size.width >= 900
            ? find.byIcon(Icons.alt_route_rounded).first
            : find.byIcon(Icons.alt_route_rounded).last;
        await tester.tap(target);
        await settle(tester);
        // A tall canvas: the sets come after the screen's other cards.
        tester.view.physicalSize = Size(size.width, size.width >= 900 ? 1300 : 2100);
        await settle(tester);
      }

      testWidgets('states rule sets $lang $w', (tester) async {
        await start(tester, () => setsState(SetCore(relay: false)));
        await openSets(tester);
        await shot(tester, 'sets_empty');
      }, variant: variantAt(w));

      testWidgets('states rule sets list $lang $w', (tester) async {
        await start(tester, () => setsState(SetCore(own: [work])));
        await openSets(tester);
        await shot(tester, 'sets_list');
        // The sets come after the rules: open the editor on the tall canvas,
        // where the card is built, then go back to the screen's own size.
        final edit = find.byTooltip(lang == 'ru' ? 'Изменить набор' : 'Edit set');
        await tester.ensureVisible(edit.first);
        await tester.pump();
        await tester.tap(edit.first);
        await settle(tester);
        tester.view.physicalSize = size;
        await settle(tester);
        await tester.enterText(
          find.byKey(const Key('set-entries')),
          'example.com\nexample.org\nnot a domain\n192.0.2.0/24\ncom.example.bank\nExample.exe',
        );
        await settle(tester);
        await shot(tester, 'sets_editor');
      }, variant: variantAt(w));
    }
  }
}

/// Every palette Nearspan offers (Pa.palettes) in both modes, in Russian, on a computer and a phone; the
/// default palette in English too (the pictures of the README).
/// Output: `build/screenshots/themes/<screen>_<palette>-<mode>_<width>.png`,
/// `..._<width>_en.png` in English.
void themesShots() {
  for (final (palette, lang) in [for (final p in Pa.palettes) (p, 'ru'), ('graphite', 'en')]) {
    final suffix = lang == 'ru' ? '' : '_$lang';
    for (final mode in ['dark', 'light']) {
      for (final size in [const Size(1280, 800), const Size(390, 844)]) {
        final w = size.width.toInt();
        testWidgets('themes $palette $mode $w$suffix', (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final locale = LocaleController(File('${Directory.systemTemp.path}/pa-shot-themes.json'))
            ..locale = Locale(lang)
            ..themeMode = mode
            ..palette = palette;
          await tester.pumpWidget(NearspanApp(state: fakeState(), locale: locale));
          // The brand mark is a picture: loaded before the first shot.
          await tester.runAsync(
            () => precacheImage(const AssetImage('assets/brand/mark.png'), tester.element(find.byType(MaterialApp))),
          );
          await tester.pump(const Duration(milliseconds: 500));
          for (final (icon, name) in _screens) {
            if (name == 'settings') tester.view.physicalSize = Size(size.width, 1900);
            final target = size.width >= 900 ? find.byIcon(icon).first : find.byIcon(icon).last;
            await tester.tap(target);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
            await tester.pump();
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile('../../build/screenshots/themes/${name}_$palette-${mode}_$w$suffix.png'),
            );
          }
          // The program's own licence, as the reader shows it. Read afresh:
          // the text cached by an earlier test never arrives in this one,
          // which would show the reader's spinner.
          rootBundle.clear();
          tester.view.physicalSize = size;
          await tester.pump();
          final own = find.text(lang == 'ru' ? 'Лицензия' : 'Licence');
          await tester.scrollUntilVisible(own, 300, scrollable: find.byType(Scrollable).first);
          await tester.pump();
          await tester.tap(own);
          for (var i = 0; i < 50 && find.text('Preamble').evaluate().isEmpty; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
            await tester.pump(const Duration(milliseconds: 400));
          }
          expect(find.text('Preamble'), findsWidgets, reason: 'the licence is on screen, not the spinner');
          await expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('../../build/screenshots/themes/licence_$palette-${mode}_$w$suffix.png'),
          );
        }, variant: variantAt(w));
      }
    }
  }
}

/// The device manager with invented devices: own folders, Favourites, own
/// names, notes and groups, and two devices selected with the bar at the
/// bottom; Russian and English, dark and light, on a computer and a phone.
/// Output: `build/screenshots/devices/<state>_<lang>-<mode>_<width>.png`.
void devicesShots() {
  AppState demo(String lang) {
    final ru = lang == 'ru';
    final s = fakeState();
    final devices = [
      {
        'name': 'work-pc',
        'dns_name': 'work-pc.pa.internal',
        'os': 'windows',
        'ips': ['100.64.0.3'],
        'online': true,
        'self': true,
      },
      for (final (name, os, ip, online) in [
        ('home-pc', 'windows', '100.64.0.4', true),
        ('office-pc', 'windows', '100.64.0.9', true),
        ('reception', 'windows', '100.64.0.10', false),
        ('nas', 'linux', '100.64.0.7', true),
        ('backup-01', 'linux', '100.64.0.12', false),
        ('phone', 'android', '100.64.0.1', true),
      ])
        {'name': name, 'dns_name': '$name.pa.internal', 'os': os, 'ips': [ip], 'online': online, 'self': false},
    ];
    final office = ru ? 'Офис' : 'Office';
    final home = ru ? 'Дом' : 'Home';
    final servers = ru ? 'Серверы' : 'Servers';
    final family = ru ? 'Семья' : 'Family';
    final folders = [
      {
        'name': office,
        'devices': ['office-pc', 'reception', 'nas', 'backup-01'],
      },
      {
        'name': home,
        'devices': ['home-pc'],
      },
    ];
    s.settings = LocalSettings.fromJson({
      ...settingsJson(),
      'folder_source': 'local',
      'folders': folders,
      'device_groups': [servers, family],
      'device_marks': {
        'office-pc': {
          'label': ru ? 'Бухгалтерия' : 'Accounting',
          'note': ru ? 'У окна, второй этаж' : 'By the window, first floor',
          'favorite': true,
        },
        'nas': {
          'favorite': true,
          'groups': [servers],
        },
        'backup-01': {
          'groups': [servers],
        },
        'home-pc': {
          'groups': [family],
        },
        'phone': {
          'label': ru ? 'Телефон Анны' : "Anna's phone",
          'groups': [family],
        },
      },
    });
    s.settingsLoaded = true;
    s.mesh = MeshInfo.fromJson({
      ...meshJson(),
      'devices': devices,
      'folders': folders,
      'folder_source': 'local',
      'relay_folders': true,
    });
    s.paths
      ..clear()
      ..['100.64.0.9'] = PathInfo.fromJson({'latency_ms': 8, 'direct': true})
      ..['100.64.0.7'] = PathInfo.fromJson({'latency_ms': 41, 'direct': false, 'relay': 'derp:fra'});
    return s;
  }

  for (final lang in ['ru', 'en']) {
    for (final mode in ['dark', 'light']) {
      for (final size in [const Size(1280, 1080), const Size(390, 844)]) {
        final w = size.width.toInt();
        final desktop = size.width >= 900;
        testWidgets('devices $lang $mode $w', (tester) async {
          // The selection bar floats on a shadow: drawn as it is, not as
          // the outline tests draw instead.
          debugDisableShadows = false;
          addTearDown(() => debugDisableShadows = true);
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final locale = LocaleController(File('${Directory.systemTemp.path}/pa-shot-devices.json'))
            ..locale = Locale(lang)
            ..themeMode = mode;
          final state = demo(lang);
          await tester.pumpWidget(NearspanApp(state: state, locale: locale));
          await tester.runAsync(
            () => precacheImage(const AssetImage('assets/brand/mark.png'), tester.element(find.byType(MaterialApp))),
          );
          await tester.pump(const Duration(milliseconds: 500));
          final icons = find.byIcon(Icons.desktop_windows_outlined);
          await tester.tap(desktop ? icons.first : icons.last);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pump();
          // The list from its toolbar: this PC's card is above it.
          final search = find.byKey(const Key('devices-search'));
          await tester.scrollUntilVisible(search, 200, scrollable: find.byType(Scrollable).last);
          if (desktop) {
            await tester.drag(find.byType(Scrollable).last, const Offset(0, 180));
          } else {
            Scrollable.ensureVisible(tester.element(search), alignment: 0.02);
          }
          await tester.pumpAndSettle();
          Future<void> shot(String name) => expectLater(
            find.byType(MaterialApp),
            matchesGoldenFile('../../build/screenshots/devices/${name}_$lang-${mode}_$w.png'),
          );
          await shot('devices');

          // Two devices selected: the bar at the bottom acts on both.
          Future<void> pick(String name) async {
            final row = find.byKey(ValueKey('device-$name'));
            await tester.ensureVisible(row);
            await tester.pumpAndSettle();
            if (desktop) {
              await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
              await tester.tap(row, warnIfMissed: false);
              await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
            } else if (find.byKey(const Key('bulk-bar')).evaluate().isEmpty) {
              await tester.longPress(row, warnIfMissed: false);
            } else {
              await tester.tap(row, warnIfMissed: false);
            }
            await tester.pumpAndSettle();
          }

          await pick('reception');
          await pick('backup-01');
          await shot('devices_selected');
        }, variant: variantAt(w));
      }
    }
  }
}

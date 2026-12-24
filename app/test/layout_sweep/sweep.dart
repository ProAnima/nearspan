// The layout sweep: walks every screen and state at many window widths,
// text scales and in every language, with the real Windows fonts, and fails
// on any overflow (requirement T3: "font scaling up to 200 % without
// clipping"; T6: "no clipped text anywhere"). Each language is a test file
// of its own in this folder, so `flutter test` runs them side by side. Needs
// the Windows fonts and takes minutes (far longer on a CI runner), so CI
// leaves it out; run it before a release:
//
//   flutter test test/layout_sweep

import 'dart:io';

import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/link_offer.dart';
import 'package:nearspan/core/locale_controller.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/main.dart';
import 'package:nearspan/ui/qr_scan.dart';

import '../fixtures.dart';
import '../platforms.dart';
import '../real_fonts.dart';
import '../screens_test.dart' show fakeState;

/// The languages of the app; each has its file here (`<code>_test.dart`).
const sweepLanguages = ['ru', 'en', 'de', 'fr', 'es', 'pt', 'zh', 'ja', 'ko', 'hi', 'ar'];

/// Phones from the narrowest still sold to a large one, the points where
/// the layout changes (600, 720, 900) and their neighbours, the smallest
/// window the app allows, a laptop and the default window.
const _widths = [320.0, 360.0, 412.0, 599.0, 600.0, 719.0, 899.0, 900.0, 1040.0, 1264.0];
const _scales = [1.0, 1.3, 2.0];

const _icons = [
  Icons.shield_outlined,
  Icons.desktop_windows_outlined,
  Icons.alt_route_rounded,
  Icons.receipt_long_outlined,
  Icons.tune_rounded,
];

/// A state with everything long: names, routes, errors, many rows.
AppState _crowded() {
  final s = fakeState();
  final status = statusJson();
  status['routes'] = <dynamic>[...(status['routes'] as List), {
    'id': 's-1',
    'label': 'Очень длинное название собственного маршрута из подписки · Франкфурт-на-Майне #12',
    'custom': true,
    'protocol': 'amneziawg',
    'source': 'https://sub.example.net/s/abc',
  }, {
    'id': 'u-b0',
    'label': 'Маршрут из старого конфига, который ядро не может собрать',
    'custom': true,
    'protocol': 'tuic',
    'error': 'sing-box does not accept the route: initialize outbound[0]: invalid uuid: uuid: incorrect UUID length',
  }];
  status['last_error'] =
      'engine: start: start inbound/tun[tun-in]: configure tun interface: The system cannot find the file specified.';
  status['kill_switch_error'] = 'FwpmFilterAdd0: The specified group does not exist (0x80320006)';
  status['rule_sets'] = <dynamic>[{
    // An own set: edit and delete instead of "copy", a route picker.
    'id': 'own.long-0a1b2c',
    'label': 'Мой набор сайтов для работы, учёбы и всего остального, что идёт через VPN',
    'action': 'proxy',
    'count': 4999,
    'enabled': true,
    'source': 'own',
  }, ...(status['rule_sets'] as List), {
    'id': 'partner-portals',
    'label': 'Порталы партнёров, общие документы и внутренние сервисы офиса',
    'action': 'direct',
    'count': 1234,
    'enabled': true,
  }];
  s.status = CoreStatus.fromJson(status);
  final settings = settingsJson();
  settings['rules'] = <dynamic>[...(settings['rules'] as List), 
    {'kind': 'domain', 'value': 'a-very-long-subdomain.of-some.really-long-domain-name.example.co.uk', 'action': 'proxy'},
    {'kind': 'ip', 'value': '2001:0db8:85a3:0000:0000:8a2e:0370:7334/64', 'action': 'block'},
    {'kind': 'app', 'value': 'com.example.android.application.with.a.long.package.name', 'action': 'direct'},];
  settings['subscriptions'] = <dynamic>[...(settings['subscriptions'] as List), {
    // Traffic and an end near: the bar and the warning line.
    'url': 'https://another-long-provider-name.example.com/api/v1/client/subscribe?token=0123456789',
    'updated_at': 1795000000,
    'upload': 123456789012,
    'download': 987654321098,
    'total': 1099511627776,
    'expire': DateTime.now().add(const Duration(days: 2)).millisecondsSinceEpoch ~/ 1000,
  }, {
    'url': 'https://a-very-long-subscription-host-name.example-provider.net/sub/0123456789abcdef',
    'error': 'Get "https://a-very-long-subscription-host-name.example-provider.net/sub": context deadline exceeded',
  }];
  settings['folders'] = [
    {'name': 'Офис на Большой Конюшенной, третий этаж', 'devices': ['home-pc']},
    {'name': 'Дом', 'devices': <String>[]},
  ];
  settings['folder_source'] = 'local';
  // Own names, notes and groups as long as they may be.
  settings['device_groups'] = ['Серверы и хранилища на третьем', 'Семья', 'Бухгалтерия и приёмная'];
  settings['device_marks'] = {
    'home-pc': {
      'label': 'Компьютер в бухгалтерии у окна, второй этаж',
      'note': 'Пароль от учётной записи у Анны; по пятницам после шести вечера выключен, звонить заранее',
      'favorite': true,
      'groups': ['Серверы и хранилища на третьем', 'Семья', 'Бухгалтерия и приёмная'],
    },
    'macbook': {'favorite': true, 'groups': ['Семья']},
  };
  settings['trusted_wifi'] = ['Home', 'Офис на третьем этаже 5G', 'Очень длинное имя сети Wi-Fi 32б'];
  s.settings = LocalSettings.fromJson(settings);
  // The device is on a network that is not on the list, and the name of
  // another could not be read once.
  s.status = CoreStatus.fromJson({
    ...status,
    'wifi': 'Кафе у дома, гостевая сеть 2.4',
    'wifi_error': 'WlanQueryInterface: Access is denied.',
  });
  final mesh = meshJson();
  mesh['devices'] = <dynamic>[...(mesh['devices'] as List), 
    {
      'name': 'desktop-with-a-very-long-computer-name-0123456789',
      'dns_name': 'desktop-with-a-very-long-computer-name-0123456789.pa.internal',
      'os': 'windows',
      'ips': ['100.64.0.123', 'fd7a:115c:a1e0::7b'],
      'online': true,
      'self': false,
    },
    {'name': 'macbook', 'dns_name': 'macbook.pa.internal', 'os': 'macOS', 'ips': ['100.64.0.9'], 'online': true, 'self': false},];
  mesh['folders'] = settings['folders'];
  mesh['folder_source'] = 'local';
  mesh['relay_folders'] = true;
  mesh['name'] = 'a-long-tailnet-name.example.ts.net';
  s.mesh = MeshInfo.fromJson(mesh);
  s.paths['100.64.0.123'] = PathInfo.fromJson({'latency_ms': 148.2, 'direct': false, 'relay': 'derp:frankfurt'});
  s.paths['100.64.0.9'] = PathInfo.fromJson({'error': 'no reply: context deadline exceeded'});
  final conns = <Map<String, dynamic>>[...connectionsJson()];
  conns.addAll(<Map<String, dynamic>>[
    {
      'id': 4,
      'start': DateTime.now().toUtc().toIso8601String(),
      'end': DateTime.now().toUtc().toIso8601String(),
      'app': 'com.example.android.application.with.a.long.package.name',
      'dest': 'a-very-long-subdomain.of-some.really-long-domain-name.example.co.uk',
      'network': 'tcp',
      'path': 's-1',
      'rule': 'domain_suffix=[a-very-long-subdomain.of-some.really-long-domain-name.example.co.uk] => route(proxy)',
      'up': 123456789012,
      'down': 987654321098,
    },
    {
      'id': 5,
      'start': DateTime.now().toUtc().toIso8601String(),
      'end': '0001-01-01T00:00:00Z',
      'app': '',
      'dest': '2001:db8:85a3::8a2e:370:7334',
      'network': 'udp',
      'path': 'direct',
      'rule': '',
      'up': 0,
      'down': 0,
    },
  ]);
  s.connections = conns.map(TrafficRecord.fromJson).toList();
  s.update = UpdateInfo.fromJson({
    'current': '0.1.11',
    'state': 'ready',
    'latest': '0.1.12',
    'enabled': true,
    'notes': 'Исправления и улучшения.\nБыстрее переключение на резерв.\nВёрстка на узких экранах.',
  });
  return s;
}

AppState _withStatus(Map<String, dynamic> patch, {bool enrolled = true}) {
  final s = fakeState(enrolled: enrolled);
  s.status = CoreStatus.fromJson({...statusJson(enrolled: enrolled), ...patch});
  return s;
}

/// Routes in groups, by country and by hand.
AppState _grouped([Map<String, dynamic> patch = const {}]) =>
    _withStatus({'route_groups': routeGroupsJson(), ...patch})
      ..settings = LocalSettings.fromJson({...settingsJson(), 'route_groups': routeGroupsJson()});

/// Home in each connection state (the status card is what changes).
final _homeStates = <String, AppState Function()>{
  'off': () => _withStatus({'connected': false}),
  'off, private network on': () => _withStatus({'connected': false, 'mesh_only': true}),
  'starting': () => _withStatus({'connected': false, 'wanted': true, 'starting': true}),
  'retrying': () => _withStatus({
    'connected': false,
    'wanted': true,
    'next_retry_at': DateTime.now().toUtc().add(const Duration(seconds: 25)).toIso8601String(),
    'last_error': 'engine: start: configure tun interface: The system cannot find the file specified.',
  }),
  'blocking': () => _withStatus({
    'connected': false,
    'wanted': true,
    'blocking': true,
    'next_retry_at': DateTime.now().toUtc().add(const Duration(seconds: 25)).toIso8601String(),
  }),
  // The relay revoked this device and nothing else is left: the kill switch
  // holds the internet until the user turns the VPN off.
  'adapter stuck': () => _withStatus({'connected': false, 'wanted': true, 'blocking': true, 'adapter_stuck': true}),
  'not recovering': () => _withStatus({'not_recovering': true}),
  'update needs a restart': () => _withStatus({})
    ..error = 'core-not-running'
    ..restartNeeded = true,
  'held after revoke': () => _withStatus({'connected': false, 'wanted': true, 'blocking': true, 'can_connect': false}),
  'primary': () => fakeState(mode: 'primary'),
  'pinned': () => fakeState(mode: 'pinned'),
  'pinned route down': () {
    final failover = statusJson(mode: 'pinned')['failover'] as Map<String, dynamic>;
    return _withStatus({
      'failover': {
        ...failover,
        'routes': [
          for (final r in failover['routes'] as List) {...r as Map<String, dynamic>, if (r['active'] == true) 'health': 'down'},
        ],
      },
    });
  },
  'groups of routes': () => _grouped(),
  'the chosen group is down': () => _grouped({'selected_group': (routeGroupsJson().first as Map)['id']}),
  'could not start': () => _withStatus({
    'connected': false,
    'last_error': 'engine: start: configure tun interface: The system cannot find the file specified.',
  }),
  'reconnecting': () => fakeState(mode: 'reconnecting'),
  'fail open': () {
    final s = fakeState(mode: 'reconnecting');
    s.status = CoreStatus.fromJson({...statusJson(mode: 'reconnecting'), 'fail_open': true});
    return s;
  },
  'revoked': () => fakeState()..enrollment = EnrollmentInfo.fromJson({'device_id': 'dev_0123456789abcdef', 'revoked': true}),
  'core not running': () => fakeState()..error = 'core-not-running',
  'off on a trusted network': () => _withStatus({
    'connected': false,
    'trusted_network': 'Очень длинное имя сети Wi-Fi 32б',
    'wifi': 'Очень длинное имя сети Wi-Fi 32б',
  }),
  'everything direct': () => _withStatus({'mode': 'direct'}),
  'speed tested': () => fakeState(mode: 'primary')
    ..status = CoreStatus.fromJson(statusJson(mode: 'primary', connected: false))
    ..sortBySpeed = true
    ..speeds = {
      for (final j in [
        {'id': 'vless-main', 'latency_ms': 1234, 'method': 'request'},
        {'id': 'vless-ingress', 'error': 'context deadline exceeded', 'method': 'request'},
        {'id': 'hy2-main', 'error': 'measured with the VPN on', 'method': 'tcp'},
        {'id': 'trojan-main', 'latency_ms': 48, 'method': 'request'},
      ])
        j['id'] as String: RouteSpeed.fromJson(j),
    },
  'speed test failed': () => fakeState()..speedError = 'core-timeout',
  'clipboard offers a subscription': () => fakeState()
    ..clipboardOffer = (
      kind: OfferKind.subscription,
      text: 'https://a-very-long-subscription-host-name.example-provider.net/sub/0123456789abcdef',
      host: 'a-very-long-subscription-host-name.example-provider.net',
      enroll: null,
    ),
  'clipboard offers a relay': () => fakeState()
    ..clipboardOffer = (kind: OfferKind.enroll, text: 'nearspan://enroll', host: 'relay.example.com', enroll: null),
  'no routes yet': () {
    final s = _withStatus({'connected': false, 'can_connect': false, 'network': 'tailscale', 'routes': []}, enrolled: false);
    s.enrollment = const EnrollmentInfo.none();
    return s;
  },
};

/// Devices in each state of the private network.
final _deviceStates = <String, AppState Function()>{
  'needs a new code': () => fakeState()..mesh = MeshInfo.fromJson({...meshJson(), 'state': 'NeedsLogin'}),
  'own network wants a sign-in': () => fakeState()
    ..mesh = MeshInfo.fromJson({
      ...meshJson(),
      'state': 'NeedsLogin',
      'network': 'tailscale',
      'auth_url': 'https://login.tailscale.com/a/0123456789abcdef',
    }),
  'no network': () {
    final s = _withStatus({'network': 'none'});
    s.mesh = MeshInfo.fromJson({...meshJson(), 'network': 'none', 'state': 'stopped', 'devices': []});
    return s;
  },
  'stopped': () => fakeState()..mesh = MeshInfo.fromJson({...meshJson(), 'state': 'stopped', 'devices': []}),
  'remote access ready': () => fakeState()..rdp = RdpStatus.fromJson(rdpJson(done: true)),
  'Windows Home': () => fakeState()..rdp = RdpStatus.fromJson({...rdpJson(), 'supported': false, 'edition': 'Core'}),
};

class _Sweep {
  _Sweep(this.tester, this.label);
  final WidgetTester tester;
  final String label;
  final problems = <String>{};
  String where = '';

  /// With [tour] the introduction tour opens over the app.
  Future<void> pump(AppState state, String lang, Size size, double scale, {bool tour = false}) async {
    // Windows sizes its controls differently from a phone.
    debugDefaultTargetPlatformOverride = platformAt(size.width);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    final locale = LocaleController(File('${Directory.systemTemp.path}/pa-sweep-$lang.json'))
      ..locale = Locale(lang)
      ..tourPending = tour;
    await tester.pumpWidget(KeyedSubtree(key: UniqueKey(), child: NearspanApp(state: state, locale: locale)));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> settle() async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  Future<void> open(int section, bool wide) async {
    final icon = find.byIcon(_icons[section]);
    await tester.tap(wide ? icon.first : icon.last);
    await settle();
  }

  /// Scrolls the page from top to bottom so every lazily built row is laid
  /// out at least once.
  Future<void> scrollThrough() async {
    final lists = find.byType(ListView);
    if (lists.evaluate().isEmpty) return;
    final scrollable = find.descendant(of: lists.first, matching: find.byType(Scrollable));
    if (scrollable.evaluate().isEmpty) return;
    final position = tester.state<ScrollableState>(scrollable.first).position;
    for (var i = 0; i < 40 && position.pixels < position.maxScrollExtent; i++) {
      position.jumpTo((position.pixels + position.viewportDimension * 0.8).clamp(0, position.maxScrollExtent));
      await tester.pump();
    }
    position.jumpTo(0);
    await tester.pump();
  }
}

/// The sweep of one language, at every text scale.
void sweepLanguage(String lang) {
  setUpAll(loadRealFonts);
  // The scan buttons are laid out as on a phone.
  setUpAll(() => debugCanScanQr = true);
  tearDownAll(() => debugCanScanQr = null);

  for (final scale in _scales) {
    testWidgets('no overflow anywhere: $lang at ${(scale * 100).round()} %', (tester) async {
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final sweep = _Sweep(tester, '$lang x$scale');
      final previous = FlutterError.onError;
      FlutterError.onError = (details) {
        final text = details.exceptionAsString();
        if (!text.contains('overflowed')) {
          previous?.call(details);
          return;
        }
        // "The relevant error-causing widget was: Row Row:file:///.../x.dart:12:34"
        final source = RegExp(r'lib/ui/\w+\.dart:\d+').firstMatch(details.toString())?.group(0) ?? '?';
        final by = RegExp(r'overflowed by ([\d.]+) pixels on the (\w+)').firstMatch(text);
        sweep.problems.add('${sweep.where}: $source +${by?.group(1)}px ${by?.group(2)}');
      };
      addTearDown(() => FlutterError.onError = previous);

      for (final width in _widths) {
        final wide = width >= 900;
        // A phone, or the smallest window; tall enough for the keyboard-less case.
        final size = Size(width, wide ? 720 : 800);
        final at = '${width.toInt()}px';

        sweep.where = '$at crowded';
        await sweep.pump(_crowded(), lang, size, scale);
        for (var section = 0; section < 5; section++) {
          sweep.where = '$at crowded section $section';
          await sweep.open(section, wide);
          await sweep.scrollThrough();
          if (section == 4) {
            // Own routes: the share dialog of a route (a short link) and
            // of a subscription (a long one, a dense code). On a computer
            // sharing is an icon of the row; on a phone or with a large
            // font, an item of the row's menu.
            final share = find.byIcon(Icons.qr_code_2_rounded);
            final menus = find.byKey(const Key('route-row-menu'));
            final viaMenu = share.evaluate().isEmpty;
            final buttons = viaMenu ? menus : share;
            if (buttons.evaluate().length < 2) sweep.problems.add('$at settings: no share buttons');
            for (final button in buttons.evaluate().length < 2 ? <Finder>[] : [buttons.first, buttons.last]) {
              sweep.where = '$at share dialog';
              await tester.ensureVisible(button);
              await tester.pump();
              await tester.tap(button);
              await sweep.settle();
              if (viaMenu) {
                sweep.where = '$at row menu';
                await tester.tap(find.byIcon(Icons.qr_code_2_rounded).last);
                await sweep.settle();
                sweep.where = '$at share dialog';
              }
              final close = find.byKey(const Key('share-close'));
              if (close.evaluate().isEmpty) {
                sweep.problems.add('${sweep.where}: the dialog did not open');
                continue;
              }
              await tester.ensureVisible(close);
              await tester.pump();
              await tester.tap(close);
              await sweep.settle();
            }
          }
          if (section == 3) {
            // The log: open a row, then the per-app view.
            sweep.where = '$at activity row open';
            final rows = find.byWidgetPredicate((w) => '${w.key}'.contains('activity-row-'));
            if (rows.evaluate().isNotEmpty) await tester.tap(rows.first, warnIfMissed: false);
            await sweep.settle();
            await sweep.scrollThrough();
            sweep.where = '$at activity by app';
            final byApp = find.byKey(const Key('activity-by-app'));
            if (byApp.evaluate().isNotEmpty) {
              await tester.ensureVisible(byApp);
              await tester.pump();
              await tester.tap(byApp);
              await sweep.settle();
              await sweep.scrollThrough();
            }
            // A filter with nothing behind it.
            sweep.where = '$at activity filter empty';
            final empty = fakeState()
              ..connections = []
              ..events = [];
            await sweep.pump(empty, lang, size, scale);
            await sweep.open(3, wide);
          }
        }

        for (final entry in _homeStates.entries) {
          sweep.where = '$at home ${entry.key}';
          await sweep.pump(entry.value(), lang, size, scale);
          await sweep.scrollThrough();
        }
        for (final entry in _deviceStates.entries) {
          sweep.where = '$at devices ${entry.key}';
          await sweep.pump(entry.value(), lang, size, scale);
          await sweep.open(1, wide);
          await sweep.scrollThrough();
        }

        // First start: language, the choice, each way in.
        sweep.where = '$at onboarding language';
        await sweep.pump(fakeState(enrolled: false), lang, size, scale);
        // Eleven languages: on a narrow phone with large text "Next" is
        // below the fold.
        await tester.ensureVisible(find.byType(FilledButton).first);
        await tester.pump();
        await tester.tap(find.byType(FilledButton).first);
        await sweep.settle();
        sweep.where = '$at onboarding choose';
        for (var way = 0; way < 3; way++) {
          sweep.where = '$at onboarding way $way';
          final tiles = find.byIcon(Icons.chevron_right_rounded);
          await tester.ensureVisible(tiles.at(way));
          await tester.pump();
          await tester.tap(tiles.at(way));
          await sweep.settle();
          final back = find.byType(OutlinedButton).last;
          await tester.ensureVisible(back);
          await tester.pump();
          await tester.tap(back);
          await sweep.settle();
        }

        // The introduction tour, card by card: the home screen, then each section.
        sweep.where = '$at tour';
        await sweep.pump(fakeState(), lang, size, scale, tour: true);
        await sweep.settle();
        for (var step = 0; step < 8; step++) {
          sweep.where = '$at tour card $step';
          final next = find.byKey(const Key('tour-next'));
          if (next.evaluate().isEmpty) {
            sweep.problems.add('${sweep.where}: the tour is not on screen');
            break;
          }
          // The card may still glide after a section opened: let it stand.
          await tester.pump(const Duration(milliseconds: 600));
          // A card taller than the window scrolls: the button may be below.
          await tester.ensureVisible(next);
          await tester.pump();
          await tester.tap(next);
          await sweep.settle();
        }
        if (find.byKey(const Key('tour-next')).evaluate().isNotEmpty) {
          sweep.problems.add('$at tour: its last card did not close it');
        }
      }
      if (sweep.problems.isNotEmpty) {
        debugPrint('OVERFLOWS ${sweep.label}:\n  ${(sweep.problems.toList()..sort()).join('\n  ')}');
      }
      debugDefaultTargetPlatformOverride = null;
      expect(sweep.problems, isEmpty);
    });
  }
}

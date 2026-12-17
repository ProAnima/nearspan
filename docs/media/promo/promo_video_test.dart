// Screens of the real interface for the promo video, in English, at 2x.
// Copied into app/test for one run and removed again. Demo data only.
@Tags(['screenshots'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/locale_controller.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/main.dart';

import 'fixtures.dart';
import 'real_fonts.dart';
import 'screens_test.dart' show FakeCore;

const _never = '0001-01-01T00:00:00Z';

Map<String, dynamic> _status(String mode) {
  final reserve = mode == 'reserve';
  return {
    ...statusJson(mode: mode),
    'device': {'id': 'dev_1', 'name': 'studio-pc'},
    'routes': [
      {'id': 'vless-nl', 'label': 'VLESS · Netherlands'},
      {'id': 'hy2-de', 'label': 'Hysteria2 · Germany'},
      {'id': 'trojan-fi', 'label': 'Trojan · Finland'},
      {'id': 'vless-pl', 'label': 'VLESS · Poland'},
      {'id': 'u-0a1b2c3d4e', 'label': 'My WireGuard · home', 'custom': true},
    ],
    'rule_sets': [
      {'id': 'work', 'label': 'Work tools', 'action': 'direct', 'count': 24, 'enabled': true},
      {'id': 'streaming', 'label': 'Streaming', 'action': 'proxy', 'count': 12, 'enabled': true},
    ],
    'failover': {
      'mode': mode,
      'active': reserve ? 'hy2-de' : 'vless-nl',
      'reserve_since': DateTime.now().toUtc().subtract(const Duration(minutes: 3)).toIso8601String(),
      'attempt': 0,
      'next_attempt_at': _never,
      'routes': [
        {'id': 'vless-nl', 'health': reserve ? 'down' : 'up', 'latency': 31000000, 'last_check': _never, 'active': !reserve},
        {'id': 'hy2-de', 'health': 'up', 'latency': 42000000, 'last_check': _never, 'active': reserve},
        {'id': 'trojan-fi', 'health': 'up', 'latency': 55000000, 'last_check': _never, 'active': false},
        {'id': 'vless-pl', 'health': 'up', 'latency': 48000000, 'last_check': _never, 'active': false},
        {'id': 'u-0a1b2c3d4e', 'health': 'up', 'latency': 64000000, 'last_check': _never, 'active': false},
      ],
    },
  };
}

Map<String, dynamic> _mesh() => {
  ...meshJson(),
  'devices': [
    {'name': 'studio-pc', 'dns_name': 'studio-pc.pa.internal', 'os': 'windows', 'ips': ['100.64.0.3'], 'online': true, 'self': true},
    {'name': 'home-pc', 'dns_name': 'home-pc.pa.internal', 'os': 'windows', 'ips': ['100.64.0.4'], 'online': true, 'self': false},
    {'name': 'laptop', 'dns_name': 'laptop.pa.internal', 'os': 'linux', 'ips': ['100.64.0.7'], 'online': true, 'self': false},
    {'name': 'phone', 'dns_name': 'phone.pa.internal', 'os': 'android', 'ips': ['100.64.0.1'], 'online': true, 'self': false},
    {'name': 'tablet', 'dns_name': 'tablet.pa.internal', 'os': 'ios', 'ips': ['100.64.0.9'], 'online': false, 'self': false},
  ],
};

AppState _state(String mode) {
  final s = AppState(FakeCore(), autostart: const NoAutostart(), windowsAccount: r'STUDIO-PC\Alex');
  s.status = CoreStatus.fromJson(_status(mode));
  s.settings = LocalSettings.fromJson({
    ...settingsJson(),
    'rules': [
      {'kind': 'domain', 'value': 'bank.example.com', 'action': 'direct'},
      {'kind': 'domain', 'value': 'ads.example.net', 'action': 'block'},
      {'kind': 'domain', 'value': 'video.example.org', 'action': 'proxy'},
      {'kind': 'ip', 'value': '192.168.1.0/24', 'action': 'direct'},
    ],
  });
  s.connections = connectionsJson().map(TrafficRecord.fromJson).toList();
  s.events = mode == 'reserve'
      ? [
          RouteEvent.fromJson({
            'at': DateTime.now().toUtc().subtract(const Duration(minutes: 3)).toIso8601String(),
            'kind': 'switched',
            'from': 'vless-nl',
            'to': 'hy2-de',
            'reason': 'vless-nl stopped answering',
          }),
        ]
      : <RouteEvent>[];
  s.mesh = MeshInfo.fromJson(_mesh());
  s.enrollment = EnrollmentInfo.fromJson({'panel_base': 'https://relay.example.com', 'device_id': 'dev_0123456789abcdef'});
  s.rdp = RdpStatus.fromJson({...rdpJson(done: true), 'builtin_open': false});
  s.paths['100.64.0.4'] = PathInfo.fromJson({'latency_ms': 12.4, 'direct': true});
  s.paths['100.64.0.7'] = PathInfo.fromJson({'latency_ms': 38.0, 'direct': false});
  s.paths['100.64.0.1'] = PathInfo.fromJson({'latency_ms': 21.0, 'direct': true});
  return s;
}

const _screens = {
  'home': Icons.shield_outlined,
  'devices': Icons.desktop_windows_outlined,
  'exceptions': Icons.alt_route_rounded,
  'activity': Icons.receipt_long_outlined,
};

void main() {
  autoUpdateGoldenFiles = true;
  setUpAll(loadRealFonts);

  final cases = [
    ('desk', const Size(1280, 800), 2.0, 'dark', 'primary', ['home', 'devices', 'exceptions', 'activity']),
    ('desk-reserve', const Size(1280, 800), 2.0, 'dark', 'reserve', ['home']),
    ('desk-light', const Size(1280, 800), 2.0, 'light', 'primary', ['home', 'devices']),
    ('phone', const Size(390, 844), 3.0, 'dark', 'primary', ['home', 'devices', 'exceptions']),
    ('phone-light', const Size(390, 844), 3.0, 'light', 'primary', ['home']),
  ];
  for (final (tag, size, dpr, theme, mode, screens) in cases) {
    testWidgets('promo $tag', (tester) async {
      tester.view.physicalSize = size * dpr;
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);
      final locale = LocaleController(File('${Directory.systemTemp.path}/pa-promo.json'))
        ..locale = const Locale('en')
        ..themeMode = theme;
      await tester.pumpWidget(NearspanApp(state: _state(mode), locale: locale));
      await tester.runAsync(
        () => precacheImage(const AssetImage('assets/brand/mark.png'), tester.element(find.byType(MaterialApp))),
      );
      await tester.pump(const Duration(milliseconds: 500));
      for (final name in screens) {
        final icon = find.byIcon(_screens[name]!);
        await tester.tap(size.width >= 900 ? icon.first : icon.last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 1500));
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('../build/promo-video/${tag}_$name.png'));
      }
    });
  }
}

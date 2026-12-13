import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/core_client.dart';
import 'package:nearspan/core/models.dart';

import 'fixtures.dart';
import 'screens_test.dart' show FakeCore, pumpApp, afterAction;

/// A core whose speed test answers from [results] (or fails with [fails]).
class _SpeedCore extends FakeCore {
  List<Map<String, dynamic>> results = [
    {'id': 'vless-main', 'latency_ms': 120, 'method': 'request'},
    {'id': 'vless-ingress', 'error': 'context deadline exceeded', 'method': 'request'},
    {'id': 'hy2-main', 'error': 'measured with the VPN on', 'method': 'tcp'},
    {'id': 'trojan-main', 'latency_ms': 48, 'method': 'request'},
    {'id': 'u-0a1b2c3d4e', 'latency_ms': 75, 'method': 'request'},
  ];
  CoreException? fails;
  int asked = 0;
  int routesSaid = -1;

  @override
  Future<List<RouteSpeed>> speedTest({int routes = 0}) async {
    asked++;
    routesSaid = routes;
    if (fails != null) throw fails!;
    return results.map(RouteSpeed.fromJson).toList();
  }
}

AppState _state(_SpeedCore core, {bool connected = false}) {
  final s = AppState(core, autostart: const NoAutostart(), windowsAccount: r'PC\me');
  s.status = CoreStatus.fromJson(statusJson(mode: 'primary', connected: connected));
  s.settings = LocalSettings.fromJson(settingsJson());
  s.settingsLoaded = true;
  return s;
}

void main() {
  test('the fastest route of the ladder is the one that answered quickest', () async {
    final core = _SpeedCore();
    final s = _state(core);
    expect(s.fastestRoute, isNull);
    await s.runSpeedTest();
    expect(core.routesSaid, s.status!.routes.length, reason: 'the wait is sized to the number of routes');
    expect(s.speeds, hasLength(5));
    expect(s.speeds['hy2-main']?.needsVpn, isTrue);
    expect(s.fastestRoute, 'trojan-main');
    await s.useFastest();
    expect(core.pins, ['trojan-main']);
  });

  test('a failed test is said and changes nothing', () async {
    final core = _SpeedCore()..fails = CoreException('add a server first', code: 'no_routes');
    final s = _state(core);
    await s.runSpeedTest();
    expect(s.speedError, isNotNull);
    expect(s.speedErrorCode, 'no_routes');
    expect(s.speeds, isEmpty);
    expect(s.speedTesting, isFalse);
  });

  testWidgets('home tests every route with the VPN off, sorts by speed and pins the fastest', (tester) async {
    final core = _SpeedCore();
    final s = _state(core);
    await pumpApp(tester, s, 'en', const Size(1264, 900));
    await tester.tap(find.byKey(const Key('speed-test')));
    await afterAction(tester);
    expect(core.asked, 1);
    expect(find.textContaining('48 ms'), findsOneWidget);
    expect(find.textContaining('no answer'), findsOneWidget);
    expect(find.textContaining('measured with the VPN on'), findsOneWidget);

    double top(String label) => tester.getTopLeft(find.text(label).first).dy;
    expect(top('VLESS · сервер 1'), lessThan(top('Trojan · сервер 1')), reason: 'priority order first');
    await tester.tap(find.byKey(const Key('speed-sort')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(top('Trojan · сервер 1'), lessThan(top('VLESS · сервер 1')), reason: 'fastest first');
    expect(core.pins, isEmpty, reason: 'sorting changes nothing in the core');

    await tester.tap(find.byKey(const Key('speed-use-fastest')));
    await afterAction(tester);
    expect(core.pins, ['trojan-main']);
  });
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/core_client.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/ui/common.dart';

import 'fixtures.dart';
import 'screens_test.dart' show FakeCore, desktop, languages, phone, pumpApp, settle;

const proxyId = 'u-00000000b1';

/// Opens an action of the own route or subscription titled [title]: its
/// icon (by the tooltip [action]) on a desktop, the item of its menu on a
/// phone or with a large font.
Future<void> rowAction(WidgetTester tester, String title, String action) async {
  final row = find.ancestor(of: find.text(title), matching: find.byType(Row)).first;
  final menu = find.descendant(of: row, matching: find.byKey(const Key('route-row-menu')));
  final target = menu.evaluate().isEmpty ? find.descendant(of: row, matching: find.byTooltip(action)) : menu;
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await settle(tester);
  if (menu.evaluate().isEmpty) return;
  await tester.tap(find.text(action).last);
  await settle(tester);
}

/// The usual status plus a bought proxy kept for chosen services and a
/// relay's "through the VPN" set.
Map<String, dynamic> serviceStatusJson({String setRoute = '', bool throughVpn = true}) {
  final st = statusJson(mode: 'primary');
  st['service_routes'] = [
    {
      'id': proxyId,
      'label': 'US home proxy',
      'custom': true,
      'protocol': 'http',
      'services': true,
      'through_vpn': throughVpn,
    },
  ];
  st['rule_sets'] = <Map<String, dynamic>>[
    {
      'id': 'media',
      'label': 'Media sites',
      'action': 'proxy',
      'count': 25,
      'enabled': setRoute.isNotEmpty,
      'source': 'relay',
      if (setRoute.isNotEmpty) 'route': setRoute,
    },
    ...(st['rule_sets'] as List).cast<Map<String, dynamic>>(),
  ];
  return st;
}

Map<String, dynamic> serviceSettingsJson() {
  final s = settingsJson();
  s['extra_routes'] = <Map<String, dynamic>>[
    {'id': proxyId, 'label': 'US home proxy', 'services': true},
    ...(s['extra_routes'] as List).cast<Map<String, dynamic>>(),
  ];
  s['rules'] = <Map<String, dynamic>>[
    ...(s['rules'] as List).cast<Map<String, dynamic>>(),
    {'kind': 'domain', 'value': 'ai.example.com', 'action': 'proxy', 'route': proxyId},
  ];
  return s;
}

/// A core that answers from fixtures and remembers what it was told.
class ServiceCore extends FakeCore {
  Map<String, dynamic> statusNow = serviceStatusJson();
  LocalSettings? saved;
  final uses = <String>[];
  ExitInfo? exit;

  @override
  Future<CoreStatus> status() async => CoreStatus.fromJson(statusNow);

  @override
  Future<LocalSettings> settings() async => saved ?? LocalSettings.fromJson(serviceSettingsJson());

  @override
  Future<LocalSettings> updateSettings(LocalSettings next) async => saved = next;

  @override
  Future<void> setRouteUse(String id, {required bool services, bool direct = false}) async {
    uses.add('$id services=$services direct=$direct');
  }

  @override
  Future<ExitInfo> routeExit(String id) async => exit ?? (throw CoreException('off', code: 'vpn_off'));

  @override
  Future<UpdateInfo> update() async => throw CoreException('none');

  @override
  Future<({List<TrafficRecord> connections, List<RouteEvent> events})> traffic({int since = 0}) async =>
      throw CoreException('none');

  @override
  Future<MeshInfo> devices() async => throw CoreException('none');

  @override
  Future<EnrollmentInfo> enrollment() async => throw CoreException('none');

  @override
  Future<RdpStatus> rdp({String user = ''}) async => throw CoreException('none');
}

AppState serviceState(ServiceCore core) {
  final s = AppState(core, autostart: const NoAutostart(), windowsAccount: '');
  s.status = CoreStatus.fromJson(core.statusNow);
  s.settings = LocalSettings.fromJson(serviceSettingsJson());
  s.mesh = MeshInfo.fromJson(meshJson());
  s.rdp = RdpStatus.fromJson(rdpJson());
  return s;
}

void main() {
  test('a route kept for chosen services is parsed apart from the ladder', () {
    final st = CoreStatus.fromJson(serviceStatusJson(setRoute: proxyId));
    expect(st.routes.any((r) => r.id == proxyId), isFalse);
    expect(st.serviceRoutes.single.throughVpn, isTrue);
    expect(st.allRoutes.last.id, proxyId);
    expect(st.labelFor(proxyId), 'US home proxy');
    expect(st.ruleSets.first.route, proxyId);
  });

  test('a rule keeps its route, and only a proxy rule sends one', () {
    final s = LocalSettings.fromJson(serviceSettingsJson());
    expect(s.rules.last.route, proxyId);
    expect(s.rules.last.toJson()['route'], proxyId);
    expect(s.rules.first.toJson().containsKey('route'), isFalse);
    const direct = LocalRule(kind: RuleKind.domain, value: 'a.ru', action: RuleAction.direct, route: proxyId);
    expect(direct.toJson().containsKey('route'), isFalse);
    expect(s.extraRoutes.first.services, isTrue);
    final again = LocalSettings.fromJson(s.copyWith(ruleSetRoutes: {'media': proxyId}).toJson());
    expect(again.ruleSetRoutes, {'media': proxyId});
    expect(again.rules.last.route, proxyId);
  });

  test('giving a set a route turns the set on; taking it off sends an empty route', () async {
    final core = ServiceCore();
    final state = serviceState(core);
    addTearDown(state.dispose);
    await state.setRuleSetRoute('media', proxyId);
    expect(core.saved!.ruleSets['media'], isTrue);
    expect(core.saved!.toJson()['rule_set_routes'], {'media': proxyId});
    await state.setRuleSetRoute('media', '');
    // The core only adds to the map: "" is how a set leaves its route.
    expect(core.saved!.toJson()['rule_set_routes'], {'media': ''});
    expect(core.saved!.ruleSets['media'], isTrue);
  });

  test('the exit of a route: the address, or why there is none', () async {
    final core = ServiceCore();
    final state = serviceState(core);
    addTearDown(state.dispose);
    await state.checkExit(proxyId);
    expect(state.exits.containsKey(proxyId), isFalse);
    expect(state.exitErrors[proxyId], 'vpn_off');
    core.exit = ExitInfo.fromJson({'ip': '203.0.113.77', 'country': 'US', 'latency_ms': 310});
    await state.checkExit(proxyId);
    expect(state.exits[proxyId]!.country, 'US');
    expect(state.exitErrors.containsKey(proxyId), isFalse);
    expect(state.exitsAsked, isEmpty);
  });

  for (final lang in languages) {
    for (final size in [desktop, phone]) {
      testWidgets('the route dialog fits ($lang ${size.width.toInt()}px)', (tester) async {
        final core = ServiceCore()..statusNow = serviceStatusJson(setRoute: proxyId);
        final state = serviceState(core);
        state.exits[proxyId] = ExitInfo.fromJson({'ip': '203.0.113.77', 'country': 'US', 'latency_ms': 310});
        await pumpApp(tester, state, lang, size);
        await tester.tap(
          size == desktop ? find.byIcon(Icons.tune_rounded).first : find.byIcon(Icons.tune_rounded).last,
        );
        await settle(tester);
        // The list builds its rows as they scroll in: the row first.
        await tester.scrollUntilVisible(find.text('US home proxy'), 300, scrollable: find.byType(Scrollable).last);
        await rowAction(tester, 'US home proxy', lookupAppLocalizations(Locale(lang)).routeUse);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.byType(Switch), findsAtLeastNWidgets(3));
        expect(find.textContaining('203.0.113.77'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('settings say what a bought proxy is for, and its dialog changes that', (tester) async {
    final core = ServiceCore();
    final state = serviceState(core);
    await pumpApp(tester, state, 'ru', desktop);
    await tester.tap(find.byIcon(Icons.tune_rounded).first);
    await settle(tester);
    final row = find.text('только для выбранных сервисов · через VPN');
    await tester.scrollUntilVisible(row, 300, scrollable: find.byType(Scrollable).last);
    expect(row, findsOneWidget);
    // The ladder's own route has the button too, and no such line.
    expect(find.byTooltip('Для чего маршрут'), findsNWidgets(2));

    await tester.ensureVisible(find.byTooltip('Для чего маршрут').first);
    await tester.pump();
    await tester.tap(find.byTooltip('Для чего маршрут').first);
    await settle(tester);
    expect(find.text('Подключаться к нему через VPN'), findsOneWidget);
    expect(find.text('Media sites'), findsOneWidget);
    // The sets under one heading, not each with the same line.
    expect(find.text('Наборы сайтов через этот маршрут'), findsOneWidget);
    expect(find.text('Для чего маршрут'), findsOneWidget, reason: 'the subtitle under the route name');

    // A "through the VPN" set through this proxy: one switch.
    final set = find.widgetWithText(Row, 'Media sites');
    await tester.tap(find.descendant(of: set.last, matching: find.byType(Switch)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(core.saved!.ruleSetRoutes['media'], proxyId);
    expect(core.saved!.ruleSets['media'], isTrue);

    // Reached directly instead of through the VPN.
    final through = find.widgetWithText(Row, 'Подключаться к нему через VPN');
    await tester.tap(find.descendant(of: through.last, matching: find.byType(Switch)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(core.uses.last, '$proxyId services=true direct=true');

    // The exit, with the VPN off.
    await tester.ensureVisible(find.text('Проверить, какой адрес видят сайты'));
    await tester.pump();
    await tester.tap(find.text('Проверить, какой адрес видят сайты'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Включите VPN, чтобы проверить адрес.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("exceptions: a rule shows its route, a relay's set can be given one", (tester) async {
    final core = ServiceCore()..statusNow = serviceStatusJson(setRoute: proxyId);
    final state = serviceState(core);
    await pumpApp(tester, state, 'ru', desktop);
    await tester.tap(find.byIcon(Icons.alt_route_rounded).first);
    await settle(tester);

    expect(find.text('Media sites'), findsOneWidget);
    // A subheading over the relay's sets and a line on each of them.
    expect(find.text('От релея'), findsNWidgets(4));
    // The set's picker shows the proxy.
    expect(find.byType(RoutePicker), findsOneWidget);
    await tester.scrollUntilVisible(find.text('ai.example.com'), 300, scrollable: find.byType(Scrollable).last);
    expect(find.text('через US home proxy'), findsOneWidget);

    // Taking the set off the proxy: the sets come after the rules.
    await tester.scrollUntilVisible(find.byType(RoutePicker), 300, scrollable: find.byType(Scrollable).last);
    await tester.ensureVisible(find.byType(RoutePicker));
    await tester.pump();
    await tester.tap(find.byType(RoutePicker));
    await settle(tester);
    await tester.tap(find.text('Маршрут VPN (авто)').last);
    await settle(tester);
    expect(core.saved!.toJson()['rule_set_routes'], {'media': ''});
    expect(tester.takeException(), isNull);
  });

  testWidgets('exceptions: a new "through the VPN" rule can name a route', (tester) async {
    final core = ServiceCore();
    final state = serviceState(core);
    await pumpApp(tester, state, 'en', desktop);
    await tester.tap(find.byIcon(Icons.alt_route_rounded).first);
    await settle(tester);
    // "Direct" is chosen at first: no route to pick. The relay's proxy set
    // has its own picker.
    expect(find.byType(RoutePicker), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'chatgpt.com');
    await tester.tap(find.text(actionLabel(tester, RuleAction.proxy)).first);
    await tester.pump();
    expect(find.byType(RoutePicker), findsNWidgets(2));
    await tester.tap(find.byType(RoutePicker).first);
    await settle(tester);
    await tester.tap(find.text('US home proxy').last);
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final added = core.saved!.rules.first;
    expect(added.value, 'chatgpt.com');
    expect(added.action, RuleAction.proxy);
    expect(added.route, proxyId);
    expect(tester.takeException(), isNull);
  });
}

/// The label of an action in the language the app is shown in.
String actionLabel(WidgetTester tester, RuleAction action) {
  final context = tester.element(find.byType(SegmentedButton<RuleAction>));
  return actionStyle(AppLocalizations.of(context), action).label;
}

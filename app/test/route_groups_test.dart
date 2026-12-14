import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/ui/common.dart';

import 'fixtures.dart';
import 'screens_test.dart' show FakeCore, afterAction, desktop, languages, phone, pumpApp, settle;

const _pl = 'g-00000000a1';
const _de = 'g-00000000b2';

/// Keeps what the app saves and chooses instead of sending it to a core.
class _GroupCore extends FakeCore {
  LocalSettings? saved;
  final selected = <String>[];
  var byCountry = 0;

  @override
  Future<LocalSettings> updateSettings(LocalSettings next) async {
    saved = next;
    return LocalSettings.fromJson(next.toJson());
  }

  /// The state a refresh reads: the core answers (it is running).
  Map<String, dynamic> current = statusJson();

  @override
  Future<CoreStatus> status() async => CoreStatus.fromJson(current);

  @override
  Future<CoreStatus> selectGroup(String groupId) async {
    selected.add(groupId);
    current = {...statusJson(), 'selected_group': groupId};
    return CoreStatus.fromJson(current);
  }

  @override
  Future<LocalSettings> groupByCountry() async {
    byCountry++;
    return LocalSettings.fromJson({
      ...settingsJson(),
      'route_groups': [
        ...routeGroupsJson(),
        {
          'id': 'g-00000000c3',
          'label': 'Нидерланды',
          'country': 'NL',
          'auto': true,
          'routes': ['u-0a1b2c3d4e'],
        },
      ],
    });
  }
}

AppState _state(_GroupCore core, {Map<String, dynamic>? status, List<Map<String, dynamic>>? groups}) =>
    AppState(core, autostart: const NoAutostart(), windowsAccount: r'HOME-PC\Анна')
      ..status = CoreStatus.fromJson(core.current = status ?? statusJson())
      ..settings = LocalSettings.fromJson({...settingsJson(), 'route_groups': groups ?? routeGroupsJson()})
      ..settingsLoaded = true
      ..mesh = MeshInfo.fromJson(meshJson());

/// Opens the group editor from the routes card: a phone has it in the
/// card's menu.
Future<void> openGroupsEditor(WidgetTester tester) async {
  final menu = find.byKey(const Key('routes-actions'));
  if (menu.evaluate().isNotEmpty) {
    await tester.tap(menu);
    await settle(tester);
  }
  await tester.tap(find.byKey(const ValueKey('groups-edit')));
  await settle(tester);
  await settle(tester);
}

void main() {
  // Flags as emoji, as everywhere but Windows; one test checks the tags.
  setUp(() => showFlagEmoji = true);

  group('models', () {
    test('groups, the chosen group and a rule group are read', () {
      final s = LocalSettings.fromJson({
        ...settingsJson(),
        'route_groups': routeGroupsJson(),
        'rule_set_groups': {'partner-sites': _pl},
        'selected_group': _de,
      });
      expect(s.routeGroups.map((g) => g.id), [_pl, _de]);
      expect(s.routeGroups.first.country, 'PL');
      expect(s.routeGroups.first.auto, isTrue);
      expect(s.routeGroups.last.whenDown, WhenDown.wait);
      expect(s.ruleSetGroups, {'partner-sites': _pl});
      expect(s.selectedGroup, _de);

      final st = CoreStatus.fromJson({
        ...statusJson(),
        'selected_group': _pl,
        'groups': [
          {'id': _de, 'mode': 'reserve', 'active': 'trojan-main'},
        ],
        'routes': [
          {'id': 'vless-main', 'label': 'VLESS', 'country': 'PL', 'group': _pl},
        ],
        'rule_sets': [
          {'id': 'partner-sites', 'label': 'P', 'action': 'proxy', 'group': _pl},
        ],
      });
      expect(st.selectedGroup, _pl);
      expect(st.groups.single.mode, Mode.reserve);
      expect(st.groups.single.active, 'trojan-main');
      expect(st.routes.single.country, 'PL');
      expect(st.routes.single.group, _pl);
      expect(st.ruleSets.single.group, _pl);
    });

    test('a save sends neither the pin nor the chosen group, and the groups only when changed', () {
      final s = LocalSettings.fromJson({
        ...settingsJson(),
        'pinned_route': 'hy2-main',
        'selected_group': _pl,
        'route_groups': routeGroupsJson(),
      });
      final plain = s.copyWith(killSwitch: false).toJson();
      expect(plain.containsKey('pinned_route'), isFalse);
      expect(plain.containsKey('selected_group'), isFalse);
      expect(plain.containsKey('route_groups'), isFalse, reason: 'a stale copy must not undo a refresh');
      final changed = s.copyWith(routeGroups: [s.routeGroups.last]).copyWith(killSwitch: true).toJson();
      expect((changed['route_groups'] as List).single, {
        'id': _de,
        'label': 'Германия',
        'country': 'DE',
        'routes': ['hy2-main', 'trojan-main', 'gone-route'],
        'when_down': 'wait',
      });
    });

    test('a rule keeps its group; a route wins over it', () {
      const rule = LocalRule(kind: RuleKind.domain, value: 'pl.example', action: RuleAction.proxy, group: _pl);
      expect(rule.toJson()['group'], _pl);
      expect(LocalRule.fromJson(rule.toJson()).group, _pl);
      const both = LocalRule(
        kind: RuleKind.domain,
        value: 'x.example',
        action: RuleAction.proxy,
        route: 'hy2-main',
        group: _pl,
      );
      expect(both.toJson().containsKey('group'), isFalse);
      const direct = LocalRule(kind: RuleKind.domain, value: 'x.example', action: RuleAction.direct, group: _pl);
      expect(direct.toJson().containsKey('group'), isFalse);
    });

    test('flags of country codes', () {
      expect(countryFlag('PL'), '🇵🇱');
      expect(countryFlag('gb'), '🇬🇧');
      expect(countryFlag(''), '');
      expect(countryFlag('P1'), '');
      expect(countryFlag('POL'), '');
    });
  });

  test('a rule set given a group leaves its route, and the other way round', () async {
    final core = _GroupCore();
    final state = _state(core);
    state.settings = LocalSettings.fromJson({
      ...settingsJson(),
      'rule_set_routes': {'partner-sites': 'hy2-main'},
    });
    await state.setRuleSetGroup('partner-sites', _pl);
    expect(core.saved!.toJson()['rule_set_groups'], {'partner-sites': _pl});
    expect(core.saved!.toJson()['rule_set_routes'], {'partner-sites': ''}, reason: 'the core deletes an empty entry');
    state.settings = LocalSettings.fromJson({
      ...settingsJson(),
      'rule_set_groups': {'partner-sites': _pl},
    });
    await state.setRuleSetRoute('partner-sites', 'hy2-main');
    expect(core.saved!.toJson()['rule_set_groups'], {'partner-sites': ''});
    expect(core.saved!.toJson()['rule_set_routes'], {'partner-sites': 'hy2-main'});
  });

  group('home', () {
    testWidgets('routes by group: a press on a group keeps the VPN to it', (tester) async {
      final core = _GroupCore();
      // Reserve: Hysteria2 (Germany) is in use, both routes of Poland are down.
      final state = _state(core);
      await pumpApp(tester, state, 'ru', desktop);
      expect(find.textContaining('Польша'), findsOneWidget);
      expect(find.textContaining('Германия'), findsOneWidget);
      expect(find.text('🇵🇱'), findsOneWidget);
      expect(find.textContaining('Без группы'), findsOneWidget);
      // Only the group in use is open (and the one route in no group).
      expect(find.text('Hysteria2 · сервер 1'), findsOneWidget);
      expect(find.text('VLESS · сервер 1'), findsNothing);
      // A press on the line only opens it: choosing a group is its own button.
      await tester.tap(find.byKey(const ValueKey('group-toggle-$_pl')));
      await settle(tester);
      expect(find.text('VLESS · сервер 1'), findsOneWidget);
      expect(core.selected, isEmpty);

      await tester.tap(find.byKey(const ValueKey('group-use-$_pl')));
      await afterAction(tester);
      expect(core.selected, [_pl]);
      expect(state.status?.selectedGroup, _pl);
      expect(find.textContaining('Группа: 🇵🇱 Польша'), findsOneWidget);
      expect(find.text('выбрана'), findsOneWidget);
      // Poland does not answer: the VPN went on to the next group.
      expect(find.text('Не отвечает — пока через Hysteria2 · сервер 1'), findsOneWidget);
      // Back to all routes, from the group's menu.
      await tester.tap(
        find.descendant(of: find.byKey(const ValueKey('group-$_pl')), matching: find.byIcon(Icons.more_vert_rounded)),
      );
      await settle(tester);
      await tester.tap(find.text('Все маршруты (авто)').last);
      await afterAction(tester);
      expect(core.selected, [_pl, '']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a group that waits says so when it is down', (tester) async {
      final core = _GroupCore();
      final groups = routeGroupsJson();
      groups.first['when_down'] = 'wait';
      final state = _state(core, status: {...statusJson(), 'selected_group': _pl}, groups: groups);
      await pumpApp(tester, state, 'ru', desktop);
      expect(find.text('Не отвечает — ждём её маршруты'), findsOneWidget);
    });

    testWidgets('a route dragged within its group changes the group, not the others', (tester) async {
      final core = _GroupCore();
      final state = _state(core);
      await pumpApp(tester, state, 'en', desktop);
      // Germany is open: Hysteria2 1st, Trojan 2nd. Drag Trojan's number onto Hysteria2.
      final trojan = find.ancestor(of: find.text('Trojan · сервер 1'), matching: find.byType(Row)).first;
      final number = find.descendant(of: trojan, matching: find.text('2'));
      final gesture = await tester.startGesture(tester.getCenter(number));
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.moveTo(tester.getCenter(find.text('Hysteria2 · сервер 1')));
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.up();
      await afterAction(tester);
      final saved = core.saved!.routeGroups;
      expect(saved.map((g) => g.id), [_pl, _de]);
      expect(saved.last.routes, ['trojan-main', 'hy2-main', 'gone-route'], reason: 'a gone route keeps its place');
      expect(saved.first.routes, ['vless-main', 'vless-ingress']);
      expect(core.saved!.toJson().containsKey('route_groups'), isTrue);
    });

    testWidgets('sorted by speed, the routes are one list again', (tester) async {
      final state = _state(_GroupCore())
        ..speeds = {
          'hy2-main': RouteSpeed.fromJson({'id': 'hy2-main', 'ok': true, 'latency_ms': 40}),
        }
        ..sortBySpeed = true;
      await pumpApp(tester, state, 'en', desktop);
      expect(find.textContaining('Not in a group'), findsNothing);
    });

    for (final lang in languages) {
      for (final size in [desktop, phone]) {
        testWidgets('groups lay out: $lang ${size.width.toInt()}px', (tester) async {
          final state = _state(_GroupCore(), status: {...statusJson(), 'selected_group': _pl});
          await pumpApp(tester, state, lang, size);
          expect(tester.takeException(), isNull);
          await openGroupsEditor(tester);
          expect(find.byKey(const Key('groups-save')), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('editor', () {
    Future<void> open(WidgetTester tester) => openGroupsEditor(tester);

    testWidgets('names, order, routes and "when down" are saved together', (tester) async {
      final core = _GroupCore();
      final state = _state(core);
      await pumpApp(tester, state, 'ru', desktop);
      await open(tester);
      expect(find.text('Группы маршрутов'), findsOneWidget);
      expect(find.textContaining('Ещё 1 маршрут сейчас пропал'), findsOneWidget);
      // Poland waits; the own route goes to Poland; Germany moves up.
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('group-when-down-$_pl')),
          matching: find.text('Ждать эту группу'),
        ),
      );
      await tester.pump();
      await tester.ensureVisible(find.byKey(const ValueKey('route-move-u-0a1b2c3d4e')));
      await tester.tap(find.byKey(const ValueKey('route-move-u-0a1b2c3d4e')));
      await settle(tester);
      await tester.tap(find.text('В «🇵🇱 Польша»').last);
      await settle(tester);
      final germany = find.byKey(const ValueKey(_de));
      await tester.ensureVisible(germany);
      await tester.tap(find.descendant(of: germany, matching: find.byIcon(Icons.arrow_upward_rounded)));
      await tester.pump();
      await tester.enterText(find.byKey(const ValueKey('group-name-$_pl')), '  Польша, Варшава ');
      await tester.pump();
      await tester.tap(find.byKey(const Key('groups-save')));
      await afterAction(tester);
      final saved = core.saved!.routeGroups;
      expect(saved.map((g) => g.id), [_de, _pl]);
      expect(saved.last.label, 'Польша, Варшава');
      expect(saved.last.whenDown, WhenDown.wait);
      expect(saved.last.routes, ['vless-main', 'vless-ingress', 'u-0a1b2c3d4e']);
      expect(saved.last.country, 'PL', reason: 'the country stays');
      expect(find.text('Группы маршрутов'), findsNothing, reason: 'saved and closed');
      expect(tester.takeException(), isNull);
    });

    testWidgets('a new group needs a name; a group can be deleted', (tester) async {
      final core = _GroupCore();
      final state = _state(core);
      await pumpApp(tester, state, 'ru', desktop);
      await open(tester);
      await tester.tap(find.byKey(const ValueKey('group-remove-$_pl')));
      await tester.pump();
      expect(find.byKey(const ValueKey('group-name-$_pl')), findsNothing);
      await tester.tap(find.byKey(const Key('groups-add')));
      await tester.pump();
      expect(state.settings.routeGroups.length, 2, reason: 'nothing is stored before Save');
      final name = find.widgetWithText(TextField, 'Группа 2');
      expect(name, findsOneWidget);
      await tester.enterText(name, '   ');
      await tester.pump();
      await tester.tap(find.byKey(const Key('groups-save')));
      await tester.pump();
      expect(find.text('Дайте группе название'), findsOneWidget);
      expect(core.saved, isNull);
      await tester.enterText(find.byType(TextField).last, 'Работа');
      await tester.tap(find.byKey(const Key('groups-save')));
      await afterAction(tester);
      final saved = core.saved!.routeGroups;
      expect(saved.map((g) => g.label), ['Германия', 'Работа']);
      expect(saved.last.id, matches(RegExp(r'^g-[0-9a-f]{10}$')));
      expect(saved.last.whenDown, WhenDown.next);
    });

    testWidgets('typed changes are not lost to Esc, and "by country" waits for them', (tester) async {
      final core = _GroupCore();
      final state = _state(core);
      await pumpApp(tester, state, 'ru', desktop);
      await open(tester);
      // Nothing changed: by country asks the core at once and shows its groups.
      await tester.tap(find.byKey(const Key('groups-by-country')));
      await afterAction(tester);
      expect(core.byCountry, 1);
      expect(find.widgetWithText(TextField, 'Нидерланды'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('group-name-$_pl')), 'PL');
      await tester.pump();
      expect(
        tester.widget<OutlinedButton>(find.byKey(const Key('groups-by-country'))).onPressed,
        isNull,
        reason: 'it would throw the typed changes away',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('unsaved-keep')));
      await settle(tester);
      expect(find.byKey(const Key('groups-save')), findsOneWidget);
      // Close asks too: it is not Cancel.
      await tester.tap(find.byKey(const Key('groups-close')));
      await settle(tester);
      expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
    });

    testWidgets('a phone chooses "when down" from two full-size choices', (tester) async {
      final state = _state(_GroupCore());
      await pumpApp(tester, state, 'ru', phone);
      await open(tester);
      expect(find.byType(SegmentedButton<WhenDown>), findsNothing);
      expect(find.byType(RadioListTile<WhenDown>), findsWidgets);
      expect(find.text('Группы'), findsOneWidget, reason: 'a short title beside Save');
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('on Windows a country goes by its code, and the core\'s English name is translated', (tester) async {
    showFlagEmoji = false;
    final groups = routeGroupsJson();
    groups.first['label'] = 'Poland';
    final state = _state(_GroupCore(), groups: groups);
    await pumpApp(tester, state, 'ru', desktop);
    expect(find.text('🇵🇱'), findsNothing);
    expect(find.text('PL'), findsOneWidget);
    expect(find.textContaining('Польша'), findsOneWidget);
    expect(find.textContaining('Poland'), findsNothing);
    final l = await AppLocalizations.delegate.load(const Locale('de'));
    expect(groupName(RouteGroup.fromJson(groups.first), l), 'Polen');
    expect(groupLabel(RouteGroup.fromJson({...groups.first, 'label': 'Мои польские'}), 'de'), 'Мои польские');
  });

  testWidgets('the route picker offers the groups', (tester) async {
    String? route, group;
    final groups = [for (final g in routeGroupsJson()) RouteGroup.fromJson(g)];
    final routes = CoreStatus.fromJson(statusJson()).routes;
    Widget picker(String chosen) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Scaffold(
        body: Center(
          child: RoutePicker(
            routes: routes,
            value: '',
            onChanged: (v) => route = v,
            groups: groups,
            group: chosen,
            onGroup: (g) => group = g,
          ),
        ),
      ),
    );
    await tester.pumpWidget(picker(''));
    await tester.tap(find.byType(RoutePicker));
    await settle(tester);
    expect(find.text('Group: 🇩🇪 Германия'), findsOneWidget);
    await tester.tap(find.text('Group: 🇵🇱 Польша'));
    await settle(tester);
    expect(group, _pl);
    expect(route, isNull);
    await tester.pumpWidget(picker(_pl));
    // The menu has faded out.
    await tester.pump(const Duration(milliseconds: 500));
    // The picker says that it is a group (RoutePicker shows groupPickItem).
    expect(find.text('Group: 🇵🇱 Польша'), findsOneWidget);
    // The menu marks the current choice.
    await tester.tap(find.byType(RoutePicker));
    await settle(tester);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });
}

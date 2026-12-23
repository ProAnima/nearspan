import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/ui/common.dart' show PaCard;
import 'package:nearspan/ui/settings_screen.dart';

import 'fixtures.dart';
import 'screens_test.dart' show FakeCore, desktop, pumpApp, settle;

/// Keeps the settings the app saves instead of sending them to a core.
class _SavingCore extends FakeCore {
  LocalSettings? saved;

  @override
  Future<LocalSettings> updateSettings(LocalSettings next) async => saved = next;
}

void main() {
  test('route reports to the server are on unless the core says off', () {
    expect(LocalSettings.fromJson(settingsJson()).serverReports, isTrue);
    expect(LocalSettings.fromJson({...settingsJson(), 'server_reports': false}).serverReports, isFalse);
    final off = LocalSettings.fromJson(settingsJson()).copyWith(serverReports: false);
    expect(off.toJson()['server_reports'], isFalse);
    expect(LocalSettings.fromJson(off.toJson()).serverReports, isFalse);
  });

  testWidgets('the switch next to the statistics turns the route reports off', (tester) async {
    final core = _SavingCore();
    final state = AppState(core, autostart: const NoAutostart(), windowsAccount: r'HOME-PC\Анна')
      ..status = CoreStatus.fromJson(statusJson())
      ..settings = LocalSettings.fromJson(settingsJson())
      ..mesh = MeshInfo.fromJson(meshJson());
    await pumpApp(tester, state, 'ru', desktop);
    await tester.tap(find.byIcon(Icons.tune_rounded).first);
    await settle(tester);

    const label = 'Сообщать серверу о работе подключения';
    final page = find.descendant(of: find.byType(SettingsScreen), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text(label), 200, scrollable: page);
    expect(find.textContaining('Раз в 15 минут устройство сообщает серверу Relay'), findsOneWidget);
    // It sits right after the usage statistics switch, in Privacy.
    expect(
      tester.getTopLeft(find.text('Отправлять статистику использования')).dy,
      lessThan(tester.getTopLeft(find.text(label)).dy),
    );
    final card = find.ancestor(of: find.text(label), matching: find.byType(PaCard)).first;
    expect(find.descendant(of: card, matching: find.text('Конфиденциальность')), findsOneWidget);

    final row = find.ancestor(of: find.text(label), matching: find.byType(Row)).first;
    final toggle = find.descendant(of: row, matching: find.byType(Switch));
    expect(tester.widget<Switch>(toggle).value, isTrue);
    await tester.ensureVisible(toggle);
    await tester.pump();
    await tester.tap(toggle);
    await tester.pump();
    expect(core.saved?.serverReports, isFalse);
    expect(core.saved?.toJson()['server_reports'], isFalse);
    expect(tester.takeException(), isNull);
  });

  // ProAnima Brand stat-consent: nothing goes before the person answers; the
  // question comes once, with two equal answers, and the answer is kept.
  test('statistics are off until the person agrees', () {
    expect(const LocalSettings().statsAsked, isFalse);
    expect(LocalSettings.fromJson(const {}).statsAsked, isFalse);
    final yes = const LocalSettings().copyWith(statisticsAsked: '2026-12-16', statisticsEnabled: true);
    expect(yes.toJson()['statistics.asked'], '2026-12-16');
    expect(yes.toJson()['statistics.enabled'], isTrue);
    expect(yes.toJson().containsKey('no_stats'), isFalse, reason: 'the brand keys only (set-keys)');
    expect(LocalSettings.fromJson(yes.toJson()).statsOn, isTrue);
    // What a core up to 0.7 sends.
    expect(LocalSettings.fromJson(const {'stats_asked': true}).statsOn, isTrue);
    expect(LocalSettings.fromJson(const {'stats_asked': true, 'no_stats': true}).statsOn, isFalse);
    expect(LocalSettings.fromJson(const {'no_stats': false}).statsAsked, isFalse);
  });

  for (final (answer, key) in [(false, 'consent-no'), (true, 'consent-yes')]) {
    testWidgets('the statistics question is asked once: ${answer ? 'yes' : 'no'}', (tester) async {
      final core = _SavingCore();
      final state = AppState(core, autostart: const NoAutostart())
        ..status = CoreStatus.fromJson(statusJson())
        ..settings = LocalSettings.fromJson({...settingsJson(), 'statistics.asked': ''})
        ..settingsLoaded = true
        ..mesh = MeshInfo.fromJson(meshJson());
      await pumpApp(tester, state, 'ru', desktop);
      expect(find.text('Помочь улучшить Nearspan?'), findsOneWidget);
      expect(find.textContaining('Проверка обновлений работает отдельно'), findsOneWidget);
      expect(find.byIcon(Icons.tune_rounded), findsNothing, reason: 'the app waits for the answer');
      await tester.tap(find.byKey(Key(key)));
      await settle(tester);
      expect(core.saved?.statisticsAsked, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
      expect(core.saved?.statisticsEnabled, answer);
      expect(find.text('Помочь улучшить Nearspan?'), findsNothing);
      expect(find.byIcon(Icons.tune_rounded), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}

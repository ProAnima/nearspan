import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/models.dart';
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
    // It sits right after the usage statistics switch.
    expect(tester.getTopLeft(find.text('Анонимная статистика')).dy, lessThan(tester.getTopLeft(find.text(label)).dy));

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
}

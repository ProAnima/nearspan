import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/core_client.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/ui/settings_screen.dart';

import 'fixtures.dart';
import 'screens_test.dart' show FakeCore, afterAction, desktop, phone, pumpApp, settle;

/// A core that keeps what Settings asked of it, and refuses settings when
/// [refuse] is set.
class _SettingsCore extends FakeCore {
  final removedRoutes = <String>[];
  final removedSubscriptions = <String>[];
  CoreException? refuse;

  @override
  Future<void> removeRoute(String id) async => removedRoutes.add(id);

  @override
  Future<void> removeSubscription(String url) async => removedSubscriptions.add(url);

  @override
  Future<LocalSettings> updateSettings(LocalSettings next) async {
    final error = refuse;
    if (error != null) throw error;
    return next;
  }

  @override
  Future<String> debugLog({int lines = 400}) async => throw const SocketException('refused');
}

AppState _state(_SettingsCore core) => AppState(core, autostart: const NoAutostart(), windowsAccount: r'HOME-PC\Анна')
  ..status = CoreStatus.fromJson(statusJson(mode: 'primary'))
  ..settings = LocalSettings.fromJson(settingsJson())
  ..settingsLoaded = true
  ..mesh = MeshInfo.fromJson(meshJson());

Finder get _page => find.descendant(of: find.byType(SettingsScreen), matching: find.byType(Scrollable)).first;

Future<void> _openSettings(WidgetTester tester, AppState state, Size size, {String lang = 'ru'}) async {
  await pumpApp(tester, state, lang, size);
  await tester.tap(size == desktop ? find.byIcon(Icons.tune_rounded).first : find.byIcon(Icons.tune_rounded).last);
  await settle(tester);
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(target, 300, scrollable: _page);
  await tester.ensureVisible(target);
  await tester.pump();
}

void main() {
  testWidgets('removing an own route asks first; Cancel keeps it', (tester) async {
    final core = _SettingsCore();
    await _openSettings(tester, _state(core), desktop);
    const name = 'Мой VLESS · белый список';
    await _scrollTo(tester, find.text(name));
    final row = find.ancestor(of: find.text(name), matching: find.byType(Row)).first;
    final remove = find.descendant(of: row, matching: find.byTooltip('Удалить маршрут'));

    await tester.tap(remove);
    await settle(tester);
    expect(find.text('Удалить маршрут «$name»?'), findsOneWidget);
    expect(find.text('Ссылку и пароль не вернуть — маршрут придётся добавить заново.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('remove-cancel')));
    await settle(tester);
    expect(find.byKey(const Key('route-remove-dialog')), findsNothing);
    expect(core.removedRoutes, isEmpty);

    await tester.tap(remove);
    await settle(tester);
    await tester.tap(find.byKey(const Key('remove-confirm')));
    await afterAction(tester);
    expect(core.removedRoutes, ['u-0a1b2c3d4e']);
  });

  testWidgets('removing a subscription says how many routes go with it', (tester) async {
    final core = _SettingsCore();
    await _openSettings(tester, _state(core), desktop);
    await _scrollTo(tester, find.text('sub.example.net'));
    final row = find.ancestor(of: find.text('sub.example.net'), matching: find.byType(Row)).first;
    await tester.tap(find.descendant(of: row, matching: find.byTooltip('Удалить подписку')));
    await settle(tester);
    expect(find.byKey(const Key('subscription-remove-dialog')), findsOneWidget);
    expect(find.text('1 маршрут из неё тоже пропадёт.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('remove-confirm')));
    await afterAction(tester);
    expect(core.removedSubscriptions, ['https://sub.example.net/s/abc']);
  });

  testWidgets('on a phone a route keeps its whole title and its actions are named in one menu', (tester) async {
    final core = _SettingsCore();
    await _openSettings(tester, _state(core), phone);
    const name = 'Мой VLESS · белый список';
    await _scrollTo(tester, find.text(name));
    final row = find.ancestor(of: find.text(name), matching: find.byType(Row)).first;
    expect(find.descendant(of: row, matching: find.byTooltip('Поделиться')), findsNothing);
    // The field takes the whole width, the button goes under it.
    final field = tester.getRect(find.byKey(const Key('custom-routes-input')));
    final add = tester.getRect(find.byKey(const Key('custom-routes-add')));
    expect(add.top, greaterThan(field.bottom));

    await tester.tap(find.descendant(of: row, matching: find.byKey(const Key('route-row-menu'))));
    await settle(tester);
    expect(find.text('Для чего маршрут'), findsOneWidget);
    expect(find.text('Поделиться'), findsOneWidget);
    expect(find.text('Удалить маршрут'), findsOneWidget);
    await tester.tap(find.text('Удалить маршрут'));
    await settle(tester);
    expect(find.byKey(const Key('route-remove-dialog')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a switch whose change failed says why under it', (tester) async {
    final core = _SettingsCore()..refuse = CoreException('settings are locked');
    await _openSettings(tester, _state(core), desktop);
    final row = find.ancestor(of: find.text('Kill switch'), matching: find.byType(Row)).first;
    await _scrollTo(tester, row);
    await tester.tap(find.descendant(of: row, matching: find.byType(Switch)));
    await afterAction(tester);
    expect(find.text('Не получилось: settings are locked'), findsOneWidget);
  });

  testWidgets('the debug log says in words that the service is silent; nothing to copy', (tester) async {
    await _openSettings(tester, _state(_SettingsCore()), desktop);
    final open = find.byKey(const Key('settings-debug-log'));
    await _scrollTo(tester, open);
    expect(find.text('Технический журнал'), findsOneWidget);
    await tester.tap(open);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('log-unavailable')), findsOneWidget);
    expect(find.textContaining('Служба Nearspan не отвечает'), findsOneWidget);
    expect(tester.widget<ButtonStyleButton>(find.byKey(const Key('log-copy'))).onPressed, isNull);
    expect(find.byTooltip('Обновить'), findsOneWidget);
  });

  testWidgets('on a phone the language is one row that opens the list', (tester) async {
    await _openSettings(tester, _state(_SettingsCore()), phone);
    expect(find.text('Deutsch'), findsNothing, reason: 'no row of chips');
    await tester.tap(find.byKey(const Key('settings-language')));
    await settle(tester);
    expect(find.byKey(const Key('language-picker')), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('العربية'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the tour starts again from under its switch; there is no card for it', (tester) async {
    await _openSettings(tester, _state(_SettingsCore()), desktop);
    expect(find.byKey(const Key('settings-tour-again')), findsOneWidget);
    expect(find.text('Знакомство с приложением'), findsNothing);
  });

  testWidgets('the relay card names this device and keeps the id small', (tester) async {
    final state = _state(_SettingsCore())
      ..enrollment = EnrollmentInfo.fromJson({
        'panel_base': 'https://relay.example.com',
        'device_id': 'dev_0123456789abcdef',
      });
    await _openSettings(tester, state, desktop);
    final id = find.byKey(const Key('relay-device-id'));
    await _scrollTo(tester, id);
    expect(find.text('Nearspan Relay'), findsWidgets);
    expect(find.textContaining('Это устройство: '), findsOneWidget);
    expect(tester.widget<SelectableText>(id).data, contains('dev_0123456789abcdef'));
  });
}

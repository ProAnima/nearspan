import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Locale;
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/core_client.dart';
import 'package:nearspan/core/locale_controller.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/core/tray.dart';

import 'fixtures.dart';

CoreStatus status({bool connected = true, bool wanted = false, String mode = 'primary', bool blocking = false}) =>
    CoreStatus.fromJson({...statusJson(connected: connected, wanted: wanted, mode: mode), 'blocking': blocking});

void main() {
  test('the tray colour follows the VPN', () {
    expect(trayStateFor(status(), coreDown: false), TrayState.on);
    expect(trayStateFor(status(mode: 'reserve'), coreDown: false), TrayState.on);
    expect(trayStateFor(status(mode: 'reconnecting'), coreDown: false), TrayState.connecting);
    expect(trayStateFor(status(connected: false, wanted: true), coreDown: false), TrayState.connecting);
    expect(trayStateFor(status(connected: false, wanted: true, blocking: true), coreDown: false), TrayState.blocked);
    expect(trayStateFor(status(connected: false), coreDown: false), TrayState.off);
    expect(trayStateFor(null, coreDown: false), TrayState.off);
    expect(trayStateFor(status(), coreDown: true), TrayState.blocked);
  });

  test('the tray menu speaks the app language and toggles the VPN', () {
    final state = AppState(
      CoreClient(base: Uri.parse('http://127.0.0.1:1'), tokenFile: File('missing')),
      autostart: const NoAutostart(),
      windowsAccount: '',
    )..status = status();
    final locale = LocaleController(File('${Directory.systemTemp.path}/pa-tray-test.json'))..locale = const Locale('ru');
    final tray = TrayController(state, locale);

    var d = tray.describe(DateTime.now());
    expect(d['state'], 'on');
    expect((d['tooltip'] as String).length, lessThanOrEqualTo(127));
    expect(d['tooltip'], startsWith('Nearspan\n'));
    final items = (d['items'] as List).cast<Map<String, Object>>();
    expect(items.map((i) => i['label']), containsAll(['Отключить', 'Открыть Nearspan']));

    state.status = status(connected: false);
    d = tray.describe(DateTime.now());
    expect(d['state'], 'off');
    expect((d['items'] as List).cast<Map<String, Object>>().map((i) => i['label']), contains('Подключить'));

    state.error = 'core-not-running';
    d = tray.describe(DateTime.now());
    expect(d['state'], 'blocked');
    final toggle = (d['items'] as List).cast<Map<String, Object>>().firstWhere((i) => i['id'] == 1);
    expect(toggle['enabled'], false, reason: 'nothing to toggle without the core');
  });

  test('without a relay the tray connects through own routes', () {
    final state = AppState(
      CoreClient(base: Uri.parse('http://127.0.0.1:1'), tokenFile: File('missing')),
      autostart: const NoAutostart(),
      windowsAccount: '',
    )..status = CoreStatus.fromJson({...statusJson(enrolled: false, connected: false), 'can_connect': true});
    final locale = LocaleController(File('${Directory.systemTemp.path}/pa-tray-test.json'))..locale = const Locale('en');
    var toggle = (TrayController(state, locale).describe(DateTime.now())['items'] as List)
        .cast<Map<String, Object>>()
        .firstWhere((i) => i['id'] == 1);
    expect(toggle['enabled'], true);
    state.status = CoreStatus.fromJson({...statusJson(enrolled: false, connected: false), 'can_connect': false});
    toggle = (TrayController(state, locale).describe(DateTime.now())['items'] as List)
        .cast<Map<String, Object>>()
        .firstWhere((i) => i['id'] == 1);
    expect(toggle['enabled'], false, reason: 'nothing to connect through');
  });

  test('a ready update is offered in the tray', () {
    final state = AppState(
      CoreClient(base: Uri.parse('http://127.0.0.1:1'), tokenFile: File('missing')),
      autostart: const NoAutostart(),
      windowsAccount: '',
    )
      ..status = status()
      ..update = UpdateInfo.fromJson({'state': 'ready', 'latest': '0.1.2', 'enabled': true});
    final locale = LocaleController(File('${Directory.systemTemp.path}/pa-tray-test.json'))..locale = const Locale('en');
    final d = TrayController(state, locale).describe(DateTime.now());
    final items = (d['items'] as List).cast<Map<String, Object>>();
    expect(items.where((i) => i['id'] == 4).single['label'], 'Install update 0.1.2');
    expect(d['tooltip'], contains('0.1.2'));
  });

  test('autostart starts in the tray', () {
    final a = WindowsAutostart(exe: r'C:\Program Files\Nearspan\nearspan.exe');
    expect(a.command, r'"C:\Program Files\Nearspan\nearspan.exe" --tray');
  });
}

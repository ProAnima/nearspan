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
  test('the tray state follows the VPN', () {
    expect(trayStateFor(status(), coreDown: false), TrayState.on);
    expect(trayStateFor(status(mode: 'reserve'), coreDown: false), TrayState.on);
    expect(trayStateFor(status(mode: 'reconnecting'), coreDown: false), TrayState.connecting);
    expect(trayStateFor(status(connected: false, wanted: true), coreDown: false), TrayState.connecting);
    expect(trayStateFor(status(connected: false, wanted: true, blocking: true), coreDown: false), TrayState.blocked);
    expect(trayStateFor(status(connected: false), coreDown: false), TrayState.off);
    final taken = CoreStatus.fromJson({...statusJson(), 'route_taken_by': 'throne-tun'});
    expect(trayStateFor(taken, coreDown: false), TrayState.blocked, reason: 'another VPN carries the traffic');
    expect(trayStateFor(null, coreDown: false), TrayState.off);
    expect(trayStateFor(status(), coreDown: true), TrayState.blocked);
  });

  test('each state takes the brand mark of its meaning', () {
    // ProAnima Brand, sys-state: the shape carries the meaning.
    expect({for (final s in TrayState.values) s: s.mark}, {
      TrayState.on: TrayMark.live,
      TrayState.connecting: TrayMark.working,
      TrayState.blocked: TrayMark.error,
      TrayState.off: TrayMark.offline,
    });
    // sys-overlay: only an error and no connection while one is wanted.
    expect({for (final s in TrayState.values) s: s.overlay}, {
      TrayState.on: null,
      TrayState.connecting: TrayMark.working,
      TrayState.blocked: TrayMark.error,
      TrayState.off: null,
    });
  });

  test('every mark and overlay has its icons', () {
    for (final mark in TrayMark.values) {
      for (final theme in ['', '-light']) {
        expect(File('assets/tray/${mark.name}$theme.ico').existsSync(), true, reason: '${mark.name}$theme.ico');
      }
    }
    // The turning arc: kTrayTurnFrames in windows/runner/flutter_window.cpp.
    for (var n = 0; n < 8; n++) {
      for (final theme in ['', '-light']) {
        expect(File('assets/tray/working-$n$theme.ico').existsSync(), true, reason: 'working-$n$theme.ico');
      }
    }
    for (final s in TrayState.values) {
      final overlay = s.overlay;
      if (overlay != null) expect(File('assets/tray/overlay/${overlay.name}.ico').existsSync(), true);
    }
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
    expect(d['mark'], 'live');
    expect(d['overlay'], '');
    expect((d['tooltip'] as String).length, lessThanOrEqualTo(127));
    expect(d['tooltip'], startsWith('Nearspan\n'));
    final items = (d['items'] as List).cast<Map<String, Object>>();
    expect(items.map((i) => i['label']), containsAll(['Отключить', 'Открыть Nearspan']));

    state.status = status(connected: false);
    d = tray.describe(DateTime.now());
    expect(d['state'], 'off');
    expect(d['mark'], 'offline');
    expect(d['overlay'], '');
    expect((d['items'] as List).cast<Map<String, Object>>().map((i) => i['label']), contains('Подключить'));

    state.error = 'core-not-running';
    d = tray.describe(DateTime.now());
    expect(d['state'], 'blocked');
    expect(d['mark'], 'error');
    expect(d['overlay'], 'error');
    // The screen reader names the overlay as the menu's first line does.
    expect(d['overlayLabel'], startsWith('Nearspan: '));
    expect(d['overlayLabel'], endsWith((d['items'] as List).cast<Map<String, Object>>().first['label'] as String));
    final toggle = (d['items'] as List).cast<Map<String, Object>>().firstWhere((i) => i['id'] == 1);
    expect(toggle['enabled'], false, reason: 'nothing to toggle without the core');
  });

  test('a core that stopped answering is not shown as protected', () {
    var now = DateTime(2026, 12, 18, 9, 0);
    final state = AppState(
      CoreClient(base: Uri.parse('http://127.0.0.1:1'), tokenFile: File('missing')),
      autostart: const NoAutostart(),
      windowsAccount: '',
      now: () => now,
    )..status = status();
    state.statusAt = now;
    final locale = LocaleController(File('${Directory.systemTemp.path}/pa-tray-test.json'))..locale = const Locale('en');
    final tray = TrayController(state, locale);

    // One late answer is not an outage: the tray keeps the last state.
    state.statusError = 'core-timeout';
    now = now.add(const Duration(seconds: 2));
    expect(tray.describe(now)['state'], 'on');

    now = now.add(AppState.coreSilence);
    final d = tray.describe(now);
    expect(d['state'], 'blocked');
    final items = (d['items'] as List).cast<Map<String, Object>>();
    expect(items.first['label'], 'The Nearspan service does not answer');
    expect(items.firstWhere((i) => i['id'] == 1)['enabled'], false);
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

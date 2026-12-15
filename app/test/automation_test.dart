import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/core/tray.dart';
import 'package:nearspan/ui/trusted_wifi.dart';

import 'fixtures.dart';
import 'screens_test.dart' show FakeCore, pumpApp, settle, afterAction;

/// A core that keeps the settings it is sent and the quick mode it is asked
/// for.
class _AutoCore extends FakeCore {
  final modes = <String>[];
  final saved = <LocalSettings>[];
  Map<String, dynamic> current = statusJson(mode: 'primary');

  @override
  Future<CoreStatus> setMode(String mode) async {
    modes.add(mode);
    current = {...current, 'mode': mode};
    return CoreStatus.fromJson(current);
  }

  @override
  Future<LocalSettings> updateSettings(LocalSettings next) async {
    saved.add(next);
    return LocalSettings.fromJson({...settingsJson(), ...next.toJson()});
  }

  @override
  Future<CoreStatus> status() async => CoreStatus.fromJson(current);
}

AppState _state(_AutoCore core) {
  final s = AppState(core, autostart: const NoAutostart(), windowsAccount: r'PC\me');
  s.status = CoreStatus.fromJson(core.current);
  s.settings = LocalSettings.fromJson(settingsJson());
  s.settingsLoaded = true;
  return s;
}

Future<void> _openSettingsAt(WidgetTester tester, Finder target) async {
  await tester.tap(find.byIcon(Icons.tune_rounded).first);
  await settle(tester);
  await tester.dragUntilVisible(target, find.byType(ListView).last, const Offset(0, -300));
  await tester.pump();
  // In the middle of the page, clear of the header above it.
  await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  tearDown(() {
    debugNeedsLocation = null;
    locationState = () async => 'denied';
  });

  testWidgets('home switches the quick mode for this session', (tester) async {
    final core = _AutoCore();
    final s = _state(core);
    await pumpApp(tester, s, 'en', const Size(1264, 900));
    expect(find.text('Mode: rules'), findsOneWidget);
    // The home cards rise in one after another: let them stand.
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.byKey(const Key('quick-mode')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('all through the VPN').last);
    await afterAction(tester);
    expect(core.modes, ['global']);
    expect(find.text('Mode: all through the VPN'), findsOneWidget);
  });

  testWidgets('home says the VPN is paused by a trusted network, and offers Connect', (tester) async {
    // A pause keeps the intent: wanted, not connected.
    final core = _AutoCore()
      ..current = {
        ...statusJson(mode: 'primary', connected: false),
        'wanted': true,
        'trusted_network': 'Home',
        'wifi': 'Home',
      };
    final s = _state(core);
    await pumpApp(tester, s, 'en', const Size(1264, 900));
    expect(find.text('Paused'), findsOneWidget);
    expect(find.textContaining('Trusted network Home'), findsOneWidget);
    expect(find.textContaining('Retrying'), findsNothing, reason: 'a pause is not a failure');
    expect(s.status!.active, isFalse, reason: 'the button connects: the press wins until the network changes');
    final tray = trayStateFor(s.status, coreDown: false);
    expect(tray, TrayState.off);
  });

  testWidgets('all direct says everywhere that the VPN does not protect', (tester) async {
    final core = _AutoCore()..current = {...statusJson(mode: 'primary'), 'mode': 'direct'};
    final s = _state(core);
    await pumpApp(tester, s, 'en', const Size(1264, 900));
    expect(find.text('All direct'), findsOneWidget);
    expect(find.textContaining('The VPN does not protect'), findsOneWidget);
    expect(find.text('Protected'), findsNothing);
    expect(trayStateFor(s.status, coreDown: false), TrayState.off);
  });

  testWidgets('with no network saved "Add a network by name" follows "More" with no gap', (tester) async {
    final s = _state(_AutoCore());
    await pumpApp(tester, s, 'en', const Size(1264, 900));
    await _openSettingsAt(tester, find.byKey(const Key('trusted-add')));
    final more = tester.getRect(find.byKey(const Key('trusted-more')));
    final add = tester.getRect(find.byKey(const Key('trusted-add')));
    expect(add.top - more.bottom, 0, reason: '$more, $add');

    // Opened, "More" has its text, and a gap before the button.
    await tester.tap(find.byKey(const Key('trusted-more')));
    await settle(tester);
    final text = tester.getRect(find.byKey(const Key('trusted-more')));
    expect(tester.getRect(find.byKey(const Key('trusted-add'))).top - text.bottom, greaterThan(10));
  });

  testWidgets('an open network is said, and never offered to trust', (tester) async {
    final core = _AutoCore()..current = {...statusJson(mode: 'primary'), 'wifi': 'Cafe', 'wifi_open': true};
    final s = _state(core);
    await pumpApp(tester, s, 'en', const Size(1264, 900));
    await _openSettingsAt(tester, find.byKey(const Key('trusted-add')));
    expect(find.textContaining('“Cafe” has no password'), findsOneWidget);
    expect(find.byKey(const Key('trusted-add-current')), findsNothing);
  });

  testWidgets("Android's lockdown is said: no pause on trusted networks", (tester) async {
    final core = _AutoCore()..current = {...statusJson(mode: 'primary'), 'wifi': 'Home', 'wifi_lockdown': true};
    final s = _state(core);
    s.settings = s.settings.copyWith(trustedWifi: ['Home']);
    await pumpApp(tester, s, 'en', const Size(1264, 900));
    await _openSettingsAt(tester, find.byKey(const Key('trusted-add')));
    expect(find.textContaining('Block connections without VPN'), findsOneWidget);
  });

  testWidgets('Settings adds and removes trusted networks, the current one with a tap', (tester) async {
    final core = _AutoCore()..current = {...statusJson(mode: 'primary'), 'wifi': 'Office'};
    final s = _state(core);
    await pumpApp(tester, s, 'en', const Size(1264, 900));
    await _openSettingsAt(tester, find.byKey(const Key('trusted-add')));

    await tester.tap(find.byKey(const Key('trusted-add')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byKey(const Key('trusted-name')), '  Home  ');
    await tester.tap(find.byKey(const Key('trusted-name-add')));
    await afterAction(tester);
    expect(core.saved.last.trustedWifi, ['Home']);

    await tester.tap(find.byKey(const Key('trusted-add-current')));
    await afterAction(tester);
    expect(core.saved.last.trustedWifi, ['Home', 'Office']);
    expect(find.text('Office · you are here'), findsOneWidget);

    // A name already in the list is said in the window, not dropped.
    await tester.tap(find.byKey(const Key('trusted-add')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byKey(const Key('trusted-name')), 'Home');
    await tester.tap(find.byKey(const Key('trusted-name-add')));
    await tester.pump();
    expect(find.text('This network is already in the list'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('unsaved-discard')));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.byKey(const Key('trusted-name-dialog')), findsNothing);

    await tester.tap(find.byTooltip('Remove Home'));
    await afterAction(tester);
    expect(core.saved.last.trustedWifi, ['Office']);
  });

  testWidgets('on a trusted network the card says the VPN is paused', (tester) async {
    final core = _AutoCore()
      ..current = {...statusJson(connected: false, wanted: true), 'wifi': 'Home', 'trusted_network': 'Home'};
    final s = _state(core);
    s.settings = s.settings.copyWith(trustedWifi: ['Home']);
    await pumpApp(tester, s, 'en', const Size(1264, 900));
    await _openSettingsAt(tester, find.byKey(const Key('trusted-add')));
    expect(find.text('Home · VPN paused'), findsOneWidget);
    expect(find.textContaining('Anyone who knows the password'), findsNothing);
    await tester.tap(find.byKey(const Key('trusted-more')));
    await tester.pump();
    expect(find.textContaining('Anyone who knows the password'), findsOneWidget);
  });

  testWidgets('Android explains the location permission before the first network', (tester) async {
    debugNeedsLocation = true;
    locationState = () async => 'denied';
    var asked = 0;
    requestLocation = () async {
      asked++;
      return 'granted';
    };
    final core = _AutoCore();
    final s = _state(core);
    await pumpApp(tester, s, 'en', const Size(1264, 900));
    await _openSettingsAt(tester, find.byKey(const Key('trusted-add')));
    await tester.tap(find.byKey(const Key('trusted-add')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byKey(const Key('trusted-name')), 'Home');
    await tester.tap(find.byKey(const Key('trusted-name-add')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('location-reason')), findsOneWidget);
    expect(asked, 0, reason: 'the system asks only after the reason');

    // Outside the window nothing happens (brand dlg rules).
    await tester.tapAt(const Offset(5, 5));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('location-reason')), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await afterAction(tester);
    expect(asked, 1);
    expect(core.saved.last.trustedWifi, ['Home']);
    // Only while in use: the card says what that means.
    expect(find.textContaining('Location is allowed only while the app is open'), findsOneWidget);

    // The next network does not bring the reason back.
    await tester.tap(find.byKey(const Key('trusted-add')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byKey(const Key('trusted-name')), 'Office');
    await tester.tap(find.byKey(const Key('trusted-name-add')));
    await afterAction(tester);
    expect(find.byKey(const Key('location-reason')), findsNothing);
    expect(asked, 1);
    expect(core.saved.last.trustedWifi, ['Home', 'Office']);
  });

  testWidgets('declining the reason adds nothing', (tester) async {
    debugNeedsLocation = true;
    var asked = 0;
    requestLocation = () async {
      asked++;
      return 'always';
    };
    final core = _AutoCore();
    await pumpApp(tester, _state(core), 'en', const Size(1264, 900));
    await _openSettingsAt(tester, find.byKey(const Key('trusted-add')));
    await tester.tap(find.byKey(const Key('trusted-add')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byKey(const Key('trusted-name')), 'Home');
    await tester.tap(find.byKey(const Key('trusted-name-add')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Not now'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(asked, 0);
    expect(core.saved, isEmpty);
  });

  testWidgets('a name typed by mistake is kept: closing asks first, a name too long is said', (tester) async {
    final core = _AutoCore();
    await pumpApp(tester, _state(core), 'en', const Size(1264, 900));
    await _openSettingsAt(tester, find.byKey(const Key('trusted-add')));
    await tester.tap(find.byKey(const Key('trusted-add')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byKey(const Key('trusted-name')), 'Очень длинное имя сети Wi-Fi дома');
    await tester.tap(find.byKey(const Key('trusted-name-add')));
    await tester.pump();
    expect(find.text('A Wi-Fi name is at most 32 bytes long'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('unsaved-discard')));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.byKey(const Key('trusted-name-dialog')), findsNothing);
    expect(core.saved, isEmpty);
  });

  test('a Wi-Fi name is measured in UTF-8 bytes', () {
    expect(utf8Length('Home'), 4);
    expect(utf8Length('Дом'), 6);
    expect(utf8Length('家'), 3);
    expect(utf8Length('😀'), 4);
  });
}

import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/core_client.dart';
import 'package:nearspan/core/locale_controller.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/core/system_restart.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/main.dart';
import 'package:nearspan/theme/tokens.dart';
import 'package:nearspan/ui/common.dart';
import 'package:nearspan/ui/share_dialog.dart';

import 'fixtures.dart';

/// A core nothing listens behind, except for sharing a route: that is
/// answered from fixtures (a route with a short link, a subscription with a
/// long one and a dense code), or with [shareAnswer].
class FakeCore extends CoreClient {
  FakeCore() : super(base: Uri.parse('http://127.0.0.1:1'), tokenFile: File('missing'));

  /// What was asked to be shared: route ids and subscription URLs.
  final shared = <String>[];
  Future<ShareInfo> Function()? shareAnswer;

  /// What enrolling sent; [enrollError] makes it fail.
  final enrolls = <Map<String, Object>>[];
  CoreException? enrollError;

  /// The relay's answer to "Add device".
  Map<String, dynamic> issueAnswer = {
    'code': 'ABCD-EFGH',
    'expires_at': 1796000600,
    'display': 'ABCD-EFGH',
    'server': 'relay.example.com',
    'link': 'nearspan://enroll?server=relay.example.com&code=ABCD-EFGH&via=203.0.113.7:443',
  };

  @override
  Future<CoreStatus> enroll(
    String code, {
    required String server,
    List<String> via = const [],
    String name = '',
  }) async {
    enrolls.add({'code': code, 'server': server, 'via': via});
    final error = enrollError;
    if (error != null) throw error;
    return CoreStatus.fromJson(statusJson());
  }

  @override
  Future<EnrollCode> issueCode() async => EnrollCode.fromJson(issueAnswer);

  /// Routes asked to be pinned, in order; an empty id is "back to auto".
  final pins = <String>[];
  CoreException? pinFails;

  @override
  Future<void> pin(String routeId) async {
    if (pinFails != null) throw pinFails!;
    pins.add(routeId);
  }

  @override
  Future<void> unpin() async => pins.add('');

  @override
  Future<ShareInfo> share({String id = '', String subscription = ''}) async {
    shared.add(id.isNotEmpty ? id : subscription);
    final answer = shareAnswer;
    if (answer != null) return answer();
    return ShareInfo.fromJson(
      subscription.isNotEmpty
          ? shareJson(label: subscription, link: subscription, size: 97)
          : shareJson(label: id, link: shareRouteLink),
    );
  }
}

/// Restarts nothing, and says what the test wants.
class FakeRestart implements SystemRestart {
  FakeRestart({this.supported = true});
  @override
  final bool supported;
  bool mark = false, fails = false;
  int asked = 0, restarts = 0;

  @override
  Future<bool> needed() async {
    asked++;
    return mark;
  }

  @override
  Future<void> restart() async {
    restarts++;
    if (fails) throw Exception('shutdown: 5');
  }
}

/// State filled from fixtures; never talks to a core.
AppState fakeState({String mode = 'reserve', bool enrolled = true, SystemRestart? system}) {
  final s = AppState(
    FakeCore(),
    autostart: const NoAutostart(),
    windowsAccount: r'HOME-PC\Анна',
    system: system ?? FakeRestart(),
  );
  s.status = CoreStatus.fromJson(statusJson(mode: mode, enrolled: enrolled));
  s.settings = LocalSettings.fromJson(settingsJson());
  s.connections = connectionsJson().map(TrafficRecord.fromJson).toList();
  s.events = eventsJson().map(RouteEvent.fromJson).toList();
  s.mesh = MeshInfo.fromJson(meshJson());
  s.enrollment = EnrollmentInfo.fromJson({
    'panel_base': 'https://relay.example.com',
    'device_id': 'dev_0123456789abcdef',
  });
  s.rdp = RdpStatus.fromJson(rdpJson());
  s.paths['100.64.0.4'] = PathInfo.fromJson({'latency_ms': 12.4, 'direct': true});
  return s;
}

Future<void> pumpApp(WidgetTester tester, AppState state, String lang, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final locale = LocaleController(File('${Directory.systemTemp.path}/pa-ui-test.json'))..locale = Locale(lang);
  await tester.pumpWidget(NearspanApp(state: state, locale: locale));
  await tester.pump(const Duration(milliseconds: 500));
}

/// Lets an action of the app finish: the refresh after it reads the fake
/// core's token file, real I/O that fake time does not move.
Future<void> afterAction(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump();
  }
  await tester.pump(const Duration(seconds: 1));
}

/// Lets a section transition finish; the old page leaves on the next frame.
Future<void> settle(WidgetTester tester) async {
  await tester.pump(); // the tap's frame starts the transition
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(); // the old page leaves
}

const languages = ['ru', 'en', 'de', 'fr', 'es', 'pt', 'zh', 'ja', 'ko', 'hi', 'ar'];
const desktop = Size(1280, 800);
const phone = Size(390, 844);

void main() {
  testWidgets('first run asks for a server address and a connection key, not a config file', (tester) async {
    await pumpApp(tester, fakeState(enrolled: false), 'ru', desktop);
    await tester.tap(find.text('Дальше'));
    await settle(tester);
    // The choice: a relay, an own server or only a private network.
    expect(find.text('Как подключаться?'), findsOneWidget);
    await tester.tap(find.text('Сервер Nearspan Relay'));
    await settle(tester);
    expect(find.text('Адрес сервера'), findsOneWidget);
    expect(find.text('relay.example.com'), findsOneWidget);
    expect(find.text('Ключ подключения'), findsOneWidget);
    expect(find.text('XXXX-XXXX'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  /// The relay step of the first run, in English.
  Future<FakeCore> relayStep(WidgetTester tester) async {
    final state = fakeState(enrolled: false);
    await pumpApp(tester, state, 'en', desktop);
    await tester.tap(find.text('Next'));
    await settle(tester);
    await tester.tap(find.text('Nearspan Relay server'));
    await settle(tester);
    return state.core as FakeCore;
  }

  String fieldText(WidgetTester tester, String key) => tester.widget<TextField>(find.byKey(Key(key))).controller!.text;

  /// Presses "Add to relay" once the card has taken its new height, and
  /// lets the answer arrive.
  Future<void> connect(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Add to relay'));
    await afterAction(tester);
  }

  testWidgets('the server address and the key are both required', (tester) async {
    final core = await relayStep(tester);
    await connect(tester);
    expect(find.text('Enter the server address'), findsOneWidget);
    expect(find.text('Enter the connection key'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('enroll-server')), 'relay.example.com');
    await connect(tester);
    expect(find.text('Enter the server address'), findsNothing);
    expect(find.text('Enter the connection key'), findsOneWidget);
    expect(core.enrolls, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a link pasted into the key field fills both fields and keeps its ingress', (tester) async {
    final core = await relayStep(tester);
    await tester.enterText(
      find.byKey(const Key('enroll-key')),
      'nearspan://enroll?server=relay.example.com&code=abcd-efgh&via=203.0.113.7:443&via=not-an-address',
    );
    await tester.pump();
    expect(fieldText(tester, 'enroll-server'), 'relay.example.com');
    expect(fieldText(tester, 'enroll-key'), 'ABCD-EFGH');
    await connect(tester);
    expect(core.enrolls, [
      {
        'code': 'ABCD-EFGH',
        'server': 'https://relay.example.com',
        'via': ['203.0.113.7:443'],
      },
    ]);
  });

  testWidgets('"KEY@host" pasted into the server field fills both; another server drops the ingress', (tester) async {
    final core = await relayStep(tester);
    await tester.enterText(find.byKey(const Key('enroll-server')), 'abcd-efgh@relay.example.com:8443');
    await tester.pump();
    expect(fieldText(tester, 'enroll-server'), 'relay.example.com:8443');
    expect(fieldText(tester, 'enroll-key'), 'ABCD-EFGH');

    // A link's ingress leads to its own server only.
    await tester.enterText(
      find.byKey(const Key('enroll-key')),
      'nearspan://enroll?server=relay.example.com&code=ABCD-EFGH&via=203.0.113.7:443',
    );
    await tester.pump();
    await tester.enterText(find.byKey(const Key('enroll-server')), 'other.example.net');
    await connect(tester);
    expect(core.enrolls.single, {'code': 'ABCD-EFGH', 'server': 'https://other.example.net', 'via': <String>[]});
  });

  testWidgets('a wrong key and an unreachable server name the server typed', (tester) async {
    final core = await relayStep(tester);
    core.enrollError = CoreException('enrollment code is invalid or expired', status: 400, code: 'invalid_code');
    await tester.enterText(find.byKey(const Key('enroll-server')), 'relay.example.com');
    await tester.enterText(find.byKey(const Key('enroll-key')), 'ABCD-EFGH');
    await connect(tester);
    expect(find.textContaining('The connection key did not work on relay.example.com'), findsOneWidget);

    core.enrollError = CoreException('the panel is unavailable', status: 503, code: 'panel_unavailable');
    await connect(tester);
    expect(find.textContaining('Cannot reach relay.example.com'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('first run can start from an own server or a private network', (tester) async {
    await pumpApp(tester, fakeState(enrolled: false), 'en', desktop);
    await tester.tap(find.text('Next'));
    await settle(tester);
    await tester.tap(find.text('Own server'));
    await settle(tester);
    expect(find.text('Link, key or config'), findsOneWidget);
    await tester.tap(find.text('Back'));
    await settle(tester);
    await tester.tap(find.text('Only a private network'));
    await settle(tester);
    expect(find.text('Own Headscale'), findsOneWidget);
    expect(find.text('Tailscale'), findsWidgets);
    expect(find.text('Nearspan Relay'), findsNothing, reason: 'no relay yet: its network is not offered');
    expect(tester.takeException(), isNull);
  });

  // The introduction tour (lib/ui/tour.dart) opens a frame after the shell
  // asks for it, fades in and finds its places.
  Future<void> tourFrames(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
  }

  testWidgets('the introduction follows the first setup and can be skipped', (tester) async {
    final state = fakeState(enrolled: false);
    await pumpApp(tester, state, 'ru', desktop);
    expect(find.text('Добро пожаловать в Nearspan'), findsNothing, reason: 'the setup comes first');
    // The device is set up: the core says so, and the app replaces the setup.
    state.status = CoreStatus.fromJson(statusJson());
    state.notifyListeners();
    await tourFrames(tester);
    expect(find.text('Добро пожаловать в Nearspan'), findsOneWidget);
    expect(find.text('1 / 8'), findsOneWidget);
    await tester.tap(find.text('Пропустить'));
    await settle(tester);
    expect(find.text('Добро пожаловать в Nearspan'), findsNothing);
    expect(find.byKey(const Key('tour-next')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Settings show the introduction again: every section, then done', (tester) async {
    for (final size in [desktop, phone]) {
      await pumpApp(tester, fakeState(), 'en', size);
      expect(find.text('Welcome to Nearspan'), findsNothing, reason: 'not owed to a device set up before');
      final settings = find.byIcon(Icons.tune_rounded);
      await tester.tap(size.width >= 900 ? settings.first : settings.last);
      await settle(tester);
      // The card is the last one of a long page.
      final again = find.text('Show the introduction again');
      await tester.ensureVisible(again);
      await tester.pump();
      await tester.tap(again);
      await tourFrames(tester);
      expect(find.text('Welcome to Nearspan'), findsOneWidget, reason: '${size.width}');
      expect(find.text('Connect').evaluate().isNotEmpty || find.text('Disconnect').evaluate().isNotEmpty, isTrue,
          reason: 'the tour opens over the home screen');

      final next = find.byKey(const Key('tour-next'));
      for (final title in ['Connection', 'Routes', 'Devices', 'Exceptions', 'Activity', 'Settings', 'Ready to go']) {
        await tester.tap(next);
        await tourFrames(tester);
        expect(find.text(title), findsWidgets, reason: '$title at ${size.width}');
        // The card stands whole inside the window.
        final card = tester.getRect(find.ancestor(of: next, matching: find.byType(Material)).first);
        expect(card.left >= 0 && card.top >= 0 && card.right <= size.width && card.bottom <= size.height, isTrue,
            reason: '$title at ${size.width}: $card');
      }
      expect(find.byKey(const Key('tour-skip')), findsNothing, reason: 'the last card only ends the tour');
      await tester.tap(find.byKey(const Key('tour-back')));
      await tourFrames(tester);
      expect(find.text('8 / 8'), findsNothing);
      expect(find.text('7 / 8'), findsOneWidget);
      await tester.tap(next);
      await tourFrames(tester);
      await tester.tap(next);
      await settle(tester);
      expect(next, findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  // Asked how to reach it, a PC answers with the account to sign in as (the
  // row says what to type in Windows' prompt), or that it takes no
  // connections, or that the account has no password.
  testWidgets('a device row says how to sign in over Remote Desktop', (tester) async {
    Future<void> show(Map<String, dynamic> rdp, String lang) async {
      final state = fakeState();
      state.peers['100.64.0.4'] = PeerInfo.fromJson({'name': 'home-pc', 'os': 'windows', 'rdp': rdp});
      await pumpApp(tester, state, lang, desktop);
      await tester.tap(find.byIcon(Icons.desktop_windows_outlined).first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    await show({'supported': true, 'ready': true, 'user': r'HOME-PC\olga'}, 'en');
    expect(find.textContaining(r'Sign in as HOME-PC\olga'), findsOneWidget);
    await show({'supported': true, 'ready': false}, 'en');
    expect(find.textContaining('does not accept connections'), findsOneWidget);
    await show({'supported': true, 'ready': true, 'user': r'HOME-PC\olga', 'no_password': true}, 'ru');
    expect(find.textContaining('нет пароля'), findsOneWidget);
    await show({'supported': true, 'ready': true}, 'ru');
    expect(find.textContaining('учётная запись Windows того компьютера'), findsOneWidget);
  });

  testWidgets('devices screen offers to add a device once enrolled', (tester) async {
    await pumpApp(tester, fakeState(), 'en', desktop);
    await tester.tap(find.byIcon(Icons.desktop_windows_outlined).first);
    await settle(tester);
    expect(find.text('Add device'), findsOneWidget);
  });

  /// Opens "Add device" and returns what the copy buttons put on the
  /// clipboard.
  Future<List<String>> openAddDevice(WidgetTester tester, AppState state, Size size) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await pumpApp(tester, state, 'en', size);
    final wide = size.width >= 900;
    final devices = find.byIcon(Icons.desktop_windows_outlined);
    await tester.tap(wide ? devices.first : devices.last);
    await settle(tester);
    await tester.tap(find.text('Add device'));
    await afterAction(tester);
    return copied;
  }

  for (final size in [desktop, phone]) {
    testWidgets('"Add device" shows the server and the key with their own copy buttons (${size.width.toInt()}px)', (
      tester,
    ) async {
      final copied = await openAddDevice(tester, fakeState(), size);
      expect(find.text('Connection key for a new device'), findsOneWidget);
      expect(find.text('Server address'), findsOneWidget);
      expect(find.text('relay.example.com'), findsOneWidget);
      expect(find.text('ABCD-EFGH'), findsOneWidget);
      await tester.tap(find.byKey(const Key('copy-server')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('copy-key')));
      await tester.pump();
      await tester.tap(find.text('Copy link'));
      await tester.pump();
      expect(copied, [
        'relay.example.com',
        'ABCD-EFGH',
        'nearspan://enroll?server=relay.example.com&code=ABCD-EFGH&via=203.0.113.7:443',
      ]);
      expect(find.text('Copied'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('"Add device" with an older relay builds the server and the link itself', (tester) async {
    final state = fakeState()
      ..enrollment = EnrollmentInfo.fromJson({
        'panel_base': 'https://relay.example.com:8443',
        'device_id': 'dev_0123456789abcdef',
      });
    (state.core as FakeCore).issueAnswer = {'code': 'ABCD-EFGH', 'expires_at': 1796000600};
    final copied = await openAddDevice(tester, state, desktop);
    expect(find.text('relay.example.com:8443'), findsOneWidget);
    await tester.tap(find.byKey(const Key('copy-link')));
    await tester.pump();
    expect(copied, ['nearspan://enroll?server=relay.example.com:8443&code=ABCD-EFGH']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('devices are listed by folder, the rest under "No folder"', (tester) async {
    final state = fakeState();
    state.mesh = MeshInfo.fromJson({
      ...meshJson(),
      'network': 'relay',
      'folders': [
        {'name': 'Office', 'devices': ['home-pc']},
      ],
      'folder_source': 'relay',
      'relay_folders': true,
    });
    await pumpApp(tester, state, 'en', desktop);
    await tester.tap(find.byIcon(Icons.desktop_windows_outlined).first);
    await settle(tester);
    expect(find.text('Office'), findsOneWidget);
    expect(find.text('No folder'), findsOneWidget);
    expect(find.text("Relay's folders"), findsOneWidget, reason: 'the relay offers folders: the user may choose');
    // Office holds home-pc; the phone is in no folder.
    final office = tester.getTopLeft(find.text('Office')).dy;
    final none = tester.getTopLeft(find.text('No folder')).dy;
    final pc = tester.getTopLeft(find.text('home-pc')).dy;
    final phone = tester.getTopLeft(find.text('phone')).dy;
    expect(office < pc && pc < none && none < phone, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a route that does not answer sinks below the others', (tester) async {
    // In "reserve" mode both VLESS routes are down (see fixtures): they
    // move below Hysteria2 and Trojan, which still answer, folded.
    await pumpApp(tester, fakeState(), 'en', desktop);
    final group = find.textContaining('Not answering (2)');
    expect(group, findsOneWidget);
    expect(find.text('VLESS · сервер 1'), findsNothing, reason: 'folded');
    await tester.tap(group);
    await settle(tester);
    final hy2 = tester.getTopLeft(find.text('Hysteria2 · сервер 1')).dy;
    final line = tester.getTopLeft(group).dy;
    final vless = tester.getTopLeft(find.text('VLESS · сервер 1')).dy;
    expect(hy2 < line && line < vless, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without a relay, an own route is enough to connect', (tester) async {
    final state = fakeState(enrolled: false)
      ..status = CoreStatus.fromJson({
        ...statusJson(enrolled: false, connected: false),
        'can_connect': true,
        'network': 'none',
        'routes': [
          {'id': 'u-0000000001', 'label': 'My AWG', 'custom': true, 'protocol': 'amneziawg'},
        ],
      });
    await pumpApp(tester, state, 'en', desktop);
    expect(find.text('Connect'), findsOneWidget, reason: 'the app, not onboarding');
    final button = tester.widget<Semantics>(find.ancestor(of: find.text('Connect'), matching: find.byType(Semantics)).first);
    expect(button.properties.enabled, isNot(false));
    expect(find.textContaining('WireGuard / AmneziaWG'), findsOneWidget);
    expect(find.text('Add device'), findsNothing);
  });

  testWidgets('only a private network: the home screen asks for a server', (tester) async {
    final state = fakeState(enrolled: false)
      ..status = CoreStatus.fromJson({
        ...statusJson(enrolled: false, connected: false),
        'can_connect': false,
        'network': 'tailscale',
        'routes': [],
      });
    await pumpApp(tester, state, 'en', desktop);
    expect(find.text('Add a server'), findsWidgets);
    expect(find.textContaining('No routes yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a revoked device says so on the home screen', (tester) async {
    final state = fakeState();
    state.enrollment = EnrollmentInfo.fromJson({'device_id': 'dev_0123456789abcdef', 'revoked': true});
    await pumpApp(tester, state, 'ru', desktop);
    expect(find.textContaining('отозвано'), findsOneWidget);
    expect(find.text('Работать без релея'), findsOneWidget);
  });

  testWidgets('reconnecting state shows attempt and countdown', (tester) async {
    await pumpApp(tester, fakeState(mode: 'reconnecting'), 'ru', desktop);
    expect(find.textContaining('Попытка 7'), findsOneWidget);
  });

  testWidgets('a failed start shows the retry countdown and can be stopped', (tester) async {
    final state = fakeState();
    state.status = CoreStatus.fromJson(statusJson(connected: false, wanted: true));
    await pumpApp(tester, state, 'ru', desktop);
    expect(find.text('Нет связи'), findsOneWidget);
    expect(find.textContaining('Повтор через'), findsOneWidget);
    expect(find.text('Отключить'), findsOneWidget);
  });

  testWidgets('a start under way says "connecting", not "no connection"', (tester) async {
    final state = fakeState();
    state.status = CoreStatus.fromJson({...statusJson(connected: false, wanted: true), 'starting': true});
    await pumpApp(tester, state, 'ru', desktop);
    expect(find.text('Подключаемся…'), findsOneWidget);
    expect(find.text('Запускаем VPN'), findsOneWidget);
    expect(find.text('Нет связи'), findsNothing);
    expect(find.text('Отключить'), findsOneWidget, reason: 'it can be called off meanwhile');
  });

  testWidgets('the connect button spins for its own press only', (tester) async {
    final state = fakeState()..busy = true;
    await pumpApp(tester, state, 'en', desktop);
    expect(find.byIcon(Icons.verified_user_rounded), findsWidgets, reason: 'another action is busy: no spinner on the button');
    expect(find.byKey(const ValueKey('connect-busy')), findsNothing);
    state.toggling = true;
    state.notifyListeners();
    await tester.pump();
    expect(find.byKey(const ValueKey('connect-busy')), findsOneWidget);
  });

  testWidgets('a press on a route switches to it', (tester) async {
    final state = fakeState(); // reserve: Hysteria2 (3rd) is in use
    final core = state.core as FakeCore;
    await pumpApp(tester, state, 'en', desktop);
    // The route in use: nothing to switch to.
    await tester.tap(find.byKey(const ValueKey('route-row-3')));
    await afterAction(tester);
    expect(core.pins, isEmpty);
    // A refused switch says so on the home screen, and stays after a refresh.
    core.pinFails = CoreException('no such route');
    await tester.tap(find.byKey(const ValueKey('route-row-4'))); // Trojan
    await afterAction(tester);
    expect(find.byKey(const ValueKey('home-error')), findsOneWidget);
    // A refresh that went well clears the poll's error, not this one.
    state.error = null;
    state.notifyListeners();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('home-error')), findsOneWidget);
    // Its close button hides it.
    await tester.tap(find.byKey(const Key('home-error-close')));
    await tester.pump();
    expect(find.byKey(const ValueKey('home-error')), findsNothing);
    core.pinFails = null;
    await tester.tap(find.byKey(const ValueKey('route-row-4')));
    await afterAction(tester);
    expect(core.pins, ['trojan-main']);
    expect(find.byKey(const ValueKey('home-error')), findsNothing);
    // A press that pins says that automatic switching is now off.
    expect(find.textContaining('Automatic switching is off'), findsOneWidget);
    // Pinned to the route in use: a press on it has nothing to do.
    state.status = CoreStatus.fromJson(statusJson(mode: 'pinned'));
    state.notifyListeners();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('route-row-1'))); // VLESS, active and pinned
    await afterAction(tester);
    expect(core.pins, ['trojan-main']);
    // The VPN off: nothing to switch.
    state.status = CoreStatus.fromJson(statusJson(connected: false));
    state.notifyListeners();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('route-row-4')));
    await afterAction(tester);
    expect(core.pins, ['trojan-main']);
  });

  testWidgets('VPN off with the private network on says RDP still works', (tester) async {
    final state = fakeState();
    state.status = CoreStatus.fromJson(statusJson(connected: false, meshOnly: true));
    await pumpApp(tester, state, 'ru', desktop);
    expect(find.text('Отключено'), findsOneWidget);
    expect(find.text('VPN выключен · частная сеть работает, RDP доступен'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.tune_rounded).first);
    await settle(tester);
    // In the private network's card, under its choice.
    await tester.scrollUntilVisible(
      find.byKey(const Key('settings-mesh-always')),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Частная сеть всегда включена'), findsOneWidget);
  });

  testWidgets('the route ladder marks the user own routes', (tester) async {
    await pumpApp(tester, fakeState(), 'ru', desktop);
    expect(find.text('Мой VLESS · белый список'), findsOneWidget);
    expect(find.text('свой'), findsOneWidget);
  });

  testWidgets('an own route the core left out says so in the ladder', (tester) async {
    for (final size in [desktop, phone]) {
      final state = fakeState();
      final status = statusJson();
      status['routes'] = <dynamic>[
        ...(status['routes'] as List).take(4),
        {
          'id': 'u-0a1b2c3d4e',
          'label': 'Мой VLESS · белый список',
          'custom': true,
          'protocol': 'tuic',
          'error': 'sing-box does not accept the route: initialize outbound[0]: invalid uuid',
        },
      ];
      state.status = CoreStatus.fromJson(status);
      await pumpApp(tester, state, 'ru', size);
      await tester.scrollUntilVisible(find.text('Мой VLESS · белый список'), 200, scrollable: find.byType(Scrollable).first);
      // Not "checking" or "ready": it is not in use, and the row says why not.
      expect(find.textContaining('с ошибкой'), findsOneWidget, reason: '${size.width}');
      expect(state.status!.routes.last.error, contains('invalid uuid'));
    }
  });

  if (Platform.isWindows) {
    testWidgets('remote access: one button and a checklist', (tester) async {
      await pumpApp(tester, fakeState(), 'ru', desktop);
      await tester.tap(find.byIcon(Icons.desktop_windows_outlined).first);
      await settle(tester);
      expect(find.text('Исправить настройку'), findsOneWidget);
      expect(find.textContaining(r'HOME-PC\Анна'), findsOneWidget);
      expect(find.text('Порт 3389 принимает подключения'), findsOneWidget);
      // On, but two items fail: a warning, not the green "On".
      expect(find.text('Включено, но не всё настроено'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline_rounded), findsNWidgets(2));
      expect(find.text('Пускать только мои устройства'), findsOneWidget);
    });
  }

  testWidgets('settings list own routes and subscriptions', (tester) async {
    await pumpApp(tester, fakeState(), 'ru', desktop);
    await tester.tap(find.byIcon(Icons.tune_rounded).first);
    await settle(tester);
    // Near the top: out of the list once the routes are in view.
    expect(find.text('Подключаться автоматически'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('sub.example.net'), 300, scrollable: find.byType(Scrollable).last);
    expect(find.text('Мой VLESS · белый список'), findsOneWidget);
    expect(find.textContaining('Маршрутов: 1'), findsOneWidget);
    expect(find.textContaining('HTTP 404'), findsOneWidget);
  });

  /// Opens Settings and scrolls to the own routes.
  Future<void> openOwnRoutes(WidgetTester tester, AppState state, Size size) async {
    await pumpApp(tester, state, 'ru', size);
    await tester.tap(find.byIcon(Icons.tune_rounded).last);
    await settle(tester);
    await tester.scrollUntilVisible(find.text('sub.example.net'), 300, scrollable: find.byType(Scrollable).last);
  }

  /// Presses the share button of the row [index] (routes, then subscriptions).
  Future<void> pressShare(WidgetTester tester, int index) async {
    final button = find.byTooltip('Поделиться').at(index);
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await settle(tester);
  }

  testWidgets('an own route is shared as a link with a QR code and a warning', (tester) async {
    final state = fakeState();
    final core = state.core as FakeCore;
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await openOwnRoutes(tester, state, desktop);

    // The own route and the two subscriptions; not the routes of a subscription.
    final share = find.byTooltip('Поделиться');
    expect(share, findsNWidgets(3));
    expect(core.shared, isEmpty, reason: 'the link is a secret: it is not asked for before the user wants it');

    await pressShare(tester, 0);
    expect(core.shared, ['u-0a1b2c3d4e']);
    expect(find.text('Поделиться маршрутом'), findsOneWidget);
    expect(find.textContaining('ключ доступа к серверу'), findsOneWidget);
    expect(tester.widget<QrCode>(find.byType(QrCode)).rows, hasLength(33));
    expect(find.bySemanticsLabel('QR-код со ссылкой'), findsOneWidget);
    expect(find.text(shareRouteLink), findsOneWidget);
    expect(copied, isNull);
    await tester.tap(find.text('Скопировать ссылку'));
    await tester.pump();
    expect(copied, shareRouteLink);
    expect(find.text('Скопировано'), findsOneWidget);
    await tester.tap(find.byKey(const Key('share-close')));
    await settle(tester);
    expect(find.byType(QrCode), findsNothing);

    // A subscription is shared as its URL.
    await pressShare(tester, 1);
    expect(core.shared.last, 'https://sub.example.net/s/abc');
    expect(find.text('Поделиться подпиской'), findsOneWidget);
    expect(find.textContaining('ключ доступа к серверу'), findsOneWidget);
    expect(tester.widget<QrCode>(find.byType(QrCode)).rows, hasLength(97));
    await tester.tap(find.text('Скопировать ссылку'));
    await tester.pump();
    expect(copied, 'https://sub.example.net/s/abc');
  });

  // The dialog on its own (test/layout_sweep opens it over the
  // real screens with the real fonts): by width and by font size it puts the
  // code beside the text or above it.
  Future<void> pumpShareDialog(WidgetTester tester, Size size, double scale) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        locale: const Locale('ru'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ShareDialog(state: fakeState(), name: 'Мой VLESS · белый список', routeId: 'u-0a1b2c3d4e'),
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('the share dialog folds by width and font size', (tester) async {
    await pumpShareDialog(tester, desktop, 1);
    var code = tester.getRect(find.byType(QrCode));
    var link = tester.getRect(find.text(shareRouteLink));
    expect(code.right, lessThan(link.left), reason: 'a wide window: the code beside the link');
    expect(code.width, code.height);

    await pumpShareDialog(tester, const Size(320, 700), 2);
    code = tester.getRect(find.byType(QrCode));
    link = tester.getRect(find.text(shareRouteLink));
    expect(code.bottom, lessThanOrEqualTo(link.top), reason: 'a phone with a large font: the code above the link');
    expect(code.width, code.height);
    expect(code.width, greaterThanOrEqualTo(200), reason: 'the code is not text: it keeps a size a camera reads');
    expect(code.left, greaterThanOrEqualTo(0));
    expect(code.right, lessThanOrEqualTo(320));

    // The same window with a normal font is still too narrow for two columns;
    // a wide window with a 200 % font folds too.
    await pumpShareDialog(tester, const Size(320, 700), 1);
    expect(tester.getRect(find.byType(QrCode)).bottom, lessThanOrEqualTo(tester.getRect(find.text(shareRouteLink)).top));
    await pumpShareDialog(tester, const Size(700, 900), 2);
    expect(tester.getRect(find.byType(QrCode)).bottom, lessThanOrEqualTo(tester.getRect(find.text(shareRouteLink)).top));
  });

  testWidgets('a link too long for a QR code can still be copied; a failure is said', (tester) async {
    final state = fakeState();
    final core = state.core as FakeCore;
    core.shareAnswer = () async => ShareInfo.fromJson({'label': 'x', 'link': 'vpn-long-link', 'qr': <String>[]});
    await openOwnRoutes(tester, state, desktop);
    await pressShare(tester, 0);
    expect(find.byType(QrCode), findsNothing);
    expect(find.textContaining('слишком длинная для QR-кода'), findsOneWidget);
    expect(find.text('Скопировать ссылку'), findsOneWidget);
    await tester.tap(find.byKey(const Key('share-close')));
    await settle(tester);

    core.shareAnswer = () async => throw CoreException('route "u-0a1b2c3d4e" not found', status: 404);
    await pressShare(tester, 0);
    expect(find.textContaining('Не получилось'), findsOneWidget);
    expect(find.text('Скопировать ссылку'), findsNothing);
  });

  testWidgets('unusable routes are refused in words, not silently', (tester) async {
    final l = await AppLocalizations.delegate.load(const Locale('ru'));
    expect(errorText(l, 'routes_unrecognized', 'no supported routes found'), contains('Не нашлось ни одного маршрута'));
    expect(errorText(l, 'route_invalid', '"Chained": "detour" is not allowed'), contains('"detour" is not allowed'));
    expect(errorText(l, 'routes_limit', 'too many own routes'), contains('не больше 32'));
  });

  testWidgets('exceptions accept a whole pasted list', (tester) async {
    await pumpApp(tester, fakeState(), 'ru', desktop);
    await tester.tap(find.byIcon(Icons.alt_route_rounded).first);
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'example.com, example.org\n192.0.2.4 ???');
    await tester.pump();
    expect(find.text('Распознано: 3 · не распознано: 1 (???)'), findsOneWidget);
  });

  testWidgets('a verified update shows a one-tap banner on every size', (tester) async {
    for (final size in [desktop, phone]) {
      final state = fakeState()
        ..update = UpdateInfo.fromJson({'current': '0.1.1', 'state': 'ready', 'latest': '0.1.2', 'enabled': true});
      await pumpApp(tester, state, 'en', size);
      expect(find.text('Nearspan 0.1.2 is ready to install · the VPN drops for a few seconds'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Install update'), findsOneWidget);
      expect(find.byKey(const Key('update-notes')), findsOneWidget, reason: "what's new");
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('an update server that cannot be reached is said in words, not as a Go error', (tester) async {
    final state = fakeState()
      ..update = UpdateInfo.fromJson({
        'current': '0.1.1',
        'state': 'error',
        'enabled': true,
        'offline': true,
        'error': 'update: hub: dial tcp: lookup hub.example.com on 192.0.2.53:53: server misbehaving',
      });
    await pumpApp(tester, state, 'ru', desktop);
    await tester.tap(find.byIcon(Icons.tune_rounded).first);
    await settle(tester);
    final line = find.byKey(const Key('update-line'));
    await tester.dragUntilVisible(line, find.byType(ListView).last, const Offset(0, -300));
    await tester.pump();
    expect(
      find.text('Не удалось связаться с сервером обновлений. Nearspan попробует ещё раз позже.'),
      findsOneWidget,
    );
    expect(find.textContaining('server misbehaving'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('only a private network: no dead button, "Open devices" first, one "Add a server"', (tester) async {
    final state = fakeState(enrolled: false)
      ..status = CoreStatus.fromJson({
        ...statusJson(enrolled: false, connected: false, meshOnly: true),
        'can_connect': false,
        'network': 'tailscale',
        'routes': [],
      });
    await pumpApp(tester, state, 'en', desktop);
    expect(find.text('Connect'), findsNothing, reason: 'a button that cannot be pressed is not shown');
    expect(find.text('Add a server'), findsOneWidget);
    await tester.tap(find.byKey(const Key('homeOpenDevices')));
    await settle(tester);
    expect(find.byKey(const Key('homeOpenDevices')), findsNothing, reason: 'Devices is open');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the update cannot be installed while the service is gone', (tester) async {
    final state = fakeState()
      ..update = UpdateInfo.fromJson({'current': '0.1.1', 'state': 'ready', 'latest': '0.1.2', 'enabled': true})
      ..error = 'core-not-running';
    await pumpApp(tester, state, 'en', desktop);
    expect(tester.widget<FilledButton>(find.byKey(const Key('update-install'))).onPressed, isNull);
  });

  testWidgets('with the service gone the home screen shows no stale state', (tester) async {
    for (final size in [desktop, phone]) {
      final state = fakeState(mode: 'primary')..error = 'core-not-running';
      state.statusAt = DateTime(2026, 12, 14, 9, 41);
      await pumpApp(tester, state, 'ru', size);
      expect(find.text('Состояние неизвестно'), findsOneWidget);
      expect(find.text('Нет связи со службой Nearspan'), findsOneWidget);
      expect(find.text('Защищено'), findsNothing);
      expect(find.byIcon(Icons.verified_user_rounded), findsNothing, reason: 'no shield for a state not known');
      expect(find.textContaining('активен'), findsNothing, reason: 'route states are old news');
      final stats = find.byKey(const Key('home-stats-card'));
      await tester.scrollUntilVisible(stats, 200, scrollable: find.byType(Scrollable).first);
      expect(find.textContaining('данные на 09:41'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('a core that does not answer is shown as such, not as its last state', (tester) async {
    final state = fakeState(mode: 'primary')
      ..statusError = 'core-timeout'
      ..statusAt = DateTime(2026, 12, 14, 9, 41);
    await pumpApp(tester, state, 'ru', desktop);
    expect(find.text('Служба Nearspan не отвечает'), findsOneWidget);
    expect(find.text('Служба Nearspan не запущена'), findsNothing);
    expect(find.text('Защищено'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('saved data the core set aside is named on the home screen', (tester) async {
    final state = fakeState(mode: 'primary');
    await pumpApp(tester, state, 'ru', desktop);
    expect(find.byKey(const Key('state-reset')), findsNothing);

    state.status = CoreStatus.fromJson({...statusJson(mode: 'primary'), 'state_reset': ['settings']});
    await pumpApp(tester, state, 'ru', desktop);
    expect(find.byKey(const Key('state-reset')), findsOneWidget);
    expect(find.textContaining('Часть сохранённых данных была повреждена'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('another VPN that took the route is named, and no shield shows', (tester) async {
    final state = fakeState(mode: 'primary');
    state.status = CoreStatus.fromJson({...statusJson(mode: 'primary'), 'route_taken_by': 'throne-tun'});
    await pumpApp(tester, state, 'ru', desktop);
    expect(find.text('Трафик идёт мимо VPN'), findsOneWidget);
    expect(find.textContaining('throne-tun'), findsOneWidget);
    expect(find.text('Защищено'), findsNothing);
    expect(find.byIcon(Icons.verified_user_rounded), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the kill switch holding the internet looks alarming, not protected', (tester) async {
    final state = fakeState();
    state.status = CoreStatus.fromJson({...statusJson(connected: false, wanted: true), 'blocking': true});
    await pumpApp(tester, state, 'ru', desktop);
    expect(find.text('Интернет закрыт'), findsOneWidget);
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    expect(find.byIcon(Icons.verified_user_rounded), findsNothing);
  });

  testWidgets('a kill switch that failed is a banner with "Report a problem"', (tester) async {
    final state = fakeState(mode: 'primary');
    state.status = CoreStatus.fromJson({...statusJson(mode: 'primary'), 'kill_switch_error': 'FwpmFilterAdd0: 0x80320006'});
    await pumpApp(tester, state, 'ru', desktop);
    final banner = find.byKey(const Key('kill-switch-failed'));
    expect(banner, findsOneWidget);
    expect(
      find.descendant(of: banner, matching: find.textContaining('если VPN оборвётся, трафик пойдёт напрямую')),
      findsOneWidget,
    );
    expect(find.descendant(of: banner, matching: find.text('Сообщить о проблеме')), findsOneWidget);
    expect(find.textContaining('0x80320006'), findsNothing, reason: 'the raw text is in the tooltip');
  });

  testWidgets('everything direct shows no protected shield', (tester) async {
    final state = fakeState();
    state.status = CoreStatus.fromJson({...statusJson(mode: 'primary'), 'mode': 'direct'});
    await pumpApp(tester, state, 'en', desktop);
    expect(find.byIcon(Icons.verified_user_rounded), findsNothing);
    expect(find.byIcon(Icons.public_rounded), findsWidgets);
  });

  testWidgets('a trusted network pause says "Paused", and no mode chip shows', (tester) async {
    final state = fakeState();
    state.status = CoreStatus.fromJson({
      ...statusJson(mode: 'primary', connected: false),
      'wanted': true,
      'trusted_network': 'Дом',
    });
    await pumpApp(tester, state, 'ru', desktop);
    expect(find.text('На паузе'), findsOneWidget);
    expect(find.textContaining('Доверенная сеть Дом'), findsOneWidget);
    expect(find.byKey(const Key('quick-mode')), findsNothing, reason: 'the mode matters only while the VPN is on');
  });

  testWidgets('quick add: unrecognised input is said in red, and phones stack the button', (tester) async {
    for (final size in [desktop, phone]) {
      await pumpApp(tester, fakeState(), 'ru', size);
      final field = find.byKey(const Key('quick-add-field'));
      await tester.scrollUntilVisible(field, 200, scrollable: find.byType(Scrollable).first);
      await tester.enterText(field, '???');
      await tester.pump();
      final line = tester.widget<Text>(find.byKey(const Key('quick-add-line')));
      expect(line.data, startsWith('Не похоже на сайт, IP или приложение'));
      expect(line.style?.color, Pa.critical);
      final fieldBox = tester.getRect(field);
      final buttonBox = tester.getRect(find.byKey(const Key('quick-add-button')));
      if (size == phone) {
        expect(buttonBox.top, greaterThan(fieldBox.bottom - 1), reason: 'the button goes under the field');
        expect(fieldBox.width, greaterThan(250));
      } else {
        expect(buttonBox.left, greaterThan(fieldBox.right - 1), reason: 'side by side on a desktop');
      }
    }
  });

  testWidgets('reserve state names the active backup route', (tester) async {
    await pumpApp(tester, fakeState(), 'en', desktop);
    expect(find.text('Protected · backup'), findsOneWidget);
    expect(find.textContaining('Hysteria2'), findsWidgets);
  });

  testWidgets('held with nothing to retry says how to open the internet', (tester) async {
    final state = fakeState();
    state.status = CoreStatus.fromJson({
      ...statusJson(connected: false, wanted: true),
      'blocking': true,
      'can_connect': false,
    });
    await pumpApp(tester, state, 'en', desktop);
    expect(find.text('Internet held by the kill switch'), findsOneWidget);
    expect(find.text('Press Disconnect to open it'), findsOneWidget);
    expect(find.textContaining('retrying in'), findsNothing);
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
  });
}

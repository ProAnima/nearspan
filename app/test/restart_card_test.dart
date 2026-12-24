import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/core_client.dart';
import 'package:nearspan/core/locale_controller.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/core/tray.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/l10n/app_localizations_ru.dart';
import 'package:nearspan/ui/common.dart';

import 'fixtures.dart';
import 'screens_test.dart' show FakeRestart, desktop, fakeState, pumpApp;

final AppLocalizations l = AppLocalizationsRu();

/// The VPN is wanted, and the system holds the adapter.
CoreStatus stuck({bool blocking = true}) => CoreStatus.fromJson({
  ...statusJson(connected: false, wanted: true),
  'adapter_stuck': true,
  'blocking': blocking,
  'last_error': 'engine: the system still holds the network adapter of an earlier connection',
});

/// Connected, and nothing goes through.
CoreStatus notRecovering({bool failOpen = false}) => CoreStatus.fromJson({
  ...statusJson(mode: 'primary'),
  'not_recovering': true,
  'fail_open': failOpen,
  'dns_error': 'lookup: i/o timeout',
});

/// A core that only knows its state, or does not run.
class StatusCore extends CoreClient {
  StatusCore() : super(base: Uri.parse('http://127.0.0.1:1'), tokenFile: File('missing'));
  CoreException? fails;
  CoreStatus answer = CoreStatus.fromJson(statusJson());
  int disconnects = 0, connects = 0;

  @override
  Future<CoreStatus> status() async => fails != null ? throw fails! : answer;
  @override
  Future<CoreStatus> connect() async {
    connects++;
    return answer;
  }

  @override
  Future<CoreStatus> disconnect() async {
    disconnects++;
    return answer = CoreStatus.fromJson(statusJson(connected: false));
  }
}

AppState stateOf(StatusCore core, FakeRestart system, {DateTime Function()? now}) =>
    AppState(core, autostart: const NoAutostart(), windowsAccount: r'PC\A', system: system, now: now);

void main() {
  final card = find.byKey(const Key('restart-card'));
  final restart = find.byKey(const Key('restart-computer'));
  final open = find.byKey(const Key('open-without-vpn'));

  testWidgets('a held adapter: why, a restart and the internet without the VPN', (tester) async {
    final state = fakeState(system: FakeRestart())..status = stuck();
    await pumpApp(tester, state, 'ru', desktop);
    expect(find.descendant(of: card, matching: find.textContaining(l.adapterStuckBody)), findsOneWidget);
    expect(find.descendant(of: card, matching: find.textContaining(l.adapterStuckHeld)), findsOneWidget);
    expect(restart, findsOneWidget);
    expect(open, findsOneWidget);
    // The card says it better than the error of the start.
    expect(find.byKey(const Key('home-start-error')), findsNothing);
    expect(find.text(l.stateBlocking), findsOneWidget);
    expect(find.text(l.stateStuckSub), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with the kill switch off there is nothing to open', (tester) async {
    final state = fakeState(system: FakeRestart())..status = stuck(blocking: false);
    await pumpApp(tester, state, 'ru', desktop);
    expect(find.textContaining(l.adapterStuckHeld), findsNothing);
    expect(open, findsNothing);
    expect(find.text(l.stateStuck), findsOneWidget);
  });

  testWidgets('a VPN that did not recover', (tester) async {
    final state = fakeState(system: FakeRestart())..status = notRecovering();
    await pumpApp(tester, state, 'ru', desktop);
    expect(find.descendant(of: card, matching: find.text(l.notRecoveringBody)), findsOneWidget);
    expect(open, findsOneWidget);
    // Traffic goes direct already: nothing to open.
    state.status = notRecovering(failOpen: true);
    await pumpApp(tester, state, 'ru', desktop);
    expect(card, findsOneWidget);
  });

  testWidgets('a VPN that works shows no card', (tester) async {
    await pumpApp(tester, fakeState(system: FakeRestart()), 'ru', desktop);
    expect(card, findsNothing);
  });

  testWidgets('the restart is asked about first', (tester) async {
    final system = FakeRestart();
    await pumpApp(tester, fakeState(system: system)..status = stuck(), 'ru', desktop);
    await tester.tap(restart);
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
    expect(find.text(l.restartConfirmBody), findsOneWidget);
    await tester.tap(find.text(l.cancel));
    await tester.pump(const Duration(milliseconds: 500));
    expect(system.restarts, 0);

    system.fails = true;
    await tester.tap(restart);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('restart-confirm')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(system.restarts, 1);
    expect(find.text(l.restartFailed), findsOneWidget);
  });

  testWidgets('where the app cannot restart the computer it only says so', (tester) async {
    await pumpApp(tester, fakeState(system: FakeRestart(supported: false))..status = stuck(blocking: false), 'ru', desktop);
    expect(card, findsOneWidget);
    expect(restart, findsNothing);
  });

  testWidgets('an update that waits for a restart, instead of "start the service"', (tester) async {
    final state = fakeState(system: FakeRestart())
      ..error = 'core-not-running'
      ..restartNeeded = true;
    await pumpApp(tester, state, 'ru', desktop);
    expect(find.descendant(of: card, matching: find.text(l.updateRestartTitle)), findsOneWidget);
    expect(find.text(l.coreNotRunningBody), findsNothing);
    expect(open, findsNothing, reason: 'no core to ask');
  });

  test('"open the internet" never turns the VPN on', () async {
    final core = StatusCore()..answer = stuck();
    final state = stateOf(core, FakeRestart());
    await state.refresh();
    // It went off meanwhile: the button that toggles would connect.
    state.status = CoreStatus.fromJson(statusJson(connected: false));
    await state.turnOff();
    expect((core.disconnects, core.connects), (1, 0));
    // A connect under way does not refuse it.
    state.toggling = true;
    await state.turnOff();
    expect((core.disconnects, core.connects), (2, 0));
    state.dispose();
  });

  test('the mark of the update is looked for only without a core', () async {
    var clock = DateTime(2026, 12, 25, 12);
    final core = StatusCore();
    final system = FakeRestart()..mark = true;
    final state = stateOf(core, system, now: () => clock);
    await state.refresh();
    expect(system.asked, 0);

    core.fails = CoreException('core-not-running');
    await state.refresh();
    await pumpEventQueue();
    expect((system.asked, state.restartNeeded), (1, true));
    final locale = LocaleController(File('${Directory.systemTemp.path}/pa-restart-test.json'))..locale = const Locale('ru');
    expect(TrayController(state, locale).describe(clock)['tooltip'], contains(l.updateRestartTitle));
    await state.refresh();
    expect(system.asked, 1, reason: 'not at every refresh');
    clock = clock.add(const Duration(seconds: 11));
    await state.refresh();
    expect(system.asked, 2);

    core.fails = null;
    await state.refresh();
    expect(state.restartNeeded, isFalse);
    state.dispose();
  });

  test('the state and the tray say that a restart is needed, without a countdown', () {
    final held = describeState(l, stuck(), DateTime.now());
    expect((held.title, held.subtitle, held.pulsing), (l.stateBlocking, l.stateStuckSub, false));
    expect(trayStateFor(stuck(), coreDown: false), TrayState.blocked);
    expect(describeState(l, stuck(blocking: false), DateTime.now()).title, l.stateStuck);
  });
}

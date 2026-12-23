import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/core_client.dart' show CoreException;
import 'package:nearspan/core/locale_controller.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/main.dart';
import 'package:nearspan/theme/theme.dart';
import 'package:nearspan/ui/devices_screen.dart';
import 'package:nearspan/ui/onboarding_screen.dart';

import 'fixtures.dart';
import 'real_fonts.dart';
import 'screens_test.dart' show FakeCore, afterAction, desktop, fakeState, phone, settle;

/// The app with its own UI settings: [tours] as the person set them,
/// [tour] a tour left open by the last run.
Future<LocaleController> _pump(
  WidgetTester tester,
  AppState state, {
  String lang = 'en',
  Size size = desktop,
  bool tours = true,
  bool tour = false,
  double scale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final locale = LocaleController(File('${Directory.systemTemp.path}/pa-first-run-test.json'))
    ..locale = Locale(lang)
    ..tours = tours
    ..tourPending = tour;
  await tester.pumpWidget(KeyedSubtree(key: UniqueKey(), child: NearspanApp(state: state, locale: locale)));
  await tester.pump(const Duration(milliseconds: 500));
  return locale;
}

/// The tour opens a frame after the shell asks for it and fades in.
Future<void> _tourFrames(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}

/// A new device whose statistics question has not been asked.
AppState _newDevice() {
  final state = fakeState(enrolled: false)..settingsLoaded = true;
  state.settings = state.settings.copyWith(statisticsAsked: '');
  return state;
}

/// From the language step to the relay's key step, with both fields filled.
Future<void> _toKeyStep(WidgetTester tester, {bool fill = true}) async {
  await tester.tap(find.byKey(const Key('onboarding-next')));
  await settle(tester);
  await tester.tap(find.text('Nearspan Relay server'));
  await settle(tester);
  if (!fill) return;
  await tester.enterText(find.byKey(const Key('enroll-server')), 'relay.example.com');
  await tester.enterText(find.byKey(const Key('enroll-key')), 'ABCD-EFGH');
}

Future<void> _addToRelay(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
  await tester.tap(find.text('Add to relay'));
  await afterAction(tester);
}

final _consent = find.byKey(const Key('consent-yes'));

void main() {
  setUpAll(loadRealFonts);

  testWidgets('the first start ends on "All set", then the tour, then the statistics question', (tester) async {
    final state = _newDevice();
    await _pump(tester, state);
    expect(_consent, findsNothing, reason: 'the setup comes first');
    await _toKeyStep(tester);
    await _addToRelay(tester);
    // The core reports the device set up before the person has seen it.
    state
      ..status = CoreStatus.fromJson(statusJson())
      ..error = null
      ..notifyListeners();
    await settle(tester);
    expect(find.text('All set'), findsOneWidget);
    expect(find.text('Welcome to Nearspan'), findsNothing);

    await tester.tap(find.byKey(const Key('onboarding-finish')));
    await afterAction(tester);
    // The fake core answers no refresh; a real one does.
    state
      ..error = null
      ..notifyListeners();
    await _tourFrames(tester);
    expect(find.text('Welcome to Nearspan'), findsOneWidget);
    expect(_consent, findsNothing, reason: 'the question waits for the tour');

    // Skipped: the question comes once, then the app.
    await tester.tap(find.byKey(const Key('tour-skip')));
    await settle(tester);
    expect(_consent, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('with guided tours off the question follows "All set" at once', (tester) async {
    final state = _newDevice();
    await _pump(tester, state, tours: false);
    await _toKeyStep(tester);
    await _addToRelay(tester);
    state
      ..status = CoreStatus.fromJson(statusJson())
      ..error = null
      ..notifyListeners();
    await settle(tester);
    await tester.tap(find.byKey(const Key('onboarding-finish')));
    await afterAction(tester);
    // The fake core answers no refresh; a real one does.
    state
      ..error = null
      ..notifyListeners();
    await _tourFrames(tester);
    expect(find.byKey(const Key('tour-next')), findsNothing);
    expect(_consent, findsOneWidget);
  });

  testWidgets('Back goes one step back on the first start and keeps what was typed', (tester) async {
    await _pump(tester, fakeState(enrolled: false));
    await _toKeyStep(tester);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('How do you connect?'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byKey(const Key('onboarding-next')), findsOneWidget);
    await _toKeyStep(tester, fill: false);
    expect(tester.widget<TextField>(find.byKey(const Key('enroll-key'))).controller!.text, 'ABCD-EFGH');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the key page of its own asks before a typed key is lost', (tester) async {
    final state = fakeState(enrolled: false);
    final locale = LocaleController(File('${Directory.systemTemp.path}/pa-first-run-test.json'));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => Scaffold(body: OnboardingScreen(state: state, locale: locale, startAtCode: true)),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // Nothing typed: Back closes at once.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsNothing);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('enroll-key')), 'ABCD-EFGH');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('unsaved-keep')));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
    // The step's own Back asks the same.
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('unsaved-discard')));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsNothing);
  });

  testWidgets("the relay's answer stands under the field it is about", (tester) async {
    final state = fakeState(enrolled: false);
    await _pump(tester, state);
    await _toKeyStep(tester);
    final core = state.core as FakeCore;
    String? errorOf(String key) => tester.widget<TextField>(find.byKey(Key(key))).decoration!.errorText;

    core.enrollError = CoreException('enrollment code is invalid or expired', status: 400, code: 'invalid_code');
    await _addToRelay(tester);
    expect(errorOf('enroll-key'), contains('The connection key did not work on relay.example.com'));
    expect(errorOf('enroll-server'), isNull);

    core.enrollError = CoreException('the panel is unavailable', status: 503, code: 'panel_unavailable');
    await _addToRelay(tester);
    expect(errorOf('enroll-server'), contains('Cannot reach relay.example.com'));
    expect(errorOf('enroll-key'), isNull);

    // Typing in the field takes its message away.
    await tester.enterText(find.byKey(const Key('enroll-server')), 'relay.example.net');
    await tester.pump();
    expect(errorOf('enroll-server'), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the language step keeps full-size names and Next on screen', (tester) async {
    for (final (size, scale) in [(phone, 1.0), (const Size(360, 640), 2.0), (desktop, 2.0)]) {
      await _pump(tester, fakeState(enrolled: false), size: size, scale: scale);
      expect(find.text('Choose a language. You can change it any time in Settings.'), findsOneWidget);
      final name = tester.renderObject<RenderParagraph>(find.text('Português (Brasil)'));
      expect(name.didExceedMaxLines, isFalse, reason: '$size x$scale');
      expect(find.ancestor(of: find.text('Português (Brasil)'), matching: find.byType(FittedBox)), findsNothing);
      final next = tester.getRect(find.byKey(const Key('onboarding-next')));
      expect(next.top >= 0 && next.bottom <= size.height, isTrue, reason: '$size x$scale: $next');
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('in Arabic the tour card stands to the left of the sidebar', (tester) async {
    await _pump(tester, fakeState(), lang: 'ar', tour: true);
    await _tourFrames(tester);
    final next = find.byKey(const Key('tour-next'));
    // Welcome, Connection, Routes, then the sections of the sidebar.
    for (var i = 0; i < 3; i++) {
      await tester.tap(next);
      await _tourFrames(tester);
    }
    final card = tester.getRect(find.ancestor(of: next, matching: find.byType(Material)).first);
    final devices = tester.getRect(find.text('الأجهزة').first);
    expect(card.right, lessThanOrEqualTo(devices.left), reason: '$card vs $devices');
    expect(tester.takeException(), isNull);
  });

  testWidgets('in Arabic on a phone the tour lights the tab it speaks of', (tester) async {
    await _pump(tester, fakeState(), lang: 'ar', size: phone, tour: true);
    await _tourFrames(tester);
    final next = find.byKey(const Key('tour-next'));
    // Welcome, Connection, Routes, then the sections of the bottom bar.
    for (var i = 0; i < 3; i++) {
      await tester.tap(next);
      await _tourFrames(tester);
    }
    Rect lit() {
      final painter = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((p) => p.painter)
          .firstWhere((p) => p.runtimeType.toString() == '_LightPainter');
      return (painter as dynamic).to as Rect;
    }

    // Devices, Exceptions, Activity, Settings: the bar runs right to left.
    for (final label in ['الأجهزة', 'الاستثناءات', 'النشاط', 'الإعدادات']) {
      for (var t = 0; t < 4; t++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      final tab = tester.getRect(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
      expect(lit().contains(tab.center), isTrue, reason: '$label: ${lit()} vs $tab');
      await tester.tap(next);
      await _tourFrames(tester);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('at 200 % on a phone Skip and the buttons stay in sight on every card', (tester) async {
    await _pump(tester, fakeState(), size: phone, scale: 2, tour: true);
    await _tourFrames(tester);
    final next = find.byKey(const Key('tour-next'));
    for (var i = 0; i < 8; i++) {
      // The light and the card glide to the place, which may still scroll.
      for (var t = 0; t < 4; t++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      final screen = Offset.zero & phone;
      bool seen(Rect r) => screen.intersect(r) == r;
      expect(seen(tester.getRect(next)), isTrue, reason: 'card $i: Next');
      if (i < 7) expect(seen(tester.getRect(find.byKey(const Key('tour-skip')))), isTrue, reason: 'card $i: Skip');
      final card = tester.getRect(find.ancestor(of: next, matching: find.byType(Material)).first);
      expect(seen(card), isTrue, reason: 'card $i: $card');
      if (i == 1 || i == 7) {
        // The connect button and its state line stay uncovered.
        final button = tester.getRect(find.text('Disconnect').first);
        expect(card.overlaps(button), isFalse, reason: 'card $card over the button $button');
      }
      await tester.tap(next);
      await _tourFrames(tester);
    }
    expect(next, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the sidebar opens a section from the keyboard', (tester) async {
    await _pump(tester, fakeState());
    expect(find.byType(DevicesScreen), findsNothing);
    Focus.of(tester.element(find.text('Devices').first)).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);
    expect(find.byType(DevicesScreen), findsOneWidget);
  });
}

import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/android_bridge.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/theme/theme.dart';
import 'package:nearspan/ui/notification_prompt.dart';

/// The platform side as the prompt sees it: a state, and what was called.
class FakeAccess {
  FakeAccess(this.current, {this.fails = false});
  String current;
  final bool fails;
  int requests = 0;
  int declines = 0;
  int settings = 0;

  NotificationAccess get access => NotificationAccess(
    state: () async {
      if (fails) throw PlatformException(code: 'gone');
      return current;
    },
    request: () async {
      requests++;
      current = 'granted';
      return true;
    },
    decline: () async {
      declines++;
      current = 'off';
    },
    openSettings: () async => settings++,
  );
}

/// A screen whose button runs the question, as the connect does; [done]
/// counts the runs that came to an end.
Future<List<int>> pumpAsker(WidgetTester tester, FakeAccess fake, {String lang = 'en'}) async {
  final done = [0];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      locale: Locale(lang),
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
            onPressed: () async {
              await askNotificationsOnce(context, access: fake.access);
              done[0]++;
            },
            child: const Text('connect'),
          ),
        ),
      ),
    ),
  );
  return done;
}

void main() {
  testWidgets('the first connect explains, then asks the system', (tester) async {
    final fake = FakeAccess('ask');
    final done = await pumpAsker(tester, fake);
    await tester.tap(find.text('connect'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationPrompt), findsOneWidget);
    expect(fake.requests, 0, reason: 'the system is asked only after the explanation');
    await tester.tap(find.byKey(const Key('notify-continue')));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationPrompt), findsNothing);
    expect((fake.requests, fake.declines, done[0]), (1, 0, 1));
    // Allowed: the next connect asks nothing.
    await tester.tap(find.text('connect'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationPrompt), findsNothing);
    expect((fake.requests, done[0]), (1, 2));
  });

  testWidgets('going on without notifications is remembered, not asked again', (tester) async {
    final fake = FakeAccess('ask');
    final done = await pumpAsker(tester, fake);
    await tester.tap(find.text('connect'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('notify-skip')));
    await tester.pumpAndSettle();
    expect((fake.requests, fake.declines, done[0]), (0, 1, 1));
    await tester.tap(find.text('connect'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationPrompt), findsNothing);
    expect((fake.requests, fake.declines, done[0]), (0, 1, 2));
  });

  testWidgets('a tap outside keeps the explanation; Esc closes it without an answer', (tester) async {
    final fake = FakeAccess('ask');
    final done = await pumpAsker(tester, fake);
    await tester.tap(find.text('connect'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(4, 4)); // outside the dialog
    await tester.pumpAndSettle();
    expect(find.byType(NotificationPrompt), findsOneWidget);
    expect((fake.requests, fake.declines, done[0]), (0, 0, 0));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(NotificationPrompt), findsNothing);
    // Not a no: the next connect explains again.
    expect((fake.requests, fake.declines, done[0]), (0, 0, 1));
    await tester.tap(find.text('connect'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationPrompt), findsOneWidget);
  });

  testWidgets('the explanation says where to turn it on later and names its buttons plainly', (tester) async {
    await pumpAsker(tester, FakeAccess('ask'), lang: 'ru');
    await tester.tap(find.text('connect'));
    await tester.pumpAndSettle();
    expect(find.text('Включить его можно потом в настройках.'), findsOneWidget);
    expect(find.text('Разрешить уведомления'), findsOneWidget);
    expect(find.text('Не нужно'), findsOneWidget);
  });

  testWidgets('the Settings switch asks once, then opens the system settings', (tester) async {
    Future<void> pumpSwitch(FakeAccess fake) => tester.pumpWidget(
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
        home: Scaffold(body: NotificationSwitch(key: UniqueKey(), access: fake.access)),
      ),
    );

    // Not asked yet: the switch brings the system's question.
    final ask = FakeAccess('ask');
    await pumpSwitch(ask);
    await tester.pumpAndSettle();
    expect(find.text('Notification while the VPN is on'), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect((ask.requests, ask.settings), (1, 0));
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);

    // Declined before, or on: only the system turns it on or off.
    for (final fake in [FakeAccess('off'), FakeAccess('granted')]) {
      await pumpSwitch(fake);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect((fake.requests, fake.settings), (0, 1), reason: fake.current);
    }

    // No platform side: no row.
    await pumpSwitch(FakeAccess('ask', fails: true));
    await tester.pumpAndSettle();
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets('allowed, refused before, or no platform side: nothing is shown', (tester) async {
    for (final fake in [FakeAccess('granted'), FakeAccess('off'), FakeAccess('ask', fails: true)]) {
      final done = await pumpAsker(tester, fake);
      await tester.tap(find.text('connect'));
      await tester.pumpAndSettle();
      expect(find.byType(NotificationPrompt), findsNothing);
      expect((fake.requests, fake.declines, done[0]), (0, 0, 1), reason: fake.current);
    }
  });

  testWidgets('the explanation fits a phone in every language at 200 % text', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final lang in ['ru', 'en', 'de', 'fr', 'es', 'pt', 'zh', 'ja', 'ko', 'hi', 'ar']) {
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: buildTheme(),
          locale: Locale(lang),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: Center(child: NotificationPrompt())),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: lang);
      final l = AppLocalizations.of(tester.element(find.byType(NotificationPrompt)));
      expect(find.text(l.notifyAskTitle), findsOneWidget, reason: lang);
    }
  });

  test('the bridge speaks the channel the Android side answers', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final calls = <String>[];
    const channel = MethodChannel('nearspan/core');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return switch (call.method) {
        'notifications' => 'ask',
        'requestNotifications' => true,
        _ => null,
      };
    });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null),
    );
    expect(await AndroidBridge.notifications(), 'ask');
    expect(await AndroidBridge.requestNotifications(), isTrue);
    await AndroidBridge.declineNotifications();
    await AndroidBridge.openNotificationSettings();
    expect(calls, ['notifications', 'requestNotifications', 'declineNotifications', 'openNotificationSettings']);
  });
}

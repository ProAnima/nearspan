import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_info.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/feedback.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/theme/theme.dart';
import 'package:nearspan/ui/about.dart';
import 'package:nearspan/ui/feedback.dart' show clearFeedbackDraft, readableMeta, readableSystem;

import 'feedback_client_test.dart' show rawLog;
import 'fixtures.dart';
import 'screens_test.dart' show FakeCore, desktop, languages, phone, settle;

/// A core whose log is [rawLog].
class LogCore extends FakeCore {
  @override
  Future<String> debugLog({int lines = 400}) async => rawLog;
}

/// A core that does not answer: no log to attach.
class SilentCore extends FakeCore {
  @override
  Future<String> debugLog({int lines = 400}) async => throw const SocketException('refused');
}

/// A Hub that answers from [answers], one per send, and keeps what came.
class FakeFeedback extends FeedbackClient {
  FakeFeedback(this.answers);
  final List<Object> answers;
  final sent = <FeedbackReport>[];

  @override
  Future<String> send(FeedbackReport report) async {
    sent.add(report);
    final answer = answers.removeAt(0);
    if (answer is FeedbackException) throw answer;
    return answer as String;
  }
}

AppState feedbackState(FakeFeedback hub, {bool stats = true}) {
  final s = AppState(LogCore(), autostart: const NoAutostart(), windowsAccount: r'HOME-PC\Анна', feedback: hub);
  s.status = CoreStatus.fromJson(statusJson());
  s.settings = LocalSettings.fromJson({...settingsJson(), 'statistics.enabled': stats});
  return s;
}

/// The About card alone; the feedback form opens over it.
Future<void> pumpAbout(WidgetTester tester, AppState state, String lang, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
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
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: AboutCard(state: state),
        ),
      ),
    ),
  );
  await settle(tester);
}

Future<void> openForm(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('about-feedback')));
  await tester.tap(find.byKey(const Key('about-feedback')));
  await settle(tester);
  await tester.pump(const Duration(milliseconds: 300));
}

/// Types into the field [key] and lets the form follow (Send turns on).
Future<void> type(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(Key(key)), text);
  await tester.pump();
}

bool sendEnabled(WidgetTester tester) =>
    tester.widget<ButtonStyleButton>(find.byKey(const Key('feedback-send'))).onPressed != null;

void main() {
  setUp(clearFeedbackDraft);

  test('the details that go with a message read like words', () {
    expect(readableSystem('windows "Майкрософт Windows 11 Pro" 10.0 (Build 22621)'), 'Windows 11 Pro');
    expect(readableSystem('android 14'), 'Android 14');
    expect(readableSystem('ios'), 'iOS');
    const meta = FeedbackMeta(
      version: '0.4.0 (18)',
      os: 'windows "Microsoft Windows 11 Pro" 10.0 (Build 22621)',
      arch: 'x64',
      lang: 'ru',
      screen: 'settings',
    );
    expect(readableMeta(meta), 'Nearspan 0.4.0 (18) · Windows 11 Pro · x64 · ru · settings');
  });

  group('the form', () {
    testWidgets('opens from About, states what goes with the message and sends only on Send', (tester) async {
      final hub = FakeFeedback(['0123456789abcdef']);
      final state = feedbackState(hub);
      await pumpAbout(tester, state, 'ru', desktop);
      await openForm(tester);

      expect(find.text('Обратная связь'), findsWidgets);
      expect(find.text('Сообщение'), findsOneWidget);
      expect(find.text('Что случилось или что стоит улучшить'), findsOneWidget);
      expect(find.text('Адрес для ответа, необязательно'), findsOneWidget);
      expect(find.text('Приложить технический журнал'), findsOneWidget);
      expect(find.byKey(const Key('feedback-log-unavailable')), findsNothing);
      expect(find.text('Приложить снимок экрана'), findsOneWidget);
      expect(find.text('Вместе с сообщением уйдут версия, система, язык и название экрана.'), findsOneWidget);
      final summary = tester.widget<SelectableText>(find.byKey(const Key('feedback-meta'))).data!;
      expect(summary, startsWith('Nearspan ${appVersionLabel()} · '));
      expect(summary, contains(' · ${currentArch()} · ru · settings'));

      // The text is the one thing required, and the greyed button says so.
      expect(sendEnabled(tester), isFalse);
      expect(find.text('Напишите сообщение'), findsOneWidget);
      await type(tester, 'feedback-message', 'Ночью пропадает VPN');
      await tester.pump();
      expect(sendEnabled(tester), isTrue);
      expect(find.text('Напишите сообщение'), findsNothing);
      expect(hub.sent, isEmpty, reason: 'nothing goes before Send');

      await tester.tap(find.byKey(const Key('feedback-send')));
      await settle(tester);
      expect(hub.sent, hasLength(1));
      final report = hub.sent.single;
      expect(report.message, 'Ночью пропадает VPN');
      expect(report.email, isEmpty);
      expect(report.screenshot, isNull, reason: 'not ticked');
      expect(report.log, isNotNull, reason: 'the log is ticked at first');
      expect(report.log, isNot(contains('Анна')));
      expect(report.log, isNot(contains('HOME-PC')));
      expect(report.log, isNot(contains('203.0.113.7')));
      expect(report.meta.screen, 'settings');
      expect(find.byKey(const Key('feedback-sent')), findsOneWidget);
      expect(find.text('Сообщение отправлено. Номер обращения: 0123456789abcdef.'), findsOneWidget);
    });

    testWidgets('keeps the text after a failure and sends it again', (tester) async {
      final hub = FakeFeedback([const FeedbackException('network'), 'c3']);
      await pumpAbout(tester, feedbackState(hub), 'en', desktop);
      await openForm(tester);
      await type(tester, 'feedback-message', 'Tray icon is blank');
      await type(tester, 'feedback-email', 'me@example.com');
      await tester.tap(find.byKey(const Key('feedback-log')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('feedback-send')));
      await settle(tester);

      expect(find.byKey(const Key('feedback-failed')), findsOneWidget);
      expect(find.textContaining('Could not send. Your text is saved, try again.'), findsOneWidget);
      expect(find.textContaining(appContact), findsOneWidget);
      expect(find.text('Tray icon is blank'), findsOneWidget);
      expect(sendEnabled(tester), isTrue);

      await tester.tap(find.byKey(const Key('feedback-send')));
      await settle(tester);
      expect(hub.sent, hasLength(2));
      expect(hub.sent.last.message, 'Tray icon is blank');
      expect(hub.sent.last.email, 'me@example.com');
      expect(hub.sent.last.log, isNull, reason: 'the log was unticked');
      expect(find.text('Message sent. Reference: c3.'), findsOneWidget);
    });

    testWidgets('a text not sent is back when the form opens again', (tester) async {
      final hub = FakeFeedback(['d4']);
      final state = feedbackState(hub);
      await pumpAbout(tester, state, 'en', desktop);
      await openForm(tester);
      await type(tester, 'feedback-message', 'Draft to finish later');
      await tester.pageBack();
      await settle(tester);
      await openForm(tester);
      expect(find.text('Draft to finish later'), findsOneWidget);
      await tester.tap(find.byKey(const Key('feedback-send')));
      await settle(tester);
      await tester.tap(find.text('Close'));
      await settle(tester);
      await openForm(tester);
      expect(find.text('Draft to finish later'), findsNothing, reason: 'sent: the draft is gone');
    });

    testWidgets('checks the reply address before sending', (tester) async {
      final hub = FakeFeedback(['e5']);
      await pumpAbout(tester, feedbackState(hub), 'en', desktop);
      await openForm(tester);
      await type(tester, 'feedback-message', 'Hello');
      await type(tester, 'feedback-email', 'not an address');
      await tester.tap(find.byKey(const Key('feedback-send')));
      await settle(tester);
      expect(find.text('This does not look like a mail address'), findsOneWidget);
      expect(hub.sent, isEmpty);
    });

    testWidgets('does not depend on the statistics answer', (tester) async {
      final hub = FakeFeedback(['f6']);
      await pumpAbout(tester, feedbackState(hub, stats: false), 'en', desktop);
      await openForm(tester);
      await type(tester, 'feedback-message', 'Statistics are off');
      await tester.tap(find.byKey(const Key('feedback-send')));
      await settle(tester);
      expect(hub.sent, hasLength(1));
    });

    testWidgets('shows the cleaned log exactly as it would go', (tester) async {
      await pumpAbout(tester, feedbackState(FakeFeedback([])), 'en', desktop);
      await openForm(tester);
      await tester.tap(find.byKey(const Key('feedback-show-log')));
      await settle(tester);
      final shown = tester
          .widget<SelectableText>(find.descendant(of: find.byType(AlertDialog), matching: find.byType(SelectableText)))
          .data!;
      expect(shown, isNot(contains('HOME-PC')));
      expect(shown, isNot(contains('Анна')));
      expect(shown, contains('<ip>'));
    });

    testWidgets('with the service silent the greyed log tick says why', (tester) async {
      final hub = FakeFeedback([]);
      final state = AppState(SilentCore(), autostart: const NoAutostart(), feedback: hub)
        ..status = CoreStatus.fromJson(statusJson())
        ..settings = LocalSettings.fromJson(settingsJson());
      await pumpAbout(tester, state, 'ru', desktop);
      await openForm(tester);
      expect(find.text('Журнал недоступен: служба Nearspan не отвечает.'), findsOneWidget);
      expect(find.byKey(const Key('feedback-show-log')), findsNothing);
    });

    for (final lang in languages) {
      for (final size in [desktop, phone]) {
        testWidgets('fits in $lang at ${size.width.toInt()}', (tester) async {
          await pumpAbout(tester, feedbackState(FakeFeedback([const FeedbackException('network')])), lang, size);
          await openForm(tester);
          await type(tester, 'feedback-message', 'x');
          await tester.tap(find.byKey(const Key('feedback-send')));
          await settle(tester);
          expect(find.byKey(const Key('feedback-failed')), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}

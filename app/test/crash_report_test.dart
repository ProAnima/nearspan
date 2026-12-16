import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/feedback.dart';
import 'package:nearspan/core/locale_controller.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/theme/theme.dart';
import 'package:nearspan/ui/crash_report.dart';

import 'feedback_client_test.dart' show rawLog;
import 'feedback_test.dart' show FakeFeedback;
import 'fixtures.dart';
import 'screens_test.dart' show FakeCore, languages, pumpApp, settle;

/// A core that keeps crash reports: their raw text by id.
class CrashCore extends FakeCore {
  CrashCore(this.reports);
  final Map<String, String> reports;
  int listed = 0;

  @override
  Future<List<CrashReportInfo>> crashReports() async {
    listed++;
    return [for (final id in reports.keys) CrashReportInfo(id: id, time: DateTime.utc(2026, 12, 16))];
  }

  @override
  Future<CrashReportInfo> crashReport(String id) async =>
      CrashReportInfo(id: id, time: DateTime.utc(2026, 12, 16), text: reports[id]!);

  @override
  Future<void> removeCrashReport(String id) async => reports.remove(id);
}

const crash =
    'Nearspan core crashed. The run started 2026-12-16T09:00:00Z 0.7.1 ==.\n\n'
    '== crash ==\npanic: runtime error: index out of range [3] with length 3\n\ngoroutine 42 [running]:\n\n'
    '== core.log, the last lines ==\n$rawLog';

class Setup {
  Setup(this.core, this.hub, this.state, this.locale, this.flow);
  final CrashCore core;
  final FakeFeedback hub;
  final AppState state;
  final LocaleController locale;
  final CrashReportFlow flow;
}

int _files = 0;

Setup setup({Map<String, String>? reports, List<Object> answers = const ['FB-1'], String mode = 'ask'}) {
  final core = CrashCore(reports ?? {'20261216T100000Z': crash});
  final hub = FakeFeedback([...answers]);
  final state = AppState(core, autostart: const NoAutostart(), windowsAccount: r'HOME-PC\Анна', feedback: hub);
  state.status = CoreStatus.fromJson({...statusJson(), 'crash_reports': core.reports.length});
  state.settings = LocalSettings.fromJson(settingsJson());
  final locale = LocaleController(File('${Directory.systemTemp.path}/pa-crash-$pid-${_files++}.json'))
    ..crashReports = mode;
  return Setup(core, hub, state, locale, CrashReportFlow(state, locale));
}

/// A screen to show the question over; returns a context under the
/// navigator and the messenger.
Future<BuildContext> pumpHost(WidgetTester tester, {String lang = 'ru'}) async {
  late BuildContext context;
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
      home: Scaffold(
        body: Builder(
          builder: (c) {
            context = c;
            return const SizedBox.expand();
          },
        ),
      ),
    ),
  );
  return context;
}

void main() {
  testWidgets('after a crash the app asks; the report shown and sent is cleaned', (tester) async {
    final s = setup();
    final context = await pumpHost(tester);
    final done = s.flow.look(context, 1);
    await settle(tester);
    expect(find.byKey(const Key('crash-report')), findsOneWidget);
    expect(find.text('Приложение Nearspan закрылось из-за ошибки'), findsOneWidget);

    await tester.tap(find.byKey(const Key('crash-show')));
    await settle(tester);
    final shown = tester.widget<SelectableText>(find.byType(SelectableText)).data!;
    expect(shown, contains('panic: runtime error: index out of range'));
    for (final secret in ['Анна', 'HOME-PC', '203.0.113.7', 'anna@example.com']) {
      expect(shown, isNot(contains(secret)), reason: secret);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);

    await tester.tap(find.byKey(const Key('crash-send')));
    await settle(tester);
    await done;
    await tester.pump();
    expect(s.hub.sent, hasLength(1));
    final sent = s.hub.sent.single;
    expect(sent.meta.screen, 'crash');
    expect(sent.message, startsWith('Crash report: the core stopped. panic: runtime error'));
    expect(sent.log, shown, reason: 'what goes is what was shown');
    expect(sent.email, isEmpty);
    expect(s.core.reports, isEmpty, reason: 'a sent report is removed');
    expect(find.text('Отчёт отправлен. Номер: FB-1.'), findsOneWidget);
  });

  testWidgets('"Do not send" removes the report and sends nothing', (tester) async {
    final s = setup();
    final context = await pumpHost(tester);
    final done = s.flow.look(context, 1);
    await settle(tester);
    await tester.tap(find.byKey(const Key('crash-skip')));
    await settle(tester);
    await done;
    expect(s.hub.sent, isEmpty);
    expect(s.core.reports, isEmpty);
  });

  testWidgets('closed without an answer, the report waits for the next start', (tester) async {
    final s = setup();
    final context = await pumpHost(tester);
    final done = s.flow.look(context, 1);
    await settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await settle(tester);
    await done;
    expect(s.hub.sent, isEmpty);
    expect(s.core.reports, hasLength(1));
    // A new crash in the same run is asked about; the old one is not.
    s.core.reports['20261216T110000Z'] = crash;
    final again = s.flow.look(context, 2);
    await settle(tester);
    expect(find.byKey(const Key('crash-report')), findsOneWidget);
    await tester.tap(find.byKey(const Key('crash-skip')));
    await settle(tester);
    await again;
    expect(s.core.reports.keys, ['20261216T100000Z']);
  });

  testWidgets('a report that could not be sent is kept and said so', (tester) async {
    final s = setup(answers: [const FeedbackException('network')]);
    final context = await pumpHost(tester);
    final done = s.flow.look(context, 1);
    await settle(tester);
    await tester.tap(find.byKey(const Key('crash-send')));
    await settle(tester);
    await done;
    await tester.pump();
    expect(s.core.reports, hasLength(1));
    expect(find.textContaining('Не удалось отправить отчёт'), findsOneWidget);
  });

  testWidgets('"Always send" sends without a question', (tester) async {
    final s = setup(mode: 'always');
    final context = await pumpHost(tester);
    await s.flow.look(context, 1);
    await tester.pump();
    expect(find.byKey(const Key('crash-report')), findsNothing);
    expect(s.hub.sent, hasLength(1));
    expect(s.core.reports, isEmpty);
  });

  testWidgets('"Never send" removes the report unread and unsent', (tester) async {
    final s = setup(mode: 'never');
    final context = await pumpHost(tester);
    await s.flow.look(context, 1);
    await tester.pump();
    expect(find.byKey(const Key('crash-report')), findsNothing);
    expect(s.hub.sent, isEmpty);
    expect(s.core.reports, isEmpty);
  });

  testWidgets('the list is read when the count changes, not on every refresh', (tester) async {
    final s = setup(mode: 'never');
    final context = await pumpHost(tester);
    await s.flow.look(context, 0);
    expect(s.core.listed, 0);
    await s.flow.look(context, 1);
    await s.flow.look(context, 1);
    expect(s.core.listed, 1);
  });

  testWidgets('the app asks after a crash as soon as it opens', (tester) async {
    final s = setup();
    s.state.settingsLoaded = true;
    await pumpApp(tester, s.state, 'en', const Size(1280, 800));
    await settle(tester);
    expect(find.byKey(const Key('crash-report')), findsOneWidget);
    expect(find.text('Nearspan closed because of an error'), findsOneWidget);
    await tester.tap(find.byKey(const Key('crash-skip')));
    await settle(tester);
    expect(s.core.reports, isEmpty);
    expect(s.hub.sent, isEmpty);
  });

  for (final lang in languages) {
    testWidgets('the question reads in $lang', (tester) async {
      final s = setup();
      final context = await pumpHost(tester, lang: lang);
      final done = s.flow.look(context, 1);
      await settle(tester);
      final l = lookupAppLocalizations(Locale(lang));
      expect(find.text(l.crashTitle('Nearspan')), findsOneWidget);
      expect(find.text(l.crashSend), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('crash-skip')));
      await settle(tester);
      await done;
    });
  }

  test('the message names what broke', () {
    expect(
      crashMessage('x\nfatal error: concurrent map writes\n'),
      'Crash report: the core stopped. fatal error: concurrent map writes',
    );
    expect(crashMessage('nothing known'), 'Crash report: the core stopped with an error.');
  });

  test('crash_reports is kept with the other settings of the window', () async {
    final file = File('${Directory.systemTemp.path}/pa-crash-setting-$pid.json');
    addTearDown(() => file.existsSync() ? file.deleteSync() : null);
    final locale = LocaleController(file);
    expect(locale.crashReports, 'ask', reason: 'the brand default');
    await locale.setCrashReports('never');
    await locale.setCrashReports('sometimes'); // not a mode: ignored
    final again = LocaleController(file);
    await again.load();
    expect(again.crashReports, 'never');
  });
}

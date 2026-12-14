import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/core_client.dart' show CoreException;
import 'package:nearspan/core/models.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/ui/common.dart';

import 'fixtures.dart';
import 'screens_test.dart' show FakeCore, afterAction, desktop, phone, pumpApp, settle;

/// Keeps the settings the app saves, or refuses them with [fails].
class _RuleCore extends FakeCore {
  LocalSettings? saved;
  CoreException? fails;

  @override
  Future<LocalSettings> updateSettings(LocalSettings next) async {
    final error = fails;
    if (error != null) throw error;
    return saved = next;
  }
}

AppState _state({_RuleCore? core, bool connected = true, List<Map<String, dynamic>> more = const []}) {
  final s = AppState(core ?? _RuleCore(), autostart: const NoAutostart(), windowsAccount: r'HOME-PC\Анна');
  s.status = CoreStatus.fromJson(statusJson(connected: connected));
  s.settings = LocalSettings.fromJson(settingsJson());
  s.connections = [...connectionsJson(), ...more].map(TrafficRecord.fromJson).toList();
  s.events = eventsJson().map(RouteEvent.fromJson).toList();
  s.mesh = MeshInfo.fromJson(meshJson());
  return s;
}

Map<String, dynamic> _record(int id, String dest, String path, {String rule = '', String app = 'curl.exe'}) => {
  'id': id,
  'start': DateTime.now().toUtc().toIso8601String(),
  'end': DateTime.now().toUtc().toIso8601String(),
  'app': app,
  'dest': dest,
  'network': 'tcp',
  'path': path,
  'rule': rule,
  'up': 1000,
  'down': 2000,
};

Future<void> _openActivity(WidgetTester tester, AppState state, {String lang = 'en', Size size = desktop}) async {
  await pumpApp(tester, state, lang, size);
  final icon = find.byIcon(Icons.receipt_long_outlined);
  await tester.tap(size.width >= 900 ? icon.first : icon.last);
  await settle(tester);
}

Future<void> _openRow(WidgetTester tester, int id) async {
  final row = find.byKey(ValueKey('activity-row-$id'));
  await tester.ensureVisible(row);
  await tester.pump();
  await tester.tap(row);
  await settle(tester);
}

void main() {
  testWidgets('a row offers only the other way, for the site and for the app', (tester) async {
    await _openActivity(tester, _state());
    // Went direct by a rule: the rule in words, and only "through the VPN".
    await _openRow(tester, 2);
    expect(find.text('Exception: bank.example.com → direct'), findsOneWidget);
    expect(find.text('Send online.bank.example.com via VPN'), findsOneWidget);
    expect(find.text('Send ExampleBank.exe via VPN'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^Send .* direct$')), findsNothing);

    // Through the VPN by default: only "direct".
    await _openRow(tester, 1);
    expect(find.text('Send youtube.com direct'), findsOneWidget);
    expect(find.text('Send chrome.exe direct'), findsOneWidget);
    expect(find.textContaining('via VPN'), findsNothing);

    // Between devices: said in words, nothing to send elsewhere.
    await _openRow(tester, 3);
    expect(find.text('Private network address → between devices'), findsOneWidget);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a rule done closes the row and says so briefly; an address makes an address rule', (tester) async {
    final core = _RuleCore();
    await _openActivity(tester, _state(core: core, more: [_record(9, '203.0.113.9', 'hy2-main')]));
    await _openRow(tester, 9);
    await tester.tap(find.text('Send 203.0.113.9 direct'));
    await afterAction(tester);
    final rule = core.saved!.rules.first;
    expect((rule.kind, rule.value, rule.action), (RuleKind.ip, '203.0.113.9', RuleAction.direct));
    expect(find.text('203.0.113.9 now goes direct'), findsOneWidget, reason: 'a short note');
    expect(find.text('Send 203.0.113.9 direct'), findsNothing, reason: 'the row closed');
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('203.0.113.9 now goes direct'), findsNothing, reason: 'the note goes away');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a rule that failed stays in the row as an error', (tester) async {
    final core = _RuleCore()..fails = CoreException('the service is gone', status: 503, code: 'core-not-running');
    await _openActivity(tester, _state(core: core), lang: 'ru');
    await _openRow(tester, 2);
    await tester.tap(find.text('Пускать online.bank.example.com через VPN'));
    await afterAction(tester);
    final failed = find.byKey(const Key('activity-rule-failed'));
    expect(failed, findsOneWidget);
    expect(find.descendant(of: failed, matching: find.byIcon(Icons.error_outline_rounded)), findsOneWidget);
    final button = find.text('Пускать online.bank.example.com через VPN');
    expect(button, findsOneWidget, reason: 'the row stays open');
    expect(find.byType(SnackBar), findsNothing);
    expect(find.textContaining('теперь идёт'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a rule the app cannot put in words is shown as the core wrote it', (tester) async {
    const raw = 'network=udp domain=a.example => reject';
    await _openActivity(tester, _state(more: [_record(9, 'a.example', 'hy2-main', rule: raw)]));
    await _openRow(tester, 9);
    expect(find.text('Matched rule:'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('activity-why-raw'))).data, raw);
  });

  testWidgets('"Live" only while the VPN is on and the service answers', (tester) async {
    String live() => tester.widget<Text>(find.byKey(const Key('activity-live'))).data!;
    await _openActivity(tester, _state());
    expect(live(), 'Live');
    await _openActivity(tester, _state(connected: false));
    expect(live(), 'Paused: VPN is off');
    final down = _state()..error = 'core-not-running';
    await _openActivity(tester, down);
    expect(live(), 'Paused: the service is not answering');
  });

  testWidgets('a window of 1100 px shows the whole destination; a phone keeps one row of filters', (tester) async {
    await _openActivity(tester, _state(), size: const Size(1100, 800));
    final dest = tester.renderObject<RenderParagraph>(find.text('online.bank.example.com'));
    expect(dest.didExceedMaxLines, isFalse);
    expect(tester.takeException(), isNull);

    await _openActivity(tester, _state(), size: phone);
    final chips = [
      for (final t in ['All', 'Via VPN', 'Direct', 'Between devices'])
        tester.getTopLeft(find.widgetWithText(ChoiceChip, t)).dy,
    ];
    expect(chips.toSet().length, 1, reason: 'the filters share one line');
    await tester.tap(find.byKey(const Key('activity-by-app')));
    await settle(tester);
    expect(find.text('chrome.exe'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('times and sizes use the same digits in Arabic', (tester) async {
    late String time;
    late String size;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            time = formatTime(context, DateTime(2026, 12, 14, 21, 37));
            size = formatBytes(AppLocalizations.of(context), 5 * 1024 * 1024);
            return const SizedBox();
          },
        ),
      ),
    );
    final arabicIndic = RegExp('[٠-٩]');
    expect(time.contains(arabicIndic), isFalse, reason: time);
    expect(size.contains(arabicIndic), isFalse, reason: size);
    expect(time, contains('21'));
  });
}

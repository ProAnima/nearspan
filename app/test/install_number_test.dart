import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_info.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/core_client.dart';
import 'package:nearspan/core/link_offer.dart';
import 'package:nearspan/core/locale_controller.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/main.dart';

import 'fixtures.dart';
import 'platforms.dart';
import 'screens_test.dart' show FakeCore, afterAction, languages, settle;

String numberOf(int n) => '00000000-0000-4000-8000-${'$n'.padLeft(12, '0')}';

/// A core that replaces the install's number when the statistics go off, as
/// core/daemon does; [answers] false is one of an earlier version.
class NumberCore extends FakeCore {
  NumberCore({this.answers = true, this.refuse = false});
  final bool answers;
  final bool refuse;
  int number = 1;
  List<int> previous = [];
  final closed = <String>[];
  Map<String, dynamic> json = settingsJson()..remove('install_id');

  Map<String, dynamic> _answer() => {
    ...json,
    if (answers) 'install_id': numberOf(number),
    if (answers && previous.isNotEmpty) 'previous_install_ids': [for (final n in previous) numberOf(n)],
  };

  @override
  Future<CoreStatus> status() async => CoreStatus.fromJson(statusJson());

  @override
  Future<LocalSettings> settings() async => LocalSettings.fromJson(_answer());

  @override
  Future<LocalSettings> updateSettings(LocalSettings next) async {
    final sent = next.toJson();
    expect(jsonEncode(sent), isNot(contains('install_id')), reason: 'the number is not a setting');
    final was = json['statistics.enabled'] == true;
    json = {...json, ...sent};
    if (was && json['statistics.enabled'] != true) previous.insert(0, number++);
    return settings();
  }

  @override
  Future<void> closePreviousInstallId(String id) async {
    closed.add(id);
    previous.removeWhere((n) => numberOf(n) == id);
  }

  @override
  Future<Map<String, dynamic>> exportData() async => {'format': 'nearspan.data/v1', 'install_id': numberOf(number)};

  @override
  Future<void> eraseData() async {
    if (refuse) throw CoreException('only an administrator', status: 403, code: 'admin_required');
    if (json['statistics.enabled'] == true) previous.insert(0, number++);
    json = {...json, 'statistics.enabled': false};
    number++;
  }
}

/// [dir] is where the app keeps its files.
typedef Harness = ({NumberCore core, AppState state, LocaleController locale, Directory dir});

/// Settings, scrolled to the statistics switch.
Future<Harness> openPrivacy(
  WidgetTester tester, {
  NumberCore? core,
  String lang = 'ru',
  Size size = const Size(1280, 1000),
}) async {
  final dir = (await tester.runAsync(() => Directory.systemTemp.createTemp('pa-number')))!;
  addTearDown(() => dir.deleteSync(recursive: true));
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final ui = File('${dir.path}/ui.json');
  final c = core ?? NumberCore();
  final state = AppState(c, autostart: const NoAutostart(), offers: ClipboardOffers.besides(ui))
    ..status = CoreStatus.fromJson(statusJson())
    ..settings = await c.settings();
  final locale = LocaleController(ui)..locale = Locale(lang);
  await tester.pumpWidget(NearspanApp(state: state, locale: locale));
  await tester.pump(const Duration(milliseconds: 500));
  final icon = find.byIcon(Icons.tune_rounded);
  await tester.tap(size.width >= 900 ? icon.first : icon.last);
  await settle(tester);
  await tester.ensureVisible(find.byKey(const Key('data-erase')));
  await tester.pump();
  return (core: c, state: state, locale: locale, dir: dir);
}

final row = find.byKey(const Key('install-id'));
final message = find.byKey(const Key('previous-install-id'));
final dialog = find.byKey(const Key('data-erase-dialog'));

Finder within(Finder where, Finder what) => find.descendant(of: where, matching: what);

Future<void> setStatistics(WidgetTester tester, Harness h, bool on) async {
  await tester.runAsync(() => h.state.setShareStats(on));
  await tester.pump();
}

Future<void> press(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(Key(key)));
  await tester.pump();
  await tester.tap(find.byKey(Key(key)));
  await afterAction(tester);
}

/// Presses "Copy" of the number in [where].
Future<void> copyIn(WidgetTester tester, Finder where) async {
  final button = within(where, find.byKey(const Key('install-id-copy')));
  await tester.ensureVisible(button);
  await tester.pump();
  await tester.tap(button);
  await tester.pump();
}

/// The install number in Privacy and in the question about deleting the
/// data (ProAnima Brand `stat-number`, `stat-number-old`).
void main() {
  /// What was copied last.
  String? copied;
  setUp(() {
    copied = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
        return null;
      },
    );
  });

  test('the number comes with the settings and never goes back with them', () {
    final s = LocalSettings.fromJson({
      ...settingsJson(),
      'previous_install_ids': [numberOf(2), 7, numberOf(1)],
    });
    expect(s.installId, installNumber);
    expect(s.previousInstallIds, [numberOf(2), numberOf(1)]);
    final changed = s.copyWith(killSwitch: false);
    expect(changed.installId, installNumber);
    expect(jsonEncode(changed.toJson()), allOf(isNot(contains(installNumber)), isNot(contains(numberOf(1)))));
    expect(LocalSettings.fromJson(const {}).installId, isEmpty, reason: 'a core of an earlier version');
  });

  testWidgets('the row has the number and copies it, with the statistics on and off', (tester) async {
    final core = NumberCore()..json['statistics.enabled'] = false;
    final h = await openPrivacy(tester, core: core);
    for (final on in [false, true]) {
      await setStatistics(tester, h, on);
      expect(within(row, find.text('Номер установки')), findsOneWidget);
      expect(within(row, find.text(numberOf(1))), findsOneWidget);
      expect(message, findsNothing, reason: 'the number is the same: a no to the first question, a yes');
    }
    await copyIn(tester, row);
    expect(copied, numberOf(1));
    expect(find.text('Номер скопирован'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('without a number there is no row and nothing in the question', (tester) async {
    final h = await openPrivacy(tester, core: NumberCore(answers: false));
    await setStatistics(tester, h, false);
    expect(row, findsNothing);
    expect(message, findsNothing);
    await press(tester, 'data-erase');
    expect(dialog, findsOneWidget);
    expect(find.byKey(const Key('install-id-copy')), findsNothing);
  });

  testWidgets('statistics off: the old number stands in place of the row until it is closed', (tester) async {
    final h = await openPrivacy(tester);
    await setStatistics(tester, h, false);
    expect(row, findsNothing, reason: 'two numbers are easy to mix up');
    expect(find.text(numberOf(2)), findsNothing);
    expect(within(message, find.text('Прежний номер установки')), findsOneWidget);
    expect(within(message, find.text(numberOf(1))), findsOneWidget);
    expect(within(message, find.textContaining(appContact)), findsOneWidget);
    await copyIn(tester, message);
    await tester.pump(const Duration(minutes: 1));
    expect(copied, numberOf(1));
    expect(message, findsOneWidget, reason: 'it does not leave by itself');

    await press(tester, 'previous-install-id-close');
    expect(h.core.closed, [numberOf(1)]);
    expect(message, findsNothing);
    expect(within(row, find.text(numberOf(2))), findsOneWidget);
  });

  testWidgets('off, on and off again: the later one first, then the earlier', (tester) async {
    final h = await openPrivacy(tester);
    for (final on in [false, true, false]) {
      await setStatistics(tester, h, on);
    }
    expect(within(message, find.text(numberOf(2))), findsOneWidget);
    expect(find.text(numberOf(1)), findsNothing);
    await press(tester, 'previous-install-id-close');
    expect(within(message, find.text(numberOf(1))), findsOneWidget);
    await press(tester, 'previous-install-id-close');
    expect(within(row, find.text(numberOf(3))), findsOneWidget);
  });

  testWidgets('the installer’s no: the number the core kept is shown at the first look', (tester) async {
    final core = NumberCore()
      ..number = 2
      ..previous = [1]
      ..json['statistics.enabled'] = false;
    final h = await openPrivacy(tester, core: core);
    expect(within(message, find.text(numberOf(1))), findsOneWidget);
    // The core starts again and has forgotten it: the person has not read it yet.
    core.previous = [];
    await tester.runAsync(h.state.refresh);
    await tester.pump();
    expect(within(message, find.text(numberOf(1))), findsOneWidget);
    // Closed is closed, whatever an answer on its way still says.
    await press(tester, 'previous-install-id-close');
    core.previous = [1];
    await tester.runAsync(h.state.refresh);
    await tester.pump();
    expect(message, findsNothing);
  });

  testWidgets('the old number gets into no file and not into the copy of the data', (tester) async {
    final h = await openPrivacy(tester);
    await setStatistics(tester, h, false);
    final copy = (await tester.runAsync(() async {
      await h.locale.setThemeMode('light');
      return h.state.exportData(app: h.locale.toJson());
    }))!;
    expect(copy, contains(numberOf(2)));
    expect(copy, isNot(contains(numberOf(1))));
    final files = h.dir.listSync().whereType<File>();
    expect(files, isNotEmpty);
    for (final f in files) {
      expect(f.readAsStringSync(), isNot(contains(numberOf(1))), reason: f.path);
    }
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the question about deleting names the number first; no message follows', (tester) async {
    final h = await openPrivacy(tester);
    await press(tester, 'data-erase');
    expect(within(dialog, find.text('Номер установки')), findsOneWidget);
    expect(within(dialog, find.text(numberOf(1))), findsOneWidget);
    expect(within(dialog, find.textContaining(appContact)), findsOneWidget);
    await copyIn(tester, dialog);
    expect(copied, numberOf(1));
    expect(within(dialog, find.text('Номер скопирован')), findsOneWidget, reason: 'said in the window itself');

    await press(tester, 'data-erase-confirm');
    expect(h.state.previousInstallIds, isEmpty);
    expect(h.core.closed, [numberOf(1)]);
  });

  testWidgets('with the message open the question names the old number, and the message waits', (tester) async {
    final h = await openPrivacy(tester, core: NumberCore(refuse: true));
    await setStatistics(tester, h, false);
    await press(tester, 'data-erase');
    expect(within(dialog, find.text('Прежний номер установки')), findsOneWidget);
    expect(within(dialog, find.text(numberOf(1))), findsOneWidget);
    expect(find.text(numberOf(2)), findsNothing);
    expect(
      tester.widget<Visibility>(find.ancestor(of: message, matching: find.byType(Visibility)).first).visible,
      isFalse,
    );
    // Not an administrator: nothing went, so the message is back.
    await press(tester, 'data-erase-confirm');
    expect(
      tester.widget<Visibility>(find.ancestor(of: message, matching: find.byType(Visibility)).first).visible,
      isTrue,
    );
    expect(h.core.closed, isEmpty);
  });

  testWidgets('statistics on again with the message open: the question names the present number', (tester) async {
    final h = await openPrivacy(tester);
    await setStatistics(tester, h, false);
    await setStatistics(tester, h, true);
    expect(within(message, find.text(numberOf(1))), findsOneWidget);
    await press(tester, 'data-erase');
    expect(within(dialog, find.text(numberOf(2))), findsOneWidget);
    await press(tester, 'data-erase-confirm');
    expect(h.state.previousInstallIds, [numberOf(1)], reason: 'the question did not name this one');
  });

  for (final lang in languages) {
    for (final width in [360.0, 1280.0]) {
      testWidgets('the message and the question fit in $lang at ${width.toInt()}', (tester) async {
        final h = await openPrivacy(tester, lang: lang, size: Size(width, 900));
        expect(row, findsOneWidget);
        await setStatistics(tester, h, false);
        expect(message, findsOneWidget);
        await press(tester, 'data-erase');
        await copyIn(tester, dialog);
        expect(tester.takeException(), isNull);
      }, variant: variantAt(width));
    }
  }
}

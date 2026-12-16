import 'dart:convert';
import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/core_client.dart';
import 'package:nearspan/core/link_offer.dart';
import 'package:nearspan/core/locale_controller.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/theme/theme.dart';
import 'package:nearspan/ui/your_data.dart';

import 'fixtures.dart';
import 'screens_test.dart' show FakeCore, afterAction, languages;

class DataCore extends FakeCore {
  DataCore({this.refuse = false});
  final bool refuse;
  int erased = 0;

  @override
  Future<Map<String, dynamic>> exportData() async {
    if (refuse) throw CoreException('only an administrator', status: 403, code: 'admin_required');
    return {
      'format': 'nearspan.data/v1',
      'settings': {
        'extra_routes': [
          {'id': 'u-1', 'link': 'trojan://secret@pl.example.com:443#own'},
        ],
      },
    };
  }

  @override
  Future<void> eraseData() async {
    if (refuse) throw CoreException('only an administrator', status: 403, code: 'admin_required');
    erased++;
  }
}

class Harness {
  Harness(this.core, this.state, this.locale, this.dir);
  final DataCore core;
  final AppState state;
  final LocaleController locale;
  final Directory dir;
}

Future<Harness> pumpBlock(WidgetTester tester, {bool refuse = false, String lang = 'ru'}) async {
  final dir = (await tester.runAsync(() => Directory.systemTemp.createTemp('pa-data')))!;
  addTearDown(() => dir.deleteSync(recursive: true));
  final core = DataCore(refuse: refuse);
  final ui = File('${dir.path}/ui.json');
  final state = AppState(core, autostart: const NoAutostart(), offers: ClipboardOffers.besides(ui))
    ..status = CoreStatus.fromJson(statusJson())
    ..settings = LocalSettings.fromJson(settingsJson());
  final locale = LocaleController(ui)
    ..code = 'ru'
    ..themeMode = 'dark'
    ..crashReports = 'never';
  await tester.runAsync(() async {
    await ui.writeAsString('{"language":"ru"}');
    await File('${dir.path}/clipboard.json').writeAsString('{}');
  });
  tester.view.physicalSize = const Size(900, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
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
        body: ListenableBuilder(
          listenable: state,
          builder: (_, _) => YourDataBlock(state: state, locale: locale),
        ),
      ),
    ),
  );
  return Harness(core, state, locale, dir);
}

/// "Your data" in Privacy: a copy in a file and the deletion (ProAnima
/// Brand `set-data`, `sec-data-delete`).
void main() {
  late SaveTextFile realSave;
  setUp(() => realSave = saveDataFile);
  tearDown(() => saveDataFile = realSave);

  testWidgets('a copy of the core’s data and the app’s own settings is saved to a file', (tester) async {
    final h = await pumpBlock(tester);
    String? name, text;
    saveDataFile = (n, t) async {
      name = n;
      text = t;
      return r'D:\Backups\nearspan-data.json';
    };
    await tester.tap(find.byKey(const Key('data-export')));
    await afterAction(tester);
    expect(name, matches(RegExp(r'^nearspan-data-\d{4}-\d{2}-\d{2}\.json$')));
    final doc = jsonDecode(text!) as Map<String, dynamic>;
    expect(doc['format'], 'nearspan.data/v1');
    expect(jsonEncode(doc['settings']), contains('secret@pl.example.com'), reason: 'the person’s own links');
    expect(doc['app'], containsPair('theme.mode', 'dark'));
    expect(doc['app'], containsPair('crash_reports', 'never'));
    expect(find.textContaining(r'D:\Backups\nearspan-data.json'), findsOneWidget);
    expect(h.core.erased, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('deleting asks first; Cancel deletes nothing', (tester) async {
    final h = await pumpBlock(tester);
    await tester.tap(find.byKey(const Key('data-erase')));
    await tester.pumpAndSettle();
    expect(find.text('Удалить ваши данные?'), findsOneWidget);
    expect(find.textContaining('Отменить это нельзя'), findsOneWidget);
    await tester.tap(find.byKey(const Key('data-erase-cancel')));
    await tester.pumpAndSettle();
    expect(h.core.erased, 0);
    expect(h.locale.themeMode, 'dark');
  });

  testWidgets('after the yes the core’s data and the app’s own go', (tester) async {
    final h = await pumpBlock(tester);
    await tester.tap(find.byKey(const Key('data-erase')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('data-erase-confirm')));
    await afterAction(tester);
    expect(h.core.erased, 1);
    expect(h.locale.code, isNull, reason: 'the language follows the system again');
    expect(h.locale.themeMode, 'system');
    expect(h.locale.crashReports, 'ask');
    final left = (await tester.runAsync(() => h.dir.list().map((e) => e.path).toList()))!;
    expect(left, isEmpty, reason: 'ui.json and clipboard.json go');
    expect(find.text('Ваши данные удалены'), findsOneWidget);
  });

  testWidgets('a user who is not an administrator is told so, and nothing goes', (tester) async {
    final h = await pumpBlock(tester, refuse: true);
    var saved = false;
    saveDataFile = (_, _) async {
      saved = true;
      return '';
    };
    await tester.tap(find.byKey(const Key('data-export')));
    await afterAction(tester);
    expect(saved, isFalse);
    expect(find.textContaining('только администратор'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));

    await tester.tap(find.byKey(const Key('data-erase')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('data-erase-confirm')));
    await afterAction(tester);
    expect(h.locale.themeMode, 'dark', reason: 'the app keeps its settings when the core kept its data');
    expect(find.textContaining('только администратор'), findsOneWidget);
  });

  for (final lang in languages) {
    testWidgets('the block fits in $lang', (tester) async {
      await pumpBlock(tester, lang: lang);
      expect(find.byKey(const Key('data-erase')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

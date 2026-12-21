import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart' show XFile;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/core_client.dart';
import 'package:nearspan/core/file_dialogs.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/core/rule_set_files.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/ui/exceptions_screen.dart';
import 'package:nearspan/ui/rule_sets.dart';

import 'file_dialogs_test.dart' show FakeDialogs, answerCore, nameOf;
import 'fixtures.dart';
import 'screens_test.dart' show desktop, phone, pumpApp, settle;
import 'services_test.dart' show ServiceCore, serviceState;

/// A core that keeps own sets the way the real one does (ids, status) and
/// remembers what it was asked.
class SetCore extends ServiceCore {
  SetCore({List<OwnRuleSet> own = const [], bool relay = true}) {
    sets.addAll(own);
    relaySets = relay ? (statusJson()['rule_sets'] as List).cast<Map<String, dynamic>>() : const [];
    _sync();
  }

  final sets = <OwnRuleSet>[];
  late List<Map<String, dynamic>> relaySets;
  final created = <OwnRuleSet>[];
  final deleted = <String>[];
  final imports = <({bool dryRun, List<({String file, Map<String, dynamic> set})> files})>[];

  /// Refuses the next save with this code and entry.
  ({String code, String entry})? refuse;
  RuleSetImportReport importAnswer = const RuleSetImportReport();
  RuleSetImportReport? dryAnswer;

  void _sync() {
    statusNow = {
      ...statusNow,
      'rule_sets': [
        for (final s in sets)
          {'id': s.id, 'label': s.name, 'action': s.action.name, 'count': s.count, 'enabled': true, 'source': 'own'},
        ...relaySets,
      ],
    };
  }

  @override
  Future<List<OwnRuleSet>> ruleSets() async => List.of(sets);

  /// The quick modes asked for.
  final modes = <String>[];

  @override
  Future<CoreStatus> setMode(String mode) async {
    modes.add(mode);
    statusNow = {...statusNow, 'mode': mode};
    return CoreStatus.fromJson(statusNow);
  }

  @override
  Future<OwnRuleSet> ruleSet(String id) async => sets.firstWhere((s) => s.id == id);

  @override
  Future<OwnRuleSet> createRuleSet(OwnRuleSet set) async {
    final r = refuse;
    if (r != null) {
      refuse = null;
      throw CoreException('refused', status: 400, code: r.code, entry: r.entry);
    }
    created.add(set);
    final stored = OwnRuleSet(
      id: 'own.s${sets.length}',
      name: set.name,
      action: set.action,
      domains: set.domains,
      ips: set.ips,
      apps: set.apps,
    );
    sets.add(stored);
    _sync();
    return stored;
  }

  @override
  Future<OwnRuleSet> updateRuleSet(String id, OwnRuleSet set) async {
    final i = sets.indexWhere((s) => s.id == id);
    sets[i] = OwnRuleSet(
      id: id,
      name: set.name,
      action: set.action,
      domains: set.domains,
      ips: set.ips,
      apps: set.apps,
    );
    created.add(set);
    _sync();
    return sets[i];
  }

  @override
  Future<void> deleteRuleSet(String id) async {
    deleted.add(id);
    sets.removeWhere((s) => s.id == id);
    _sync();
  }

  @override
  Future<RuleSetImportReport> importRuleSets(
    List<({String file, Map<String, dynamic> set})> files, {
    bool dryRun = false,
  }) async {
    imports.add((dryRun: dryRun, files: files));
    return dryRun ? (dryAnswer ?? importAnswer) : importAnswer;
  }
}

/// File input and output without a picker: what "the user chose".
class FakeIo implements RuleSetIo {
  List<SetFileRead>? toImport;
  final exported = <List<OwnRuleSet>>[];
  String? allFiles;

  @override
  Future<List<SetFileRead>?> pickImport({required String allFiles}) async {
    this.allFiles = allFiles;
    return toImport;
  }

  @override
  Future<({int count, String folder})?> export(List<OwnRuleSet> sets) async {
    exported.add(sets);
    return (count: sets.length, folder: r'C:\Sets');
  }
}

AppState setsState(SetCore core) {
  final s = serviceState(core);
  s.status = CoreStatus.fromJson(core.statusNow);
  return s;
}

Future<void> openExceptions(WidgetTester tester, AppState state, {String lang = 'en', Size size = desktop}) async {
  await pumpApp(tester, state, lang, size);
  final icon = find.byIcon(Icons.alt_route_rounded);
  await tester.tap(size.width >= 900 ? icon.first : icon.last);
  await settle(tester);
}

Future<void> tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
}

Future<void> done(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await settle(tester);
}

const work = OwnRuleSet(
  id: 'own.work-0a0a0a',
  name: 'Work',
  action: RuleAction.proxy,
  domains: ['example.com', 'example.org'],
  ips: ['192.0.2.0/24'],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeIo io;
  setUp(() => RuleSetIo.instance = io = FakeIo());

  group('lines of the editor', () {
    test('domains, addresses and apps, the wrong lines by number', () {
      final lines = parseSetLines(
        'example.com\n\n# a comment\nhttps://WWW.Example.org/path\n*.example.net\nnot a domain\n'
        '192.0.2.1\n[2001:db8::1]\nexample.com\nexample.123\nпример.рф\n.example.com.\n1.2.3\n'
        'Steam.exe\ncom.example.bank\ncom.example.*\ncom.*.bank\nC:\\Games\\game.exe',
      );
      expect(lines.badLines, [6, 10, 13, 17, 18]);
      expect(lines.domains, [
        'example.com',
        'https://WWW.Example.org/path',
        '*.example.net',
        'example.com',
        'пример.рф',
        '.example.com.',
      ]);
      expect(lines.ips, ['192.0.2.1', '[2001:db8::1]']);
      // A package name is an app, not a domain the other way round.
      expect(lines.apps, ['Steam.exe', 'com.example.bank', 'com.example.*']);
      // example.com three times counts once.
      expect(lines.count, 9);
      expect(setApp('com.example.*'), 'com.example.*');
      expect(setApp('www.example.com'), isNull);
      expect(linesOf('a\n b \nb', 'b'), [2, 3]);
    });

    test('a domain as the core reads it', () {
      expect(normalizeSetDomain('http://user@Example.com:8080/x?y'), 'example.com');
      expect(normalizeSetDomain('www.example'), 'www.example');
      // A whole zone only when written as one: a bare word is an app's name
      // typed by mistake far more often.
      expect(normalizeSetDomain('example'), isNull);
      expect(normalizeSetDomain('Telegram'), isNull);
      expect(normalizeSetDomain('.example'), 'example');
      expect(normalizeSetDomain('*.telegram'), 'telegram');
      expect(normalizeSetDomain('.рф'), 'xn--p1ai');
      expect(normalizeSetDomain('пример.РФ'), 'xn--e1afmkfd.xn--p1ai');
      expect(normalizeSetDomain('example.123'), isNull);
      expect(normalizeSetDomain('192.0.2.1'), isNull);
      expect(normalizeSetDomain('exa_mple.com'), isNull);
      expect(setText(work), 'example.com\nexample.org\n192.0.2.0/24');
      // Stored as the core keeps them: shown so that they are read back the
      // same way, a zone with its dot, a name in its own script.
      const zones = OwnRuleSet(name: 'x', action: RuleAction.block, domains: ['telegram', 'xn--e1afmkfd.xn--p1ai']);
      expect(setText(zones), '.telegram\nпример.рф');
      expect(parseSetLines(setText(zones)).badLines, isEmpty);
      expect(setBareWord(' Telegram '), 'Telegram');
      expect(setBareWord('steam2'), isNull);
      expect(setBareWord('Телеграм'), isNull);
      expect(
        setText(const OwnRuleSet(name: 'x', action: RuleAction.direct, ips: ['192.0.2.0/24'], apps: ['Steam.exe'])),
        '192.0.2.0/24\nSteam.exe',
      );
      expect(
        setText(const OwnRuleSet(name: 'x', action: RuleAction.block, ips: ['192.0.2.1/32', '2001:db8::1/128'])),
        '192.0.2.1\n2001:db8::1',
      );
    });
  });

  group('file names', () {
    test('a safe name for every set', () {
      expect(setFileBase('Work sites'), 'Work-sites');
      expect(setFileBase(r'..\..\Windows/System32: evil?*'), 'Windows-System32-evil');
      expect(setFileBase('CON'), 'set-CON');
      expect(setFileBase('nul.backup'), 'set-nul.backup');
      expect(setFileBase('   '), 'rule-set');
      expect(setFileBase('...'), 'rule-set');
      expect(setFileBase('Рабочие сайты'), 'Рабочие-сайты');
      expect(setFileBase('a\u0000b\nc'), 'a-b-c');
      final long = setFileBase('я' * 200);
      expect(long.runes.length, lessThanOrEqualTo(60));
      expect(utf8.encode(long).length, lessThanOrEqualTo(180));
    });

    test('two sets never get one file, and a taken name is not used', () {
      expect(setFileNames(['Work', 'work', 'Work'], taken: ['WORK.nearspan-set.json']), [
        'Work-2.nearspan-set.json',
        'work-3.nearspan-set.json',
        'Work-4.nearspan-set.json',
      ]);
    });

    test('a file holds the set without its switch or route', () {
      final j = jsonDecode(ruleSetFileJson(work)) as Map<String, dynamic>;
      expect(j.keys, ['schema', 'id', 'name', 'action', 'domains', 'ips']);
      expect(j['schema'], 'nearspan.rule-set/v1');
      expect(j['action'], 'proxy');
      const apps = OwnRuleSet(name: 'Apps', action: RuleAction.direct, apps: ['com.example.bank', 'Steam.exe']);
      final withApps = jsonDecode(ruleSetFileJson(apps)) as Map<String, dynamic>;
      expect(withApps['apps'], ['com.example.bank', 'Steam.exe']);
      // A file without "apps" (written before sets held apps) reads as none.
      final read = parseSetFile('a.nearspan-set.json', utf8.encode(ruleSetFileJson(work)))!;
      expect(read.set!['apps'], isEmpty);
      expect(parseSetFile('b.nearspan-set.json', utf8.encode(ruleSetFileJson(apps)))!.set!['apps'], apps.apps);
      expect(
        parseSetFile('c.nearspan-set.json', utf8.encode('{"schema": "nearspan.rule-set/v1", "apps": [1]}'))!.code,
        'json',
      );
    });

    test('counts read right in every language', () async {
      final ru = await AppLocalizations.delegate.load(const Locale('ru'));
      expect([1, 3, 5, 21, 24, 11].map(ru.presetCount).toList(), [
        '1 запись',
        '3 записи',
        '5 записей',
        '21 запись',
        '24 записи',
        '11 записей',
      ]);
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      expect([en.presetCount(1), en.presetCount(3)], ['1 entry', '3 entries']);
      final es = await AppLocalizations.delegate.load(const Locale('es'));
      expect(es.presetCount(1), isNot(es.presetCount(2)));
      // One line or several, never "Строка" for a list because it has 21.
      expect(ru.setBadLinesList('no', '2'), startsWith('Строка 2:'));
      expect(ru.setBadLinesList('yes', '2, 21'), startsWith('Строки 2, 21:'));
    });

    test('an import is summed up without the parts that are 0', () async {
      final ru = await AppLocalizations.delegate.load(const Locale('ru'));
      const two = [(file: 'a', id: 'own.a', name: 'A'), (file: 'b', id: 'own.b', name: 'B')];
      expect(setImportSummary(ru, const RuleSetImportReport(added: two)), 'Импортировано наборов: 2.');
      expect(
        setImportSummary(ru, const RuleSetImportReport(updated: [(file: 'a', id: 'own.a', name: 'A')])),
        'Заменено наборов: 1.',
      );
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      expect(
        setImportSummary(en, const RuleSetImportReport(added: two, updated: [(file: 'c', id: 'own.c', name: 'C')])),
        'Imported 2 sets. Replaced 1 set.',
      );
    });
  });

  group('folders', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('nearspan-sets-'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('export writes every set and replaces nothing', () async {
      File('${dir.path}/Work.nearspan-set.json').writeAsStringSync('keep me');
      final written = await writeSetFolder(dir, [
        work,
        const OwnRuleSet(id: 'own.b', name: 'Work', action: RuleAction.direct, domains: ['example.net']),
      ]);
      expect(written, 2);
      expect(File('${dir.path}/Work.nearspan-set.json').readAsStringSync(), 'keep me');
      final names = dir.listSync().map((e) => e.path.split(RegExp(r'[\\/]')).last).toList()..sort();
      expect(names, ['Work-2.nearspan-set.json', 'Work-3.nearspan-set.json', 'Work.nearspan-set.json']);
      final back = jsonDecode(File('${dir.path}/Work-2.nearspan-set.json').readAsStringSync());
      expect(back['id'], 'own.work-0a0a0a');
    });
  });

  group('files through the dialogs', () {
    late Directory dir;
    late FakeDialogs dialogs;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('nearspan-sets-');
      FileDialogs.instance = dialogs = FakeDialogs();
    });
    tearDown(() {
      FileDialogs.instance = const SystemFileDialogs();
      dir.deleteSync(recursive: true);
    });

    String inDir(String name) => '${dir.path}${Platform.pathSeparator}$name';

    test('import reads the files chosen, each meant as a set file, and says what is wrong', () async {
      File(inDir('Work.nearspan-set.json')).writeAsStringSync(ruleSetFileJson(work));
      File(inDir('plain.json')).writeAsStringSync(ruleSetFileJson(work));
      File(inDir('no-extension')).writeAsStringSync(ruleSetFileJson(work));
      File(inDir('package.json')).writeAsStringSync('{"name": "something else"}');
      File(inDir('broken.nearspan-set.json')).writeAsStringSync('{not json');
      File(inDir('huge.json')).writeAsBytesSync(List.filled(maxRuleSetFileBytes + 1, 32));
      File(inDir('bom.json')).writeAsStringSync('\uFEFF${ruleSetFileJson(work)}');
      File(inDir('bad-types.json')).writeAsStringSync('{"schema": "nearspan.rule-set/v1", "name": "x", "domains": [1]}');
      final names = [
        'Work.nearspan-set.json',
        'plain.json',
        'no-extension',
        'package.json',
        'broken.nearspan-set.json',
        'huge.json',
        'bom.json',
        'bad-types.json',
        'gone.json',
      ];
      dialogs.toOpen = [for (final n in names) XFile(inDir(n))];

      final read = await PlatformRuleSetIo(os: DialogOs.windows).pickImport(allFiles: 'All files');
      expect(dialogs.openGroups!.map((g) => g.label), ['JSON', 'All files']);
      final byFile = {for (final r in read!) r.file: r};
      expect(byFile.keys, names);
      for (final good in ['Work.nearspan-set.json', 'plain.json', 'no-extension', 'bom.json']) {
        expect(byFile[good]!.set!['name'], 'Work', reason: good);
      }
      expect(byFile['package.json']!.code, 'set_schema');
      expect(byFile['broken.nearspan-set.json']!.code, 'json');
      expect(byFile['huge.json']!.code, 'too_large');
      expect(byFile['bad-types.json']!.code, 'json');
      expect(byFile['gone.json']!.code, 'unreadable');
    });

    test('nothing chosen: no import', () async {
      expect(await PlatformRuleSetIo(os: DialogOs.linux).pickImport(allFiles: 'x'), isNull);
    });

    test('export of one set: save as, the set\'s file name offered', () async {
      dialogs.toSave = inDir('Work.nearspan-set.json');
      final written = await PlatformRuleSetIo(os: DialogOs.windows).export([work]);
      expect(dialogs.suggested, 'Work.nearspan-set.json');
      expect(dialogs.saveGroups, [jsonTypeGroup]);
      expect(dialogs.folders, 0);
      expect(written, (count: 1, folder: dir.path));
      expect(jsonDecode(File(inDir('Work.nearspan-set.json')).readAsStringSync())['id'], work.id);
    });

    test('export of several sets: a folder, one file each', () async {
      dialogs.toFolder = dir.path;
      const other = OwnRuleSet(id: 'own.b', name: 'Банк', action: RuleAction.direct, domains: ['example.net']);
      final written = await PlatformRuleSetIo(os: DialogOs.macos).export([work, other]);
      expect(dialogs.suggested, isNull);
      expect(written, (count: 2, folder: dir.path));
      expect(dir.listSync().map((e) => nameOf(e.path)).toSet(), {'Work.nearspan-set.json', 'Банк.nearspan-set.json'});
    });

    test('what export writes, import finds', () async {
      // The name typed without an extension: Linux's dialog adds none.
      dialogs.toSave = inDir('my sets');
      final written = await PlatformRuleSetIo(os: DialogOs.linux).export([work]);
      expect(written!.count, 1);
      final file = File(inDir('my sets.json'));
      expect(file.existsSync(), isTrue);
      // The import's JSON filter shows it.
      expect(jsonTypeGroup.extensions, contains(file.path.split('.').last));
      dialogs.toOpen = [XFile(file.path)];
      final read = await PlatformRuleSetIo(os: DialogOs.linux).pickImport(allFiles: 'x');
      expect(read!.single.set!['id'], work.id);
      expect(read.single.set!['domains'], work.domains);
    });

    test('Android: one set saved as, several into a folder, import through its picker', () async {
      final calls = answerCore(
        (call) => switch (call.method) {
          'saveFile' => true,
          'exportFiles' => 2,
          'pickFiles' => [
            {'name': 'Work.nearspan-set.json', 'bytes': utf8.encode(ruleSetFileJson(work))},
            {'name': 'photo.jpg', 'code': 'too_large'},
          ],
          _ => null,
        },
      );
      final io = PlatformRuleSetIo(os: DialogOs.android);
      expect(await io.export([work]), (count: 1, folder: ''));
      expect(calls.last.method, 'saveFile');
      expect((calls.last.arguments as Map)['name'], 'Work.nearspan-set.json');
      const other = OwnRuleSet(id: 'own.b', name: 'B', action: RuleAction.direct, domains: ['example.net']);
      expect(await io.export([work, other]), (count: 2, folder: ''));
      expect(calls.last.method, 'exportFiles');
      final read = await io.pickImport(allFiles: 'x');
      expect(calls.last.arguments, {'maxBytes': maxRuleSetFileBytes});
      expect(read!.first.set!['name'], 'Work');
      expect(read.last.code, 'too_large');
      expect(dialogs.openGroups, isNull);
    });

    test('iOS: export goes to the export sheet, one set or several', () async {
      final calls = answerCore((call) => ((call.arguments as Map)['files'] as List).length);
      final io = PlatformRuleSetIo(os: DialogOs.ios);
      expect(await io.export([work]), (count: 1, folder: ''));
      const other = OwnRuleSet(id: 'own.b', name: 'B', action: RuleAction.direct, domains: ['example.net']);
      expect(await io.export([work, other]), (count: 2, folder: ''));
      expect(calls.map((c) => c.method), ['exportFiles', 'exportFiles']);
      expect(((calls.last.arguments as Map)['files'] as List).map((f) => (f as Map)['name']), [
        'Work.nearspan-set.json',
        'B.nearspan-set.json',
      ]);
    });
  });

  testWidgets('no sets: a line on what a set is, New and Import', (tester) async {
    final core = SetCore(relay: false);
    await openExceptions(tester, setsState(core));
    expect(find.byKey(const Key('sets-empty')), findsOneWidget);
    expect(find.textContaining('A set is a list of sites'), findsOneWidget);
    expect(find.byKey(const Key('set-new')), findsOneWidget);
    expect(find.byKey(const Key('set-import')), findsOneWidget);
    expect(find.byKey(const Key('set-export')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('own and relay sets: edit and delete for own, copy for the relay', (tester) async {
    final core = SetCore(own: [work]);
    await openExceptions(tester, setsState(core));
    expect(find.text('Work'), findsOneWidget);
    // A subheading over the relay's sets and a line on each of them.
    expect(find.text('From the relay'), findsNWidgets(3));
    expect(find.text('My sets'), findsOneWidget);
    expect(find.byKey(const Key('sets-order')), findsOneWidget);
    expect(find.byTooltip('Edit set'), findsOneWidget);
    expect(find.byTooltip('Delete set'), findsOneWidget);
    // The relay's set has a labelled button, not a bare icon.
    expect(find.widgetWithText(TextButton, 'Copy to mine'), findsNWidgets(2));
    expect(find.text('My set'), findsOneWidget);
    // Own sets first: they win over the relay's.
    expect(tester.getTopLeft(find.text('Work')).dy, lessThan(tester.getTopLeft(find.text('Сайты партнёров')).dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new set: name, action, lines; the core gets the lines', (tester) async {
    final core = SetCore(relay: false);
    await openExceptions(tester, setsState(core));
    await tapVisible(tester, find.byKey(const Key('set-new')));
    await settle(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(find.byKey(const Key('set-name')), '  Work  ');
    await tester.enterText(find.byKey(const Key('set-entries')), 'example.com\n192.0.2.0/24\nexample.com\nSteam.exe');
    await tester.pump();
    expect(find.text('Entries: 3'), findsOneWidget);
    await tester.tap(find.text('Block').last);
    await tester.pump();
    expect(find.widgetWithText(FilledButton, 'Create set'), findsOneWidget);
    await tester.tap(find.byKey(const Key('set-save')));
    await done(tester);
    expect(core.created.single.name, 'Work');
    expect(core.created.single.action, RuleAction.block);
    expect(core.created.single.domains, ['example.com', 'example.com']);
    expect(core.created.single.ips, ['192.0.2.0/24']);
    expect(core.created.single.apps, ['Steam.exe']);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Work'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wrong lines are named and nothing is sent; a line the core refuses is named too', (tester) async {
    final core = SetCore(own: [work], relay: false);
    await openExceptions(tester, setsState(core));
    await tapVisible(tester, find.byTooltip('Edit set'));
    await settle(tester);
    // The editor loads the set's entries from the core.
    expect(find.text('Entries: 3'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('set-entries')),
      'example.com\nnot a domain\n192.0.2.0/24\nexample.123',
    );
    await tester.pump();
    expect(find.textContaining('not a domain, IP address or app', findRichText: true), findsOneWidget);
    expect(find.byKey(const Key('set-line-2')), findsOneWidget);
    expect(find.byKey(const Key('set-line-4')), findsOneWidget);
    // A number takes the cursor to its line.
    await tester.tap(find.byKey(const Key('set-line-4')));
    await tester.pump();
    final entries = tester.widget<TextField>(find.byKey(const Key('set-entries'))).controller!;
    expect(entries.selection.textInside(entries.text), 'example.123');
    await tester.tap(find.byKey(const Key('set-save')));
    await done(tester);
    expect(core.created, isEmpty);
    expect(find.byType(AlertDialog), findsOneWidget);

    // Empty name.
    await tester.enterText(find.byKey(const Key('set-name')), ' ');
    await tester.enterText(find.byKey(const Key('set-entries')), 'example.com\nbücher.example');
    await tester.tap(find.byKey(const Key('set-save')));
    await done(tester);
    expect(find.text('Enter a name'), findsOneWidget);
    expect(core.created, isEmpty);

    // Fixed: the edit is sent.
    await tester.enterText(find.byKey(const Key('set-name')), 'Work');
    await tester.tap(find.byKey(const Key('set-save')));
    await done(tester);
    expect(core.created.single.domains, ['example.com', 'bücher.example']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a refused entry from the core is shown on its line', (tester) async {
    final core = SetCore(relay: false);
    await openExceptions(tester, setsState(core));
    await tapVisible(tester, find.byKey(const Key('set-new')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('set-name')), 'Sites');
    await tester.enterText(find.byKey(const Key('set-entries')), 'example.com\nbücher.example');
    core.refuse = (code: 'set_domain', entry: 'bücher.example');
    await tester.tap(find.byKey(const Key('set-save')));
    await done(tester);
    expect(find.textContaining('Line ', findRichText: true), findsOneWidget);
    expect(find.byKey(const Key('set-line-2')), findsOneWidget);
    // Going to the line keeps it marked.
    await tester.tap(find.byKey(const Key('set-line-2')));
    await tester.pump();
    expect(find.byKey(const Key('set-line-2')), findsOneWidget);
    expect(find.text('Not a domain, IP address or app: bücher.example'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('delete asks first', (tester) async {
    final core = SetCore(own: [work], relay: false);
    await openExceptions(tester, setsState(core));
    await tapVisible(tester, find.byTooltip('Delete set'));
    await settle(tester);
    expect(find.text('Delete the set Work?'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Delete set'), findsOneWidget);
    await tester.tap(find.text('Back'));
    await settle(tester);
    expect(core.deleted, isEmpty);
    await tapVisible(tester, find.byTooltip('Delete set'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('set-delete-confirm')));
    await done(tester);
    expect(core.deleted, ['own.work-0a0a0a']);
    expect(find.byKey(const Key('sets-empty')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('import: one question before replacing, then a summary with the reasons', (tester) async {
    final core = SetCore(own: [work], relay: false);
    io.toImport = [
      const SetFileRead('Work.nearspan-set.json', set: {'schema': ruleSetFileSchema, 'id': 'own.work-0a0a0a'}),
      const SetFileRead('New.nearspan-set.json', set: {'schema': ruleSetFileSchema}),
      const SetFileRead('bad.nearspan-set.json', set: {'schema': ruleSetFileSchema}),
      const SetFileRead('huge.nearspan-set.json', code: 'too_large'),
    ];
    core.importAnswer = const RuleSetImportReport(
      added: [(file: 'New.nearspan-set.json', id: 'own.new', name: 'New')],
      updated: [(file: 'Work.nearspan-set.json', id: 'own.work-0a0a0a', name: 'Work')],
      skipped: [(file: 'bad.nearspan-set.json', code: 'set_domain', entry: 'not a domain')],
    );
    await openExceptions(tester, setsState(core));
    expect(find.widgetWithText(OutlinedButton, 'Import'), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('set-import')));
    await done(tester);
    // The dialog's filter that shows every file, in the app's language.
    expect(io.allFiles, 'All files');
    expect(find.text('Replace sets?'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Replace sets'), findsOneWidget);
    expect(find.textContaining('Work  (Work.nearspan-set.json)'), findsOneWidget);
    expect(core.imports.single.dryRun, isTrue);
    expect(core.imports.single.files.map((f) => f.file), [
      'Work.nearspan-set.json',
      'New.nearspan-set.json',
      'bad.nearspan-set.json',
    ]);
    await tester.tap(find.byKey(const Key('set-import-replace')));
    await done(tester);
    expect(core.imports.last.dryRun, isFalse);
    expect(find.text('Imported 1 set. Replaced 1 set. Skipped 2 files.'), findsOneWidget);
    expect(find.textContaining('huge.nearspan-set.json', findRichText: true), findsOneWidget);
    expect(find.textContaining('The file is larger than 2 MB', findRichText: true), findsOneWidget);
    expect(find.textContaining('Not a domain, IP address or app: not a domain', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Close'));
    await settle(tester);

    // Declining the replacement imports nothing.
    core.imports.clear();
    await tapVisible(tester, find.byKey(const Key('set-import')));
    await done(tester);
    await tester.tap(find.text('Back'));
    await done(tester);
    expect(core.imports.length, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('export hands every own set to the files', (tester) async {
    final core = SetCore(own: [work], relay: true);
    await openExceptions(tester, setsState(core));
    await tapVisible(tester, find.byKey(const Key('set-export')));
    await done(tester);
    expect(io.exported.single.single.id, 'own.work-0a0a0a');
    // A message at the bottom says how many and where.
    expect(find.text(r'Files saved: 1. Folder: C:\Sets'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a bare word is explained: an app or a zone is meant', (tester) async {
    final core = SetCore(relay: false);
    await openExceptions(tester, setsState(core), lang: 'ru');
    await tapVisible(tester, find.byKey(const Key('set-new')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('set-entries')), 'example.com\nTelegram\n.telegram');
    await tester.pump();
    expect(find.byKey(const Key('set-line-2')), findsOneWidget);
    expect(find.byKey(const Key('set-line-3')), findsNothing);
    expect(
      find.text(
        'Строка 2: «Telegram» — это не сайт и не приложение. '
        'Программа: Telegram.exe, приложение Android: com.example.app, вся зона: .telegram',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Close asks before typed entries are thrown away', (tester) async {
    final core = SetCore(relay: false);
    await openExceptions(tester, setsState(core));
    await tapVisible(tester, find.byKey(const Key('set-new')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('set-entries')), 'example.com');
    await tester.pump();
    await tester.tap(find.text('Close'));
    await settle(tester);
    expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('unsaved-keep')));
    await settle(tester);
    expect(find.byKey(const Key('set-entries')), findsOneWidget);
    expect(find.text('example.com'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('unsaved-discard')));
    await settle(tester);
    await settle(tester);
    expect(find.byKey(const Key('set-entries')), findsNothing);
    expect(core.created, isEmpty);
  });

  testWidgets('Add keeps what it did not recognise in the field and names it', (tester) async {
    final core = SetCore(relay: false);
    await openExceptions(tester, setsState(core), lang: 'ru');
    final field = find.byType(TextField).first;
    await tester.enterText(field, 'youtube.com почта.рф Telegram ???');
    await tester.pump();
    expect(find.text('Распознано: 2 · не распознано: 2 (Telegram, ???)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('exceptions-add')));
    await done(tester);
    final rules = core.saved!.rules;
    // An international name goes to the core in punycode, shown in its script.
    expect(rules.take(2).map((r) => r.value), ['youtube.com', 'xn--80a1acny.xn--p1ai']);
    expect(find.text('Добавлено 2 правила — напрямую'), findsOneWidget);
    expect(find.text('Не распознаны и остались в поле: Telegram, ???'), findsOneWidget);
    expect(tester.widget<TextField>(field).controller!.text, 'Telegram\n???');
    expect(find.text('почта.рф'), findsOneWidget);

    // One rule through the VPN: the action as it is written, not in lower case.
    await tester.enterText(field, 'https://example.org/watch?v=1');
    await tester.pump();
    await tester.tap(find.text('Через VPN').first);
    await tester.pump();
    await tester.tap(find.byKey(const Key('exceptions-add')));
    await done(tester);
    expect(find.text('Добавлено: example.org — через VPN'), findsOneWidget);
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a removed rule can be brought back where it was', (tester) async {
    final core = SetCore(relay: false);
    final state = setsState(core);
    await openExceptions(tester, state);
    final before = state.settings.rules.map((r) => r.value).toList();
    await tapVisible(tester, find.byTooltip('Remove rule steam.exe'));
    await done(tester);
    expect(core.saved!.rules.map((r) => r.value), isNot(contains('steam.exe')));
    expect(find.text('Rule removed'), findsOneWidget);
    await tester.tap(find.byKey(const Key('rule-undo')));
    await done(tester);
    expect(core.saved!.rules.map((r) => r.value).toList(), before);
  });

  testWidgets('the quick mode is said, with the way back to the rules', (tester) async {
    final core = SetCore(relay: false);
    core.statusNow = {...core.statusNow, 'mode': 'global'};
    final state = setsState(core);
    await openExceptions(tester, state, lang: 'ru');
    expect(find.text('Сейчас режим «всё через VPN»: исключения и наборы не действуют'), findsOneWidget);
    await tester.tap(find.byKey(const Key('exceptions-mode-rules')));
    await done(tester);
    expect(core.modes, ['rules']);
    expect(find.byKey(const Key('exceptions-mode')), findsNothing);
  });

  testWidgets('a rule whose route is gone says so', (tester) async {
    final core = SetCore(relay: false);
    final state = setsState(core);
    state.settings = core.saved = state.settings.copyWith(
      rules: [
        ...state.settings.rules,
        const LocalRule(kind: RuleKind.domain, value: 'gone.example.com', action: RuleAction.proxy, route: 'u-gone'),
      ],
    );
    await openExceptions(tester, state);
    expect(find.text('Via VPN · route removed'), findsOneWidget);
    expect(find.text('through US home proxy'), findsOneWidget);
  });

  testWidgets('Android: apps of a direct set are shown on, chosen apps first, another rule asked about', (
    tester,
  ) async {
    debugAndroidRules = true;
    addTearDown(() => debugAndroidRules = null);
    installedApps = () async => [
      (package: 'org.example.alpha', label: 'Alpha'),
      (package: 'com.bank.app', label: 'Bank'),
      (package: 'org.example.zed', label: 'Zed'),
      (package: 'org.example.blocked', label: 'Blocked'),
    ];
    final core = SetCore(
      own: [
        const OwnRuleSet(id: 'own.banks', name: 'Banks', action: RuleAction.direct, apps: ['com.bank.*']),
      ],
      relay: false,
    );
    final state = setsState(core);
    // The app reads the settings from the core when it starts.
    state.settings = core.saved = state.settings.copyWith(
      rules: [
        const LocalRule(kind: RuleKind.app, value: 'org.example.zed', action: RuleAction.direct),
        const LocalRule(kind: RuleKind.app, value: 'org.example.blocked', action: RuleAction.block),
      ],
    );
    await openExceptions(tester, state, size: phone);
    expect(find.text('A link, domain, IP or app package (com.example.app)'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('app-bypass-pick')),
      300,
      scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first,
    );
    // At the top of the view: the bottom bar does not cover it.
    await tapVisible(tester, find.byKey(const Key('app-bypass-pick')));
    await done(tester);
    final bank = tester.widget<SwitchListTile>(find.byKey(const Key('app-com.bank.app')));
    expect(bank.value, isTrue);
    expect(bank.onChanged, isNull);
    expect(find.textContaining('from set “Banks”'), findsOneWidget);
    // Bank (from the set) and Zed (a rule) before Alpha.
    final order = ['Bank', 'Zed', 'Alpha', 'Blocked'].map((t) => tester.getTopLeft(find.text(t)).dy).toList();
    expect(order[0], lessThan(order[2]));
    expect(order[1], lessThan(order[2]));

    await tester.tap(find.byKey(const Key('app-org.example.blocked')));
    await done(tester);
    expect(find.byKey(const Key('app-bypass-replace')), findsOneWidget);
    expect(
      find.text('It now has the rule “Block”. The app will leave the VPN, and this rule will be replaced.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Back'));
    await done(tester);
    expect(state.settings.rules.last.action, RuleAction.block);
    await tester.tap(find.byKey(const Key('app-org.example.blocked')));
    await done(tester);
    await tester.tap(find.byKey(const Key('app-bypass-replace-ok')));
    await done(tester);
    expect(
      core.saved!.rules.where((r) => r.value == 'org.example.blocked').single.action,
      RuleAction.direct,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the action switch stacks rather than shrinks at 200 %', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openExceptions(tester, setsState(SetCore(relay: false)), lang: 'de', size: phone);
    final choice = tester.widget<SegmentedButton<RuleAction>>(find.byKey(const Key('rule-action')).first);
    expect(choice.direction, Axis.vertical);
    expect(tester.takeException(), isNull);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('390 px at ${(scale * 100).round()} %: the list and the editor page fit', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final core = SetCore(
        own: [
          work,
          const OwnRuleSet(
            id: 'own.x',
            name: 'Очень длинное название набора сайтов для работы и учёбы',
            action: RuleAction.block,
            domains: ['example.net'],
          ),
        ],
      );
      await openExceptions(tester, setsState(core), lang: 'ru', size: phone);
      // The screen's list builds what is near the view: scroll to the sets.
      await tester.scrollUntilVisible(
        find.text('Work'),
        300,
        scrollable: find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first,
      );
      expect(tester.takeException(), isNull);
      await tapVisible(tester, find.byTooltip('Изменить набор').first);
      await settle(tester);
      // On a phone the editor is a page of its own.
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(const Key('set-entries')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('set-entries')), 'example.com\nне домен\n192.0.2.1');
      await tester.pump();
      expect(find.textContaining('Строка ', findRichText: true), findsOneWidget);
      expect(find.byKey(const Key('set-line-2')), findsOneWidget);
      // Save brings the message into view (with a large font Save is under
      // the form).
      await tapVisible(tester, find.byKey(const Key('set-save')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      final at = tester.getRect(find.byKey(const Key('set-problem')));
      expect(at.top, greaterThanOrEqualTo(0));
      expect(at.bottom, lessThanOrEqualTo(phone.height));
      expect(tester.takeException(), isNull);
    });
  }
}

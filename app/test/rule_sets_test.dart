import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/core_client.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/core/rule_set_files.dart';
import 'package:nearspan/l10n/app_localizations.dart';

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

  @override
  bool get picksFiles => false;

  @override
  bool get canExport => true;

  @override
  Future<List<SetFileRead>?> pickImport() async => toImport;

  @override
  Future<int?> export(List<OwnRuleSet> sets) async {
    exported.add(sets);
    return sets.length;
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
      expect(normalizeSetDomain('example'), 'example');
      expect(normalizeSetDomain('example.123'), isNull);
      expect(normalizeSetDomain('192.0.2.1'), isNull);
      expect(normalizeSetDomain('exa_mple.com'), isNull);
      expect(setText(work), 'example.com\nexample.org\n192.0.2.0/24');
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
        '1 адрес',
        '3 адреса',
        '5 адресов',
        '21 адрес',
        '24 адреса',
        '11 адресов',
      ]);
      final en = await AppLocalizations.delegate.load(const Locale('en'));
      expect([en.presetCount(1), en.presetCount(3)], ['1 address', '3 addresses']);
      final es = await AppLocalizations.delegate.load(const Locale('es'));
      expect([es.presetCount(1), es.presetCount(2)], ['1 dirección', '2 direcciones']);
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

    test('import reads set files, not subfolders, and says what is wrong', () async {
      await writeSetFolder(dir, [work]);
      File('${dir.path}/plain.json').writeAsStringSync(ruleSetFileJson(work));
      File('${dir.path}/package.json').writeAsStringSync('{"name": "something else"}');
      File('${dir.path}/broken.nearspan-set.json').writeAsStringSync('{not json');
      File('${dir.path}/other.nearspan-set.json').writeAsStringSync('{"schema": "other/v2"}');
      File('${dir.path}/huge.nearspan-set.json').writeAsBytesSync(List.filled(maxRuleSetFileBytes + 1, 32));
      File('${dir.path}/bom.nearspan-set.json').writeAsStringSync('﻿${ruleSetFileJson(work)}');
      File(
        '${dir.path}/bad-types.nearspan-set.json',
      ).writeAsStringSync('{"schema": "nearspan.rule-set/v1", "name": "x", "domains": [1]}');
      File('${dir.path}/notes.txt').writeAsStringSync('ignored');
      Directory('${dir.path}/sub').createSync();
      File('${dir.path}/sub/deep.nearspan-set.json').writeAsStringSync(ruleSetFileJson(work));

      final read = await readSetFolder(dir);
      final byFile = {for (final r in read) r.file: r};
      expect(byFile.keys.toSet(), {
        'Work.nearspan-set.json',
        'plain.json',
        'broken.nearspan-set.json',
        'other.nearspan-set.json',
        'huge.nearspan-set.json',
        'bom.nearspan-set.json',
        'bad-types.nearspan-set.json',
      });
      expect(byFile['Work.nearspan-set.json']!.set!['name'], 'Work');
      expect(byFile['plain.json']!.set, isNotNull);
      expect(byFile['bom.nearspan-set.json']!.set, isNotNull);
      expect(byFile['broken.nearspan-set.json']!.code, 'json');
      expect(byFile['other.nearspan-set.json']!.code, 'set_schema');
      expect(byFile['huge.nearspan-set.json']!.code, 'too_large');
      expect(byFile['bad-types.nearspan-set.json']!.code, 'json');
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
    expect(find.text('From the relay'), findsNWidgets(2));
    expect(find.byTooltip('Edit set'), findsOneWidget);
    expect(find.byTooltip('Delete set'), findsOneWidget);
    expect(find.byTooltip('Copy to my sets'), findsNWidgets(2));
    expect(find.text('My set'), findsOneWidget);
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
    expect(find.text('Not a domain, IP address or app, lines: 2, 4'), findsOneWidget);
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
    expect(find.text('Not a domain, IP address or app, lines: 2'), findsOneWidget);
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
    await tapVisible(tester, find.byKey(const Key('set-import')));
    await done(tester);
    expect(find.text('Replace sets?'), findsOneWidget);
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
    expect(find.text('Added: 1. Updated: 1. Skipped: 2.'), findsNWidgets(2));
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
    expect(find.text('Files written: 1'), findsOneWidget);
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
      expect(find.text('Не домен, не IP-адрес и не приложение, строки: 2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/core/file_dialogs.dart';

/// The system's dialogs as "the person chose": what was asked is kept.
class FakeDialogs implements FileDialogs {
  List<XFile> toOpen = const [];
  String? toSave;
  String? toFolder;
  List<XTypeGroup>? openGroups;
  String? suggested;
  List<XTypeGroup>? saveGroups;
  var folders = 0;

  @override
  Future<List<XFile>> openFiles(List<XTypeGroup> groups) async {
    openGroups = groups;
    return toOpen;
  }

  @override
  Future<String?> savePath(String suggestedName, List<XTypeGroup> groups) async {
    suggested = suggestedName;
    saveGroups = groups;
    return toSave;
  }

  @override
  Future<String?> folder() async {
    folders++;
    return toFolder;
  }
}

const core = MethodChannel('nearspan/core');

/// Answers the app's channel to the platform side with [answer]; the calls
/// made are kept.
List<MethodCall> answerCore(Object? Function(MethodCall call) answer) {
  final calls = <MethodCall>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(core, (call) async {
    calls.add(call);
    return answer(call);
  });
  addTearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(core, null),
  );
  return calls;
}

String nameOf(String path) => path.split(RegExp(r'[\\/]')).last;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeDialogs dialogs;
  late Directory dir;
  setUp(() {
    FileDialogs.instance = dialogs = FakeDialogs();
    dir = Directory.systemTemp.createTempSync('nearspan-files-');
  });
  tearDown(() {
    FileDialogs.instance = const SystemFileDialogs();
    dir.deleteSync(recursive: true);
  });

  String inDir(String name) => '${dir.path}${Platform.pathSeparator}$name';

  test('the JSON filter names the type in every form a dialog takes', () {
    expect(jsonTypeGroup.extensions, ['json']);
    expect(jsonTypeGroup.mimeTypes, ['application/json']);
    expect(jsonTypeGroup.uniformTypeIdentifiers, ['public.json']);
    expect(jsonTypeGroup.allowsAny, isFalse);
  });

  test('filters of the open dialog: switchable where the system has a list, none where a type is not sure', () {
    for (final os in [DialogOs.windows, DialogOs.linux]) {
      final groups = openTypeGroups(os, allFiles: 'All files');
      expect(groups.first, jsonTypeGroup, reason: '$os');
      expect(groups.last.label, 'All files', reason: '$os');
      expect(groups.last.allowsAny, isTrue, reason: '$os');
    }
    // One set of types on macOS: a group that allows any would turn the
    // filter off.
    expect(openTypeGroups(DialogOs.macos, allFiles: 'x'), [jsonTypeGroup]);
    // iOS: no group, so every file (public.data); Android has its own picker.
    expect(openTypeGroups(DialogOs.ios, allFiles: 'x'), isEmpty);
    expect(openTypeGroups(DialogOs.android, allFiles: 'x'), isEmpty);
  });

  test('chosen files are read, never past the limit', () async {
    File(inDir('a.json')).writeAsStringSync('{"a": 1}');
    File(inDir('edge.json')).writeAsBytesSync(List.filled(10, 32));
    File(inDir('big.json')).writeAsBytesSync(List.filled(11, 32));
    dialogs.toOpen = [
      XFile(inDir('a.json')),
      XFile(inDir('edge.json')),
      XFile(inDir('big.json')),
      XFile(inDir('gone.json')),
    ];
    final files = await chooseFilesToOpen(maxBytes: 10, allFiles: 'Все файлы', os: DialogOs.windows);
    expect(dialogs.openGroups!.last.label, 'Все файлы');
    expect(files!.map((f) => f.name), ['a.json', 'edge.json', 'big.json', 'gone.json']);
    expect(String.fromCharCodes(files[0].bytes!), '{"a": 1}');
    expect(files[1].bytes, hasLength(10));
    expect(files[2].bytes, isNull);
    expect(files[2].code, 'too_large');
    expect(files[3].code, 'unreadable');
  });

  test('nothing chosen: null', () async {
    expect(await chooseFilesToOpen(maxBytes: 10, allFiles: 'x', os: DialogOs.macos), isNull);
    expect(dialogs.openGroups, [jsonTypeGroup]);
  });

  test("Android's picker: any file, read on the platform side", () async {
    final calls = answerCore(
      (_) => [
        {'name': 'Work.nearspan-set.json', 'bytes': Uint8List.fromList('{}'.codeUnits)},
        {'name': 'video.mp4', 'code': 'too_large'},
        {'name': 'odd'},
        'not a map',
      ],
    );
    final files = await chooseFilesToOpen(maxBytes: 2048, allFiles: 'x', os: DialogOs.android);
    expect(calls.single.method, 'pickFiles');
    expect(calls.single.arguments, {'maxBytes': 2048});
    expect(dialogs.openGroups, isNull);
    expect(files!.map((f) => (f.name, f.code)), [
      ('Work.nearspan-set.json', ''),
      ('video.mp4', 'too_large'),
      ('odd', 'unreadable'),
    ]);
    expect(files.first.bytes, '{}'.codeUnits);

    answerCore((_) => null);
    expect(await chooseFilesToOpen(maxBytes: 1, allFiles: 'x', os: DialogOs.android), isNull);
  });

  test('a saved file ends in .json', () {
    expect(jsonPath('backup'), 'backup.json');
    expect(jsonPath('backup.'), 'backup.json');
    expect(jsonPath('backup.json'), 'backup.json');
    expect(jsonPath('BACKUP.JSON'), 'BACKUP.JSON');
    expect(jsonPath('backup.txt'), 'backup.txt.json');
  });

  test('save: the name offered with the JSON filter, .json added to a name typed without it', () async {
    dialogs.toSave = inDir('backup');
    final path = await saveJsonFile('nearspan-data-2026-12-21.json', '{"x": 1}', os: DialogOs.windows);
    expect(dialogs.suggested, 'nearspan-data-2026-12-21.json');
    expect(dialogs.saveGroups, [jsonTypeGroup]);
    expect(path, inDir('backup.json'));
    expect(File(inDir('backup.json')).readAsStringSync(), '{"x": 1}');
    expect(File(inDir('backup')).existsSync(), isFalse);
  });

  test('save: a file is replaced only when the dialog asked about that name', () async {
    File(inDir('old.json')).writeAsStringSync('old');
    File(inDir('taken.json')).writeAsStringSync('taken');

    // Windows and macOS ask before they return a file that is there.
    dialogs.toSave = inDir('old.json');
    expect(await saveJsonFile('a.json', 'new', os: DialogOs.windows), inDir('old.json'));
    expect(File(inDir('old.json')).readAsStringSync(), 'new');

    // Linux's dialog does not promise to ask.
    expect(await saveJsonFile('a.json', 'linux', os: DialogOs.linux), inDir('old-2.json'));
    expect(File(inDir('old.json')).readAsStringSync(), 'new');
    expect(File(inDir('old-2.json')).readAsStringSync(), 'linux');

    // ".json" added: the dialog asked about another name.
    dialogs.toSave = inDir('taken');
    expect(await saveJsonFile('a.json', 'mine', os: DialogOs.macos), inDir('taken-2.json'));
    expect(File(inDir('taken.json')).readAsStringSync(), 'taken');

    // Upper case stays as typed.
    dialogs.toSave = inDir('UP.JSON');
    expect(await saveJsonFile('a.json', 'up', os: DialogOs.linux), inDir('UP.JSON'));
    expect(dir.listSync().map((e) => nameOf(e.path)).toSet(), {
      'old.json',
      'old-2.json',
      'taken.json',
      'taken-2.json',
      'UP.JSON',
    });
  });

  test('save cancelled: nothing written', () async {
    expect(await saveJsonFile('a.json', 'x', os: DialogOs.windows), isNull);
    expect(dir.listSync(), isEmpty);
  });

  test("save on Android and iOS: the system's own sheet", () async {
    var calls = answerCore((call) => call.method == 'saveFile' ? true : null);
    expect(await saveJsonFile('Work.nearspan-set.json', '{}', os: DialogOs.android), '');
    expect(calls.single.method, 'saveFile');
    expect(calls.single.arguments, {'name': 'Work.nearspan-set.json', 'content': '{}'});

    answerCore((_) => false);
    expect(await saveJsonFile('a.json', '{}', os: DialogOs.android), isNull);

    calls = answerCore((call) => call.method == 'exportFiles' ? 1 : null);
    expect(await saveJsonFile('nearspan-data.json', '{}', os: DialogOs.ios), '');
    expect(calls.single.arguments, {
      'files': [
        {'name': 'nearspan-data.json', 'content': '{}'},
      ],
    });

    answerCore((_) => null);
    expect(await saveJsonFile('a.json', '{}', os: DialogOs.ios), isNull);
    expect(dialogs.suggested, isNull);
  });
}

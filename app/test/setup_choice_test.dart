import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/core/locale_controller.dart';

/// The language picked in the installer's window reaches the app once
/// (ProAnima Brand rule `inst-handoff`, `standard.handoff`).
void main() {
  late Directory dir;
  late File ui;
  late File choice;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('pa-setup-choice');
    ui = File('${dir.path}/ui.json');
    choice = File('${dir.path}/setup-choice.json');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<LocaleController> start() async {
    final locale = LocaleController(ui);
    await locale.load();
    await locale.takeSetupChoice(choice);
    return locale;
  }

  test('the installer’s language is taken once, then Settings decide', () async {
    choice.writeAsStringSync('{"language": "zh-Hans", "written_at": 1797000000}\n');
    var locale = await start();
    expect(locale.code, 'zh-Hans');
    expect(locale.setupHandoff, 1797000000);

    // The person picks English in Settings; the same file does not undo it.
    await locale.set('en');
    locale = await start();
    expect(locale.code, 'en');

    // A later install where the person picked a language again is a new choice.
    choice.writeAsStringSync('{"language": "pt-BR", "written_at": 1797100000}\n');
    locale = await start();
    expect(locale.code, 'pt-BR');
  });

  test('no file, a broken one or a language outside the set change nothing', () async {
    var locale = await start();
    expect(locale.code, isNull, reason: 'no choice: follow the system');

    choice.writeAsStringSync('{"language": "ru"');
    locale = await start();
    expect(locale.code, isNull);

    choice.writeAsStringSync('{"language": "ru", "written_at": "soon"}');
    locale = await start();
    expect(locale.code, isNull);

    choice.writeAsStringSync('{"language": "xx", "written_at": 5}');
    locale = await start();
    expect(locale.code, isNull);
    expect(locale.setupHandoff, 5, reason: 'counted as taken: not looked at again');
  });

  test('an older code of the same language is read', () async {
    choice.writeAsStringSync('{"language": "pt", "written_at": 9}');
    expect((await start()).code, 'pt-BR');
  });

  test('the brand’s examples are read as every product reads them', () async {
    // client/vectors/setup.json of the brand, one copy for the core and the app.
    final cases = jsonDecode(File('../core/service/testdata/setup-choice.json').readAsStringSync())['read'] as List;
    for (final c in cases) {
      if (ui.existsSync()) ui.deleteSync();
      choice.writeAsStringSync(c['text'] as String);
      final locale = await start();
      final read = c['choice'] as Map?;
      expect(locale.setupHandoff, read?['written_at'], reason: c['text'] as String);
      expect(locale.code, read?['language'], reason: c['text'] as String);
    }
  });

  test('a file with the answer about statistics alone leaves the language', () async {
    choice.writeAsStringSync('{"statistics": true, "written_at": 1798500000}');
    final locale = await start();
    expect(locale.code, isNull);
    expect(locale.setupHandoff, 1798500000);
  });

  test('only Windows has an installer to hand anything over', () {
    expect(LocaleController.setupChoiceFile() != null, Platform.isWindows);
  });
}

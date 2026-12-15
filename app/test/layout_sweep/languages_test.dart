// The sweep has a file for every language of the app. Not tagged: a quick
// check that runs with the unit tests, so a new language is not left out
// of the sweep.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/l10n/app_localizations.dart';

import 'sweep.dart';

void main() {
  test('every language of the app has its sweep file', () {
    final app = AppLocalizations.supportedLocales.map((l) => l.languageCode).toSet();
    expect(sweepLanguages.toSet(), app);
    for (final lang in sweepLanguages) {
      final file = File('test/layout_sweep/${lang}_test.dart');
      expect(file.existsSync(), isTrue, reason: '${file.path} is missing');
      expect(file.readAsStringSync(), contains("sweepLanguage('$lang')"), reason: file.path);
    }
  });
}

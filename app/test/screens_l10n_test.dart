// Every screen in every language, on a computer and a phone, and the first
// start in every language: they render without an overflow. Apart from
// screens_test.dart so the two run side by side.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/ui/common.dart';

import 'screens_test.dart' show desktop, fakeState, languages, phone, pumpApp, settle;

void main() {
  for (final lang in languages) {
    for (final size in [desktop, phone]) {
      final label = '$lang ${size.width.toInt()}px';

      testWidgets('every screen renders without overflow ($label)', (tester) async {
        final state = fakeState();
        await pumpApp(tester, state, lang, size);
        final wide = size.width >= 900;
        // Visit every section through the real navigation.
        for (var i = 0; i < 5; i++) {
          final icons = [
            Icons.shield_outlined,
            Icons.desktop_windows_outlined,
            Icons.alt_route_rounded,
            Icons.receipt_long_outlined,
            Icons.tune_rounded,
          ];
          final target = wide ? find.byIcon(icons[i]).first : find.byIcon(icons[i]).last;
          await tester.tap(target);
          await settle(tester);
          expect(tester.takeException(), isNull, reason: 'section $i in $label');
        }
      });
    }

    testWidgets('onboarding renders for a new device ($lang)', (tester) async {
      await pumpApp(tester, fakeState(enrolled: false), lang, desktop);
      expect(tester.takeException(), isNull);
      expect(find.byType(BrandMark), findsWidgets);
    });
  }
}

// The proxy form in every language, on a computer and a phone: it fits,
// with its errors too. Apart from proxy_test.dart so the two run side by
// side.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/l10n/app_localizations.dart';

import 'proxy_test.dart' show ProxyCore, field, inForm, openAddForm, press, proxyState;
import 'screens_test.dart' show desktop, languages, phone, pumpApp, settle;
import 'services_test.dart' show rowAction;

void main() {
  for (final lang in languages) {
    for (final size in [desktop, phone]) {
      testWidgets('the proxy form fits ($lang ${size.width.toInt()}px)', (tester) async {
        final core = ProxyCore();
        final state = proxyState(core);
        final l = lookupAppLocalizations(Locale(lang));
        await pumpApp(tester, state, lang, size);
        await openAddForm(tester, size, l);
        expect(find.text(l.proxyUseAll), findsOneWidget);
        await tester.enterText(field('login'), 'buyer');
        await tester.pump();
        expect(find.text(l.proxyPlainHint), findsOneWidget);
        // With an error under the fields.
        await press(tester, inForm(find.widgetWithText(FilledButton, l.add)));
        expect(find.text(l.proxyAddressRequired), findsOneWidget);
        expect(tester.takeException(), isNull);
        // The longest of the errors.
        await tester.enterText(field('host'), 'gate.example.net');
        await tester.enterText(field('port'), '8080');
        await press(tester, inForm(find.text('HTTP')));
        await tester.enterText(field('login'), 'buy:er');
        await press(tester, inForm(find.widgetWithText(FilledButton, l.add)));
        expect(find.text(l.proxyLoginColon), findsOneWidget);
        expect(tester.takeException(), isNull);
        await press(tester, inForm(find.widgetWithText(TextButton, l.cancel)));
        await settle(tester);

        // The same form for a stored proxy, and the row it is opened from.
        await tester.scrollUntilVisible(find.text('US home proxy'), 100, scrollable: find.byType(Scrollable).last);
        expect(find.text(l.routeTcpOnlyBadge), findsOneWidget);
        await rowAction(tester, 'US home proxy', l.proxyEdit);
        expect(find.text(l.proxyPasswordKeep), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}

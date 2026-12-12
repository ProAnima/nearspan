import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/theme/theme.dart';
import 'package:nearspan/ui/dialogs.dart';

/// A screen whose button opens a window with one field, guarded like the
/// app's forms; [closed] counts the windows that went away.
Future<List<int>> pumpForm(WidgetTester tester, {String lang = 'en'}) async {
  final closed = [0];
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
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async {
              final c = TextEditingController();
              await showPaDialog<void>(
                context: context,
                builder: (context) => UnsavedGuard(
                  dirty: () => c.text.isNotEmpty,
                  child: AlertDialog(
                    content: TextField(key: const Key('field'), controller: c, autofocus: true),
                    actions: [
                      TextButton(
                        key: const Key('cancel'),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancel'),
                      ),
                    ],
                  ),
                ),
              );
              closed[0]++;
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return closed;
}

void main() {
  testWidgets('a tap outside a window does nothing, typed or not', (tester) async {
    final closed = await pumpForm(tester);
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('field')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('field')), 'my text');
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.text('my text'), findsOneWidget);
    expect(find.byKey(const Key('unsaved-dialog')), findsNothing, reason: 'no question either');
    expect(closed[0], 0);
  });

  testWidgets('Esc closes a window with nothing typed at once', (tester) async {
    final closed = await pumpForm(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('field')), findsNothing);
    expect(closed[0], 1);
  });

  testWidgets('Esc with something typed asks; keeping it keeps the text', (tester) async {
    final closed = await pumpForm(tester, lang: 'ru');
    await tester.enterText(find.byKey(const Key('field')), 'мой текст');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Закрыть без сохранения?'), findsOneWidget);
    // The safe answer has the focus: Enter keeps editing.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('unsaved-dialog')), findsNothing);
    expect(find.text('мой текст'), findsOneWidget);
    expect(closed[0], 0);
    // A tap outside the question does nothing either.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('unsaved-dialog')), findsOneWidget);
    await tester.tap(find.byKey(const Key('unsaved-discard')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('field')), findsNothing);
    expect(closed[0], 1);
  });

  testWidgets("the window's own Cancel closes without asking", (tester) async {
    final closed = await pumpForm(tester);
    await tester.enterText(find.byKey(const Key('field')), 'typed');
    await tester.tap(find.byKey(const Key('cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('unsaved-dialog')), findsNothing);
    expect(closed[0], 1);
  });
}

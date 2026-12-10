import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/ui/settings_screen.dart';

import 'screens_test.dart' show desktop, fakeState, pumpApp, settle;

void main() {
  // ProAnima Brand set-shortcut: Ctrl+, opens Settings.
  testWidgets('Ctrl+comma opens Settings', (tester) async {
    await pumpApp(tester, fakeState(), 'en', desktop);
    expect(find.byType(SettingsScreen), findsNothing);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.comma);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await settle(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
  });
}

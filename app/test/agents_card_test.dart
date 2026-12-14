import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/theme/theme.dart';
import 'package:nearspan/ui/agents_card.dart';

import 'screens_test.dart' show desktop, languages, phone, settle;

const corePath = r'C:\Program Files\Nearspan\nearspan-core.exe';

/// Shows the "AI agents" card alone, in the app's theme and the given language.
Future<void> openAgents(WidgetTester tester, String lang, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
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
        body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: AgentsCard(corePath: corePath)),
      ),
    ),
  );
  await settle(tester);
}

void main() {
  test('the Claude Desktop config is valid JSON naming the core and its arguments', () {
    final readOnly = jsonDecode(claudeDesktopConfig(corePath, allowChanges: false)) as Map<String, dynamic>;
    final server = readOnly['mcpServers']['nearspan'] as Map<String, dynamic>;
    expect(server['command'], corePath);
    expect(server['args'], ['mcp']);
    final changes = jsonDecode(claudeDesktopConfig(corePath, allowChanges: true)) as Map<String, dynamic>;
    expect(changes['mcpServers']['nearspan']['args'], ['mcp', '--allow-changes']);
  });

  // PowerShell must pass the line on as it is: npm's claude.ps1 drops "--"
  // (then --allow-changes goes to `claude mcp add`) and Windows PowerShell 5.1
  // strips the quotes inside a JSON argument. After --% PowerShell expands
  // nothing ($, backticks), and cmd finds claude.cmd or claude.exe.
  test('the Claude Code command survives PowerShell', () {
    expect(
      claudeCodeCommand(corePath, allowChanges: false),
      r'cmd --% /c claude mcp add nearspan --scope user -- "C:\Program Files\Nearspan\nearspan-core.exe" mcp',
    );
    expect(claudeCodeCommand(corePath, allowChanges: true), endsWith(' -- "$corePath" mcp --allow-changes'));
    expect(claudeCodeCommand(r'D:\$Apps`\Nearspan (x86)\nearspan-core.exe', allowChanges: false),
        contains(r'-- "D:\$Apps`\Nearspan (x86)\nearspan-core.exe" mcp'));
  });

  testWidgets('read only by default; "can change" adds --allow-changes; Copy copies what is shown', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await openAgents(tester, 'en', desktop);
    expect(find.text('AI agents'), findsOneWidget);
    expect(find.textContaining('--allow-changes'), findsNothing);
    expect(find.text(claudeCodeCommand(corePath, allowChanges: false)), findsOneWidget);
    // A choice of what the commands below allow, not a setting that is kept.
    expect(find.text('Agents only look'), findsOneWidget);
    expect(find.textContaining('paste the command again'), findsOneWidget);

    await tester.tap(find.byKey(const Key('agents-allow-changes')));
    await settle(tester);
    expect(find.text(claudeDesktopConfig(corePath, allowChanges: true)), findsOneWidget);
    expect(find.text(claudeCodeCommand(corePath, allowChanges: true)), findsOneWidget);

    await tester.tap(find.descendant(of: find.byKey(const Key('agents-code')), matching: find.byType(IconButton)));
    await settle(tester);
    expect(copied, claudeCodeCommand(corePath, allowChanges: true));
    expect(find.text('Copied'), findsOneWidget);

    await tester.tap(find.descendant(of: find.byKey(const Key('agents-desktop')), matching: find.byType(IconButton)));
    await settle(tester);
    expect(copied, claudeDesktopConfig(corePath, allowChanges: true));

    await tester.tap(find.byKey(const Key('agents-read-only')));
    await settle(tester);
    expect(find.textContaining('--allow-changes'), findsNothing);
  });

  testWidgets('code reads left to right in Arabic', (tester) async {
    await openAgents(tester, 'ar', desktop);
    final code = find.descendant(of: find.byKey(const Key('agents-desktop')), matching: find.byType(SelectableText));
    final direction = tester.widget<Directionality>(
      find.ancestor(of: code, matching: find.byType(Directionality)).first,
    );
    expect(direction.textDirection, TextDirection.ltr);
  });

  testWidgets('fits in every language on a phone and a desktop', (tester) async {
    for (final lang in languages) {
      for (final size in [phone, desktop]) {
        await openAgents(tester, lang, size);
        expect(tester.takeException(), isNull, reason: '$lang $size');
        final l = lookupAppLocalizations(Locale(lang));
        expect(find.text(l.agentsTitle), findsOneWidget, reason: lang);
        expect(find.text(l.agentsReadOnly), findsOneWidget, reason: lang);
        expect(find.text(l.agentsMayChange), findsOneWidget, reason: lang);
      }
    }
  });
}

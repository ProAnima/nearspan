import 'dart:convert';

import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/theme/theme.dart';
import 'package:nearspan/ui/agents_card.dart';
import 'package:nearspan/ui/common.dart' show ChoicePill;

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

/// Scrolls [target] into view and taps it.
Future<void> tapOn(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
}

void main() {
  test('the stdio command and the mcpServers config name the core and its arguments', () {
    expect(mcpCommandLine(corePath, allowChanges: false), r'"C:\Program Files\Nearspan\nearspan-core.exe" mcp');
    expect(mcpCommandLine(corePath, allowChanges: true), endsWith('" mcp --allow-changes'));
    final readOnly = jsonDecode(mcpServersConfig(corePath, allowChanges: false)) as Map<String, dynamic>;
    final server = readOnly['mcpServers']['nearspan'] as Map<String, dynamic>;
    expect(server['command'], corePath);
    expect(server['args'], ['mcp']);
    final changes = jsonDecode(mcpServersConfig(corePath, allowChanges: true)) as Map<String, dynamic>;
    expect(changes['mcpServers']['nearspan']['args'], ['mcp', '--allow-changes']);
  });

  // VS Code keeps its servers under "servers" and names the transport.
  test('the VS Code config is valid JSON with a stdio server', () {
    final config = jsonDecode(vsCodeConfig(corePath, allowChanges: true)) as Map<String, dynamic>;
    expect(config.containsKey('mcpServers'), isFalse);
    final server = config['servers']['nearspan'] as Map<String, dynamic>;
    expect(server['type'], 'stdio');
    expect(server['command'], corePath);
    expect(server['args'], ['mcp', '--allow-changes']);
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
    // No product names outside the client chips.
    expect(find.textContaining('Claude'), findsNWidgets(2));
    expect(find.textContaining('--allow-changes'), findsNothing);
    expect(find.text(mcpCommandLine(corePath, allowChanges: false)), findsOneWidget);
    // A choice of what the snippets below allow, not a setting that is kept.
    expect(find.text('Agents only look'), findsOneWidget);
    expect(find.textContaining('add them again'), findsOneWidget);

    await tapOn(tester, find.byKey(const Key('agents-allow-changes')));
    await settle(tester);
    expect(find.text(mcpCommandLine(corePath, allowChanges: true)), findsOneWidget);
    expect(find.text(mcpServersConfig(corePath, allowChanges: true)), findsOneWidget);

    await tapOn(
      tester,
      find.descendant(of: find.byKey(const Key('agents-command')), matching: find.byType(IconButton)),
    );
    await settle(tester);
    expect(copied, mcpCommandLine(corePath, allowChanges: true));
    expect(find.text('Copied'), findsOneWidget);

    await tapOn(tester, find.descendant(of: find.byKey(const Key('agents-json')), matching: find.byType(IconButton)));
    await settle(tester);
    expect(copied, mcpServersConfig(corePath, allowChanges: true));

    // The choice holds when the client changes, and Copy copies that client's snippet.
    await tapOn(tester, find.byKey(const Key('agents-client-claudeCode')));
    await settle(tester);
    await tapOn(
      tester,
      find.descendant(of: find.byKey(const Key('agents-claude-code')), matching: find.byType(IconButton)),
    );
    await settle(tester);
    expect(copied, claudeCodeCommand(corePath, allowChanges: true));

    await tapOn(tester, find.byKey(const Key('agents-client-vsCode')));
    await settle(tester);
    await tapOn(tester, find.descendant(of: find.byKey(const Key('agents-vscode')), matching: find.byType(IconButton)));
    await settle(tester);
    expect(copied, vsCodeConfig(corePath, allowChanges: true));

    await tapOn(tester, find.byKey(const Key('agents-read-only')));
    await settle(tester);
    expect(find.textContaining('--allow-changes'), findsNothing);
  });

  testWidgets('"Any client" comes first and is chosen; another client changes the snippet', (tester) async {
    await openAgents(tester, 'en', desktop);
    bool chosen(String name) => tester.widget<ChoicePill>(find.byKey(Key('agents-client-$name'))).selected;
    final chips = find.byType(ChoiceChip);
    expect(chips, findsNWidgets(AgentClient.values.length));
    expect(chosen('any'), isTrue);
    expect(tester.widget<ChoiceChip>(chips.first).selected, isTrue, reason: 'it is the first one');
    expect(find.text('Any client'), findsOneWidget);
    expect(chosen('any'), isTrue);
    final command = mcpCommandLine(corePath, allowChanges: false);
    final json = mcpServersConfig(corePath, allowChanges: false);
    expect(find.text(command), findsOneWidget);
    expect(find.text(json), findsOneWidget);

    await tapOn(tester, find.byKey(const Key('agents-client-claudeDesktop')));
    await settle(tester);
    expect(chosen('claudeDesktop'), isTrue);
    expect(chosen('any'), isFalse);
    expect(find.text(command), findsNothing);
    expect(find.text(json), findsOneWidget);
    expect(find.textContaining('Edit Config'), findsOneWidget);

    await tapOn(tester, find.byKey(const Key('agents-client-claudeCode')));
    await settle(tester);
    expect(find.text(json), findsNothing);
    expect(find.text(claudeCodeCommand(corePath, allowChanges: false)), findsOneWidget);
    expect(find.text('Run this in PowerShell.'), findsOneWidget);

    await tapOn(tester, find.byKey(const Key('agents-client-cursor')));
    await settle(tester);
    expect(find.text(json), findsOneWidget);
    expect(find.textContaining(r'.cursor\mcp.json'), findsOneWidget);

    await tapOn(tester, find.byKey(const Key('agents-client-vsCode')));
    await settle(tester);
    expect(find.text(json), findsNothing);
    expect(find.text(vsCodeConfig(corePath, allowChanges: false)), findsOneWidget);
    expect(find.textContaining(r'.vscode\mcp.json'), findsOneWidget);

    await tapOn(tester, find.byKey(const Key('agents-client-any')));
    await settle(tester);
    expect(find.text(command), findsOneWidget);
  });

  testWidgets('code reads left to right in Arabic', (tester) async {
    await openAgents(tester, 'ar', desktop);
    final code = find.descendant(of: find.byKey(const Key('agents-json')), matching: find.byType(SelectableText));
    final direction = tester.widget<Directionality>(
      find.ancestor(of: code, matching: find.byType(Directionality)).first,
    );
    expect(direction.textDirection, TextDirection.ltr);
  });

  testWidgets('fits in every language on a phone and a desktop, for every client', (tester) async {
    for (final lang in languages) {
      for (final size in [phone, desktop]) {
        await openAgents(tester, lang, size);
        expect(tester.takeException(), isNull, reason: '$lang $size');
        final l = lookupAppLocalizations(Locale(lang));
        expect(find.text(l.agentsTitle), findsOneWidget, reason: lang);
        expect(find.text(l.agentsReadOnly), findsOneWidget, reason: lang);
        expect(find.text(l.agentsMayChange), findsOneWidget, reason: lang);
        expect(find.text(l.agentsAnyClient), findsOneWidget, reason: lang);
        for (final client in AgentClient.values.skip(1)) {
          await tapOn(tester, find.byKey(Key('agents-client-${client.name}')));
          await settle(tester);
          expect(tester.takeException(), isNull, reason: '$lang $size ${client.name}');
        }
      }
    }
  });
}

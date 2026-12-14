import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../theme/theme.dart' show fontMono, fontMonoFallback;
import '../theme/tokens.dart';
import 'common.dart';

/// Where nearspan-core.exe is: next to the app when installed, the installer's
/// folder otherwise (a development build of the app).
String nearspanCorePath() {
  final here = '${File(Platform.resolvedExecutable).parent.path}${Platform.pathSeparator}nearspan-core.exe';
  return File(here).existsSync() ? here : r'C:\Program Files\Nearspan\nearspan-core.exe';
}

/// The `mcpServers` entry of Claude Desktop's claude_desktop_config.json.
String claudeDesktopConfig(String corePath, {required bool allowChanges}) =>
    const JsonEncoder.withIndent('  ').convert({
      'mcpServers': {
        'nearspan': {
          'command': corePath,
          'args': ['mcp', if (allowChanges) '--allow-changes'],
        },
      },
    });

/// The PowerShell command that adds the server to Claude Code. It goes through
/// cmd after --%, so PowerShell passes the line on untouched: npm's claude.ps1
/// would drop the "--" (and --allow-changes would go to `claude mcp add`), and
/// $ or a backtick in the path would be expanded.
String claudeCodeCommand(String corePath, {required bool allowChanges}) =>
    'cmd --% /c claude mcp add nearspan --scope user -- "$corePath" mcp${allowChanges ? ' --allow-changes' : ''}';

/// Settings → "AI agents": what to copy into Claude Desktop or Claude Code so
/// an agent can look at the VPN (`nearspan-core mcp`, docs/mcp.md) and, when
/// the switch is on, tune it. Read only by default (ProAnima Brand
/// `sec-ai-mcp`); the switch only changes the text shown here, nothing is
/// stored.
class AgentsCard extends StatefulWidget {
  const AgentsCard({super.key, required this.corePath});
  final String corePath;

  @override
  State<AgentsCard> createState() => _AgentsCardState();
}

class _AgentsCardState extends State<AgentsCard> {
  bool _allowChanges = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.agentsTitle),
          const SizedBox(height: 6),
          Text(l.agentsBody, style: TextStyle(color: Pa.text2, fontSize: 14)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.agentsAllowChanges, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                    const SizedBox(height: 4),
                    Text(l.agentsAllowChangesBody, style: TextStyle(color: Pa.text2, fontSize: 14)),
                  ],
                ),
              ),
              Switch(
                key: const Key('agents-allow-changes'),
                value: _allowChanges,
                onChanged: (v) => setState(() => _allowChanges = v),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _Snippet(
            key: const Key('agents-desktop'),
            hint: l.agentsDesktopHint,
            text: claudeDesktopConfig(widget.corePath, allowChanges: _allowChanges),
          ),
          const SizedBox(height: 12),
          _Snippet(
            key: const Key('agents-code'),
            hint: l.agentsCodeHint,
            text: claudeCodeCommand(widget.corePath, allowChanges: _allowChanges),
          ),
        ],
      ),
    );
  }
}

/// A line of what to do, the text to copy and its "Copy" button.
class _Snippet extends StatelessWidget {
  const _Snippet({super.key, required this.hint, required this.text});
  final String hint;
  final String text;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(hint, style: TextStyle(color: Pa.text2, fontSize: 14)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 10),
          decoration: BoxDecoration(
            color: Pa.well,
            borderRadius: BorderRadius.circular(Pa.radiusControl),
            border: Border.all(color: Pa.line),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: SelectableText(
                  text,
                  style: TextStyle(fontFamily: fontMono, fontFamilyFallback: fontMonoFallback, fontSize: 12.5, color: Pa.text2, height: 1.35),
                ),
              ),
              IconButton(
                tooltip: l.agentsCopy,
                icon: const Icon(Icons.copy_rounded, size: 20),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: text));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.copied)));
                  }
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

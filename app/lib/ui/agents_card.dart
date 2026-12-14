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
/// "can change settings" is chosen, tune it. Read only by default (ProAnima
/// Brand `sec-ai-mcp`); the choice only changes the commands shown here,
/// nothing is stored.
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
          const SizedBox(height: 14),
          // Not a setting: the choice only changes the commands below, so it
          // stands right above them, as two answers side by side (one under
          // the other where they do not fit, never shrunk).
          Text(l.agentsAccess, style: TextStyle(color: Pa.text2, fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Semantics(
            container: true,
            label: l.agentsAccess,
            child: LayoutBuilder(
              builder: (context, c) {
                final readOnly = _choice(const Key('agents-read-only'), l.agentsReadOnly, false);
                final mayChange = _choice(const Key('agents-allow-changes'), l.agentsMayChange, true);
                if (layoutWidth(context, c.maxWidth) < 520) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [readOnly, const SizedBox(height: 8), mayChange],
                  );
                }
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: readOnly),
                      const SizedBox(width: 10),
                      Expanded(child: mayChange),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          if (_allowChanges) ...[
            Text(l.agentsAllowChangesBody, style: TextStyle(color: Pa.text2, fontSize: 14)),
            const SizedBox(height: 4),
          ],
          Text(l.agentsChoiceNote, style: TextStyle(color: Pa.muted, fontSize: 13)),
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

  /// One answer of the choice, chosen like a radio button; [allow] is what
  /// it stands for. Its text wraps instead of shrinking.
  Widget _choice(Key key, String label, bool allow) {
    final selected = _allowChanges == allow;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Material(
        color: selected ? Pa.accentSurface : Pa.well,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Pa.radiusControl),
          side: BorderSide(color: selected ? Pa.accent : Pa.lineStrong),
        ),
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(Pa.radiusControl),
          onTap: () => setState(() => _allowChanges = allow),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(
                  selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                  size: 20,
                  color: selected ? Pa.accent : Pa.muted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(color: selected ? Pa.text : Pa.text2, fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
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
              // Code reads left to right in every language: in Arabic the
              // JSON would come out as `{ :"mcpServers"` otherwise.
              Expanded(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: SelectableText(
                    text,
                    textAlign: TextAlign.left,
                    style: TextStyle(
                      fontFamily: fontMono,
                      fontFamilyFallback: fontMonoFallback,
                      fontSize: 12.5,
                      color: Pa.text2,
                      height: 1.35,
                    ),
                  ),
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

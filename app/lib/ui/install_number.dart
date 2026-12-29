import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/app_state.dart';
import '../l10n/app_localizations.dart';
import '../theme/theme.dart' show fontMono, fontMonoFallback;
import '../theme/tokens.dart';
import 'common.dart';

/// The install's random number under the statistics switch (ProAnima Brand
/// `stat-number`): the studio finds the data of this install only by it.
/// When turning the statistics off replaced it, a message with the previous
/// one stands in the place of the row until the person closes it
/// (`stat-number-old`): two numbers side by side are easy to mix up.
class InstallNumber extends StatelessWidget {
  const InstallNumber({super.key, required this.state, this.asking = false});
  final AppState state;

  /// The question about deleting the data is open and names a number itself:
  /// the message keeps its place, unseen, until the question is answered.
  final bool asking;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final previous = state.previousInstallIds.firstOrNull;
    if (previous != null) {
      return Visibility(
        visible: !asking,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: Container(
          key: const Key('previous-install-id'),
          margin: const EdgeInsets.symmetric(vertical: 12),
          padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 4, 12),
          decoration: BoxDecoration(
            color: Pa.infoSurface,
            borderRadius: BorderRadius.circular(Pa.radiusControl),
            border: Border.all(color: Pa.infoBorder),
          ),
          child: _Number(
            key: ValueKey(previous),
            label: l.installIdOld,
            number: previous,
            note: _oldNote(l),
            onClose: () => state.closePreviousInstallId(previous),
          ),
        ),
      );
    }
    final number = state.settings.installId;
    // No number yet, or a core of an earlier version: no row.
    if (number.isEmpty) return const SizedBox.shrink();
    return Container(
      key: const Key('install-id'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Pa.line)),
      ),
      child: _Number(
        label: l.installIdLabel,
        number: number,
        note: Text(l.installIdHint, style: _noteStyle),
      ),
    );
  }
}

/// The number the question about deleting the data names, before anything is
/// deleted: with the statistics off and the message about the previous one
/// still open it is that one, because what was sent is under it. Null when
/// the core has none.
({String number, bool previous})? installNumberToErase(AppState state) {
  final previous = state.settings.statsOn ? null : state.previousInstallIds.firstOrNull;
  final number = previous ?? state.settings.installId;
  return number.isEmpty ? null : (number: number, previous: previous != null);
}

/// The number in the question about deleting the data.
class InstallNumberBox extends StatelessWidget {
  const InstallNumberBox({super.key, required this.number, required this.previous});
  final String number;
  final bool previous;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Pa.well,
        borderRadius: BorderRadius.circular(Pa.radiusControl),
        border: Border.all(color: Pa.line),
      ),
      child: _Number(
        label: previous ? l.installIdOld : l.installIdLabel,
        number: number,
        note: _oldNote(l),
        inWindow: true,
      ),
    );
  }
}

TextStyle get _noteStyle => TextStyle(color: Pa.text2, fontSize: 14);

/// The studio's address can be selected: the app opens web pages only
/// (openInBrowser), not mail.
Widget _oldNote(AppLocalizations l) => SelectableText(l.installIdOldHint(appContact), style: _noteStyle);

/// A number with its name, what it is for and "Copy": beside the text where
/// there is room, under it otherwise.
class _Number extends StatefulWidget {
  const _Number({
    super.key,
    required this.label,
    required this.number,
    required this.note,
    this.onClose,
    this.inWindow = false,
  });
  final String label;
  final String number;
  final Widget note;

  /// The number is a message to close: a screen reader says its name when it
  /// appears.
  final VoidCallback? onClose;

  /// In a window: the button itself says that the number is copied, because
  /// a message at the bottom of the screen would be behind the window.
  final bool inWindow;

  @override
  State<_Number> createState() => _NumberState();
}

class _NumberState extends State<_Number> {
  bool _copied = false;

  Future<void> _copy() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: widget.number));
    if (!mounted) return;
    widget.inWindow ? setState(() => _copied = true) : showNote(messenger, l.installIdCopied);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final copy = OutlinedButton.icon(
      key: const Key('install-id-copy'),
      onPressed: _copy,
      icon: Icon(_copied ? Icons.check_rounded : Icons.copy_rounded, size: 18),
      label: Semantics(
        liveRegion: _copied,
        child: _copied
            ? Text(l.installIdCopied)
            : Text(l.agentsCopy, semanticsLabel: '${l.agentsCopy}, ${widget.label}'),
      ),
    );
    final text = [
      Semantics(
        liveRegion: widget.onClose != null,
        child: Text(
          widget.label,
          style: TextStyle(color: Pa.text, fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      const SizedBox(height: 4),
      // Left to right in every language, at the edge the text starts.
      SelectableText(
        widget.number,
        textDirection: TextDirection.ltr,
        textAlign: Directionality.of(context) == TextDirection.rtl ? TextAlign.right : TextAlign.left,
        style: TextStyle(
          fontFamily: fontMono,
          fontFamilyFallback: fontMonoFallback,
          fontSize: 12.5,
          color: Pa.text,
          height: 1.5,
        ),
      ),
      const SizedBox(height: 4),
      widget.note,
    ];
    final stacked = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [...text, const SizedBox(height: 10), copy],
    );
    // A window is narrow, and measures its content, which a LayoutBuilder
    // does not allow.
    if (widget.inWindow) return stacked;
    final close = widget.onClose == null
        ? null
        : IconButton(
            key: const Key('previous-install-id-close'),
            tooltip: l.close,
            onPressed: widget.onClose,
            icon: const Icon(Icons.close_rounded, size: 20),
          );
    return LayoutBuilder(
      builder: (context, c) => layoutWidth(context, c.maxWidth) < 460
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: stacked),
                ?close,
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: text),
                ),
                const SizedBox(width: 12),
                copy,
                ?close,
              ],
            ),
    );
  }
}

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/core_client.dart';
import '../core/models.dart';
import '../l10n/app_localizations.dart';
import '../theme/theme.dart' show fontMono, fontMonoFallback;
import '../theme/tokens.dart';
import 'common.dart';
import 'dialogs.dart';

/// Shows the share link of an own route ([routeId]) or of a subscription
/// ([subscription]) with its QR code. The core builds both (the link holds
/// the server's secret, so it is asked for only here, when the user wants to
/// pass it on).
Future<void> showShareDialog(
  BuildContext context,
  AppState state, {
  required String name,
  String routeId = '',
  String subscription = '',
  String subscriptionError = '',
}) => showPaDialog<void>(
  context: context,
  builder: (_) => ShareDialog(
    state: state,
    name: name,
    routeId: routeId,
    subscription: subscription,
    subscriptionError: subscriptionError,
  ),
);

class ShareDialog extends StatefulWidget {
  const ShareDialog({
    super.key,
    required this.state,
    required this.name,
    this.routeId = '',
    this.subscription = '',
    this.subscriptionError = '',
  });
  final AppState state;
  final String name;
  final String routeId;
  final String subscription;

  /// Why the subscription's last update failed ("HTTP 404"); empty when it
  /// worked. Said before the link is passed on: it may no longer work.
  final String subscriptionError;

  @override
  State<ShareDialog> createState() => _ShareDialogState();
}

class _ShareDialogState extends State<ShareDialog> {
  late final Future<ShareInfo> _info = widget.state.core.share(id: widget.routeId, subscription: widget.subscription);
  bool _copied = false;

  Future<void> _copy(String link) async {
    await Clipboard.setData(ClipboardData(text: link));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final narrow = layoutWidth(context) < 600;
    return Dialog(
      backgroundColor: Pa.card,
      insetPadding: EdgeInsets.symmetric(horizontal: narrow ? 12 : 40, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Pa.radiusCard),
        side: BorderSide(color: Pa.line),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(narrow ? 16 : 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.subscription.isNotEmpty ? l.shareSubscriptionTitle : l.shareRouteTitle,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                widget.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Pa.text2, fontSize: 14),
              ),
              if (widget.subscriptionError.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  l.shareSubscriptionFailing(widget.subscriptionError),
                  key: const Key('share-subscription-failing'),
                  style: TextStyle(color: Pa.critical, fontSize: 14),
                ),
              ],
              const SizedBox(height: 14),
              _Warning(l.shareSecretWarning),
              const SizedBox(height: 16),
              FutureBuilder<ShareInfo>(
                future: _info,
                builder: (context, snap) {
                  if (snap.hasError) {
                    final e = snap.error;
                    return Text(
                      e is CoreException ? errorText(l, e.code, e.message) : l.errGeneric('$e'),
                      style: TextStyle(color: Pa.critical),
                    );
                  }
                  final info = snap.data;
                  if (info == null) {
                    return const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()));
                  }
                  return _body(l, info);
                },
              ),
              const SizedBox(height: 14),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  key: const Key('share-close'),
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l.close),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(AppLocalizations l, ShareInfo info) => LayoutBuilder(
    builder: (context, c) {
      final details = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            info.qr.isEmpty ? l.shareQrTooLong : l.shareQrHint,
            style: TextStyle(color: Pa.text2, fontSize: 14),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Pa.well,
              borderRadius: BorderRadius.circular(Pa.radiusControl),
              border: Border.all(color: Pa.line),
            ),
            // A link reads left to right in every language.
            child: Text(
              info.link,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.ltr,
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
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.icon(
              onPressed: () => _copy(info.link),
              icon: Icon(_copied ? Icons.check_rounded : Icons.copy_rounded, size: 18),
              label: Text(_copied ? l.copied : l.shareCopy),
            ),
          ),
        ],
      );
      if (info.qr.isEmpty) return details;
      // Beside the text while there is room for both; above it otherwise (a
      // phone, a large font). The code is not text: it keeps its size.
      if (layoutWidth(context, c.maxWidth) >= 460) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            QrCode(rows: info.qr, size: 220, label: l.shareQrLabel),
            const SizedBox(width: 18),
            Expanded(child: details),
          ],
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: QrCode(rows: info.qr, size: c.maxWidth.clamp(120.0, 280.0), label: l.shareQrLabel),
          ),
          const SizedBox(height: 14),
          details,
        ],
      );
    },
  );
}

/// The reminder that the link is a key, not just an address.
class _Warning extends StatelessWidget {
  const _Warning(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Pa.warningSurface,
      borderRadius: BorderRadius.circular(Pa.radiusControl),
      border: Border.all(color: Pa.warning.withValues(alpha: 0.35)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.key_rounded, color: Pa.warning, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: TextStyle(color: Pa.text, fontSize: 14)),
        ),
      ],
    ),
  );
}

/// A QR code drawn from the core's matrix ([rows] of '1' for dark and '0'):
/// dark modules on white with the quiet zone scanners need, nothing fetched
/// from anywhere.
class QrCode extends StatelessWidget {
  const QrCode({super.key, required this.rows, required this.size, required this.label});
  final List<String> rows;
  final double size;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    image: true,
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(Pa.radiusControl)),
      child: CustomPaint(painter: _QrPainter(rows)),
    ),
  );
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.rows);
  final List<String> rows;

  /// Empty modules around the code (the standard asks for four).
  static const _quiet = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final n = rows.length;
    if (n == 0) return;
    final module = size.shortestSide / (n + 2 * _quiet);
    final origin = Offset((size.width - module * n) / 2, (size.height - module * n) / 2);
    // No anti-aliasing: neighbouring modules must meet without a seam.
    final paint = Paint()
      ..color = const Color(0xFF0B0F14)
      ..isAntiAlias = false;
    for (var y = 0; y < n; y++) {
      final row = rows[y];
      var x = 0;
      while (x < row.length) {
        if (row.codeUnitAt(x) != 0x31) {
          x++;
          continue;
        }
        final start = x;
        while (x < row.length && row.codeUnitAt(x) == 0x31) {
          x++;
        }
        canvas.drawRect(
          Rect.fromLTRB(
            origin.dx + start * module,
            origin.dy + y * module,
            origin.dx + x * module,
            origin.dy + (y + 1) * module,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.rows != rows;
}

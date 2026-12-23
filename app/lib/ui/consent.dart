import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';

/// The statistics question (ProAnima Brand rule stat-consent): asked once,
/// as the last step of the first start. It says what would be sent and that
/// update checks are separate; the two answers weigh the same. Nothing goes
/// to the studio before the answer, and the switch in Settings → Privacy
/// changes it later.
class StatsConsent extends StatefulWidget {
  const StatsConsent({super.key, required this.state, this.onLater});
  final AppState state;

  /// Goes on to the app without an answer: offered once saving one failed,
  /// so the question never stands in the way for good.
  final VoidCallback? onLater;

  @override
  State<StatsConsent> createState() => _StatsConsentState();
}

class _StatsConsentState extends State<StatsConsent> {
  AppState get state => widget.state;

  /// Why the answer could not be saved.
  String? _error;

  Future<void> _answer(bool share) async {
    final l = AppLocalizations.of(context);
    setState(() => _error = null);
    await state.setShareStats(share);
    if (!mounted || state.actionError == null) return;
    setState(() => _error = errorText(l, state.errorCode, state.actionError));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => _card(l, state.busy, phone: layoutWidth(context) < 480),
    );
  }

  /// [phone]: the margins of the first start's cards on a phone, so the text
  /// keeps its width.
  Widget _card(AppLocalizations l, bool busy, {bool phone = false}) => Center(
    child: SingleChildScrollView(
      padding: EdgeInsets.all(phone ? 10 : 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: PaCard(
          padding: phone ? const EdgeInsets.fromLTRB(20, 20, 20, 18) : const EdgeInsets.fromLTRB(28, 28, 28, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: Pa.accentSurface, borderRadius: BorderRadius.circular(12)),
                    child: Icon(Icons.insights_rounded, color: Pa.accent),
                  ),
                  const Spacer(),
                  const BrandMark(size: 32),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                l.consentTitle,
                style: TextStyle(color: Pa.text, fontSize: 22, fontWeight: FontWeight.w700, height: 1.25),
              ),
              const SizedBox(height: 10),
              Text(l.consentBody, style: TextStyle(color: Pa.text2, fontSize: 15, height: 1.5)),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Pa.well,
                  borderRadius: BorderRadius.circular(Pa.radiusControl),
                  border: Border.all(color: Pa.line),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.system_update_alt_rounded, size: 18, color: Pa.muted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(l.consentUpdates, style: TextStyle(color: Pa.muted, fontSize: 13, height: 1.45)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              // Two answers of equal weight, side by side; one above the
              // other, each the full width, where they do not fit.
              LayoutBuilder(
                builder: (context, c) {
                  final no = OutlinedButton(
                    key: const Key('consent-no'),
                    onPressed: busy ? null : () => _answer(false),
                    child: Text(l.consentNo),
                  );
                  final yes = OutlinedButton(
                    key: const Key('consent-yes'),
                    onPressed: busy ? null : () => _answer(true),
                    child: Text(l.consentYes),
                  );
                  if (_fitSideBySide(context, [l.consentNo, l.consentYes], c.maxWidth)) {
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [no, const SizedBox(width: 10), yes],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [no, const SizedBox(height: 10), yes],
                  );
                },
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                Text(
                  _error!,
                  key: const Key('consent-error'),
                  style: TextStyle(color: Pa.critical, fontSize: 13),
                ),
                if (widget.onLater != null)
                  Flush(
                    child: TextButton(key: const Key('consent-later'), onPressed: widget.onLater, child: Text(l.consentLater)),
                  ),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  /// Whether buttons with [labels] fit in one row of [width]: the labels'
  /// own width at the user's text size, the buttons' padding and the gap.
  static bool _fitSideBySide(BuildContext context, List<String> labels, double width) {
    final style = (Theme.of(context).textTheme.labelLarge ?? const TextStyle())
        .copyWith(fontSize: 14, fontWeight: FontWeight.w600);
    var total = 10.0 * (labels.length - 1);
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      // Outlined buttons pad their label by 24 on each side.
      total += painter.width + 48;
      painter.dispose();
    }
    return total <= width;
  }
}

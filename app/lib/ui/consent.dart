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
class StatsConsent extends StatelessWidget {
  const StatsConsent({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(listenable: state, builder: (context, _) => _card(l, state.busy));
  }

  Widget _card(AppLocalizations l, bool busy) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: PaCard(
          padding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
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
              // other where they do not fit.
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.end,
                children: [
                  OutlinedButton(
                    key: const Key('consent-no'),
                    onPressed: busy ? null : () => state.setShareStats(false),
                    child: Text(l.consentNo),
                  ),
                  OutlinedButton(
                    key: const Key('consent-yes'),
                    onPressed: busy ? null : () => state.setShareStats(true),
                    child: Text(l.consentYes),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

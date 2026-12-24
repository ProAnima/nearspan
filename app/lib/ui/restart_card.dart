import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'dialogs.dart';

/// What keeps the VPN from working that it cannot cure by itself, and the
/// ways out: a restart of the computer, and the internet without the VPN.
class RestartCard extends StatelessWidget {
  const RestartCard({super.key, required this.state});
  final AppState state;

  /// There is something to say.
  static bool shownFor(AppState state) {
    if (state.coreDown) return state.restartNeeded;
    final st = state.status;
    return st != null && (st.adapterStuck || st.notRecovering);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final st = state.status;
    final update = state.coreDown;
    final stuck = !update && st?.adapterStuck == true;
    // Closed by the kill switch, or open to a tunnel that carries nothing.
    // Every route down with the kill switch off is direct already.
    final closed = !update && st != null && (st.blocking || (st.connected && !st.failOpen));
    final (title, body) = switch ((update, stuck)) {
      (true, _) => (l.updateRestartTitle, l.updateRestartBody),
      (_, true) => (l.adapterStuckTitle, st!.blocking ? '${l.adapterStuckBody} ${l.adapterStuckHeld}' : l.adapterStuckBody),
      _ => (l.notRecoveringTitle, l.notRecoveringBody),
    };
    final color = update ? Pa.warning : Pa.critical;
    return PaCard(
      color: update ? Pa.warningSurface : Pa.criticalSurface,
      borderColor: color.withValues(alpha: 0.4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.restart_alt_rounded, color: color),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w700, color: color),
                ),
                const SizedBox(height: 4),
                Text(body, style: TextStyle(color: Pa.text2)),
                if (state.system.supported || closed) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (state.system.supported)
                        FilledButton.icon(
                          key: const Key('restart-computer'),
                          onPressed: () => _restart(context),
                          icon: const Icon(Icons.restart_alt_rounded, size: 18),
                          label: Text(l.restartComputer),
                        ),
                      if (closed)
                        OutlinedButton.icon(
                          key: const Key('open-without-vpn'),
                          onPressed: state.turnOff,
                          icon: const Icon(Icons.public_rounded, size: 18),
                          label: Text(l.openWithoutVpn),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _restart(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showPaDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('restart-dialog'),
        backgroundColor: Pa.card,
        title: Text(l.restartConfirmTitle),
        scrollable: true,
        content: Text(l.restartConfirmBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l.cancel)),
          FilledButton(
            key: const Key('restart-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.restartComputer),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await state.system.restart();
    } on Object {
      showNote(messenger, l.restartFailed, failed: true);
    }
  }
}

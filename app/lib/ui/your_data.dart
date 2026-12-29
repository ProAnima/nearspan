import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/file_dialogs.dart';
import '../core/locale_controller.dart';
import '../core/models.dart' show isoDay;
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'dialogs.dart';
import 'install_number.dart';

/// Writes [text] to a file the person chooses: the system's "save as" with
/// [name] offered, or the export sheet on iOS (file_dialogs.dart). Where it
/// went ('' when the system chose and does not say), or null when nothing was
/// saved.
typedef SaveTextFile = Future<String?> Function(String name, String text);

/// Saves a copy of the person's data; tests replace it.
@visibleForTesting
SaveTextFile saveDataFile = saveJsonFile;

/// "Your data" in Privacy (ProAnima Brand `set-data`, `sec-data-delete`):
/// a copy of what this device keeps about the person, in a JSON file, and
/// its deletion, as on a fresh install. Both are an administrator's on a
/// shared Windows computer; the core says so (admin_required).
class YourDataBlock extends StatelessWidget {
  const YourDataBlock({super.key, required this.state, required this.locale, this.onAsking});
  final AppState state;
  final LocaleController locale;

  /// Told when the question about deleting opens and when it is answered.
  final ValueChanged<bool>? onAsking;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Text(
            l.dataTitle,
            style: TextStyle(color: Pa.text, fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 8),
          child: Text(l.dataBody, style: TextStyle(color: Pa.muted, fontSize: 13, height: 1.4)),
        ),
        Wrap(
          spacing: 8,
          runSpacing: rowGap(context),
          children: [
            OutlinedButton.icon(
              key: const Key('data-export'),
              onPressed: state.busy ? null : () => _export(context),
              icon: const Icon(Icons.download_rounded, size: 18),
              label: Text(l.dataExport),
            ),
            OutlinedButton.icon(
              key: const Key('data-erase'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Pa.critical,
                side: BorderSide(color: Pa.critical.withValues(alpha: 0.6)),
              ),
              onPressed: state.busy ? null : () => _erase(context),
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: Text(l.dataErase),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _export(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final text = await state.exportData(app: locale.toJson());
    if (text == null) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(l, state.errorCode, state.actionError))));
      return;
    }
    final String? path;
    try {
      path = await saveDataFile('nearspan-data-${isoDay(DateTime.now())}.json', text);
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l.dataSaveFailed('$e'))));
      return;
    }
    if (path == null) return;
    messenger.showSnackBar(SnackBar(content: Text(path.isEmpty ? l.dataSavedHere : l.dataSaved(path))));
  }

  Future<void> _erase(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // The number as it is now: after the deletion it is another one.
    final install = installNumberToErase(state);
    onAsking?.call(true);
    final ok = await showPaDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('data-erase-dialog'),
        backgroundColor: Pa.card,
        title: Text(l.dataEraseTitle),
        scrollable: true,
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.dataEraseBody),
              if (install != null) ...[
                const SizedBox(height: 16),
                InstallNumberBox(number: install.number, previous: install.previous),
              ],
            ],
          ),
        ),
        // The safe answer has the focus; the one that deletes is in the
        // critical colour, not the accent.
        actions: [
          TextButton(
            key: const Key('data-erase-cancel'),
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const Key('data-erase-confirm'),
            style: FilledButton.styleFrom(backgroundColor: Pa.critical),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.dataEraseConfirm),
          ),
        ],
      ),
    );
    if (ok == true) await state.eraseData(shown: install?.number);
    onAsking?.call(false);
    if (ok != true) return;
    final error = state.actionError;
    // Nothing was erased (not allowed, the service away or busy): the app's
    // own choices stay too.
    const refused = {'core-not-running', 'busy'};
    if (error != null && (state.errorCode == 'admin_required' || refused.contains(error))) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(l, state.errorCode, error))));
      return;
    }
    // The app's own choices go too: language, theme, the tour, the links
    // already offered from the clipboard. Also when the core could not
    // erase everything: it erased what it could, and the error says what
    // is left; pressing again erases the rest.
    await locale.erase();
    await state.offers.forget();
    final said = error != null ? errorText(l, state.errorCode, error) : l.dataErased;
    messenger.showSnackBar(SnackBar(content: Text(said)));
  }
}

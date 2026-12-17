import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../core/android_bridge.dart';
import '../core/app_state.dart';
import '../core/locale_controller.dart';
import '../core/models.dart' show isoDay;
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'dialogs.dart';

/// Writes [text] to a file the person chooses: the system's save dialog on
/// a computer, the Storage Access Framework on Android. Where it went ('' when
/// the system chose and does not say), or null when nothing was saved.
typedef SaveTextFile = Future<String?> Function(String name, String text);

/// Saves a copy of the person's data; tests replace it.
@visibleForTesting
SaveTextFile saveDataFile = _saveWithTheSystem;

Future<String?> _saveWithTheSystem(String name, String text) async {
  if (Platform.isAndroid) {
    final n = await AndroidBridge.exportFiles([(name: name, content: text)]);
    return n == null || n == 0 ? null : '';
  }
  final place = await getSaveLocation(
    suggestedName: name,
    acceptedTypeGroups: const [
      XTypeGroup(label: 'JSON', extensions: ['json']),
    ],
  );
  if (place == null) return null;
  await File(place.path).writeAsString(text);
  return place.path;
}

/// iOS: file_selector cannot save a file there (as with the rule sets'
/// export). TODO(data): a copy on iOS through UIDocumentPickerViewController.
bool get canSaveDataFile => !Platform.isIOS;

/// "Your data" in Privacy (ProAnima Brand `set-data`, `sec-data-delete`):
/// a copy of what this device keeps about the person, in a JSON file, and
/// its deletion, as on a fresh install. Both are an administrator's on a
/// shared Windows computer; the core says so (admin_required).
class YourDataBlock extends StatelessWidget {
  const YourDataBlock({super.key, required this.state, required this.locale});
  final AppState state;
  final LocaleController locale;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(0, 14, 6, 0),
          child: Text(
            l.dataTitle,
            style: TextStyle(color: Pa.text, fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(0, 2, 6, 8),
          child: Text(l.dataBody, style: TextStyle(color: Pa.muted, fontSize: 13, height: 1.4)),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (canSaveDataFile)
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
    final ok = await showPaDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('data-erase-dialog'),
        backgroundColor: Pa.card,
        title: Text(l.dataEraseTitle),
        content: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: Text(l.dataEraseBody)),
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
    if (ok != true) return;
    await state.eraseData();
    final error = state.actionError;
    if (error != null && state.errorCode == 'admin_required') {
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

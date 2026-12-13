import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/android_bridge.dart';
import '../core/app_state.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'dialogs.dart';

/// Wi-Fi networks where the VPN is not needed: on one of them, joined with
/// its password, the core pauses the VPN (and the kill switch's block with
/// it); on any other network it comes back. The person's own press holds
/// until the network changes.
class TrustedWifiCard extends StatefulWidget {
  const TrustedWifiCard({super.key, required this.state});
  final AppState state;

  @override
  State<TrustedWifiCard> createState() => _TrustedWifiCardState();
}

/// Android asks for the location permission before the network's name can
/// be read; tests replace these.
@visibleForTesting
Future<String> Function() locationState = AndroidBridge.location;
@visibleForTesting
Future<String> Function() requestLocation = AndroidBridge.requestLocation;

/// Whether this platform needs the location permission for the Wi-Fi name.
@visibleForTesting
bool? debugNeedsLocation;
bool get _needsLocation => debugNeedsLocation ?? Platform.isAndroid;

class _TrustedWifiCardState extends State<TrustedWifiCard> {
  /// The location permission on Android ('always', 'granted', 'denied');
  /// null until asked, and elsewhere.
  String? _location;

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    if (_needsLocation) {
      locationState().then((v) {
        if (mounted) setState(() => _location = v);
      }, onError: (Object _) {});
    }
  }

  /// Adds a network; on Android the first one comes with the reason for the
  /// location permission, and the system's question after it. Later ones do
  /// not ask again: the card says what is missing.
  Future<void> _add(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || (utf8Length(trimmed) > 32 && !trimmed.startsWith('hex:'))) return;
    final list = state.settings.trustedWifi;
    if (list.contains(trimmed)) return;
    if (_needsLocation && _location != 'always' && list.isEmpty) {
      final go = await showPaDialog<bool>(context: context, builder: (_) => const _LocationReason());
      if (go != true || !mounted) return;
      try {
        final answer = await requestLocation();
        if (mounted) setState(() => _location = answer);
      } on Object {
        // The network is still added; the card says the name cannot be read.
      }
    }
    await state.setTrustedWifi([...list, trimmed]);
  }

  /// A network by its name, typed into a window of its own.
  Future<void> _addByName() async {
    final name = await showPaDialog<String>(context: context, builder: (_) => const _NameDialog());
    if (name != null && mounted) await _add(name);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final list = state.settings.trustedWifi;
    final current = state.status?.wifi ?? '';
    final readError = state.status?.wifiError ?? '';
    final open = state.status?.wifiOpen == true;
    final lockdown = state.status?.wifiLockdown == true;
    return PaCard(
      key: const Key('trusted-wifi'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.trustedTitle),
          const SizedBox(height: 6),
          Text(l.trustedBody, style: TextStyle(color: Pa.text2, fontSize: 14)),
          const SizedBox(height: 12),
          for (final name in list)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: Pa.line)),
              ),
              child: Row(
                children: [
                  Icon(Icons.wifi_rounded, size: 18, color: name == current ? Pa.success : Pa.muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      name == current ? l.trustedHere(name) : name,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ),
                  IconButton(
                    tooltip: l.remove,
                    icon: Icon(Icons.close_rounded, size: 18, color: Pa.muted),
                    onPressed: state.busy ? null : () => state.setTrustedWifi([...list]..remove(name)),
                  ),
                ],
              ),
            ),
          if (open && current.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(l.trustedOpen(current), style: TextStyle(color: Pa.warning, fontSize: 13)),
          ],
          if (lockdown && list.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(l.trustedLockdown, style: TextStyle(color: Pa.warning, fontSize: 13)),
          ],
          // An open network is never offered: it could not be trusted.
          if (current.isNotEmpty && !open && !list.contains(current)) ...[
            const SizedBox(height: 10),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                key: const Key('trusted-add-current'),
                onPressed: state.busy ? null : () => _add(current),
                icon: const Icon(Icons.wifi_rounded, size: 18),
                label: Text(l.trustedAddCurrent(current)),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: const Key('trusted-add'),
              onPressed: state.busy || list.length >= 32 ? null : _addByName,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l.trustedAddByName),
            ),
          ),
          if (_needsLocation && list.isNotEmpty && _location != null && _location != 'always') ...[
            const SizedBox(height: 10),
            Text(
              _location == 'denied' ? l.trustedLocationDenied : l.trustedLocationForeground,
              style: TextStyle(color: Pa.warning, fontSize: 13),
            ),
          ],
          if (readError.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(l.trustedReadFailed(readError), style: TextStyle(color: Pa.warning, fontSize: 13)),
          ],
        ],
      ),
    );
  }
}

/// The length of [s] in UTF-8 bytes: a Wi-Fi name holds at most 32.
int utf8Length(String s) {
  var n = 0;
  for (final r in s.runes) {
    n += r < 0x80
        ? 1
        : r < 0x800
        ? 2
        : r < 0x10000
        ? 3
        : 4;
  }
  return n;
}

/// The name of a network to trust: up to 32 bytes, as Wi-Fi names are.
/// What was typed is kept when the window is closed by mistake.
class _NameDialog extends StatefulWidget {
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _ctrl = TextEditingController();
  bool _tooLong = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _done() {
    final name = _ctrl.text.trim();
    if (name.isEmpty) return;
    if (utf8Length(name) > 32) {
      setState(() => _tooLong = true);
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return UnsavedGuard(
      dirty: () => _ctrl.text.trim().isNotEmpty,
      child: AlertDialog(
        key: const Key('trusted-name-dialog'),
        backgroundColor: Pa.card,
        title: Text(l.trustedAddByName),
        content: TextField(
          key: const Key('trusted-name'),
          controller: _ctrl,
          autofocus: true,
          maxLength: 32,
          decoration: InputDecoration(
            hintText: l.trustedHint,
            counterText: '',
            errorText: _tooLong ? l.trustedTooLong : null,
          ),
          onChanged: (_) {
            if (_tooLong) setState(() => _tooLong = false);
          },
          onSubmitted: (_) => _done(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.close)),
          FilledButton(key: const Key('trusted-name-add'), onPressed: _done, child: Text(l.add)),
        ],
      ),
    );
  }
}

/// Why the app asks for the location permission (Android): only to read
/// the Wi-Fi network's name, and "all the time" so it works while the app
/// is closed.
class _LocationReason extends StatelessWidget {
  const _LocationReason();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      key: const Key('location-reason'),
      title: Text(l.trustedLocationTitle),
      content: Text(l.trustedLocationBody),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l.clipboardOfferDismiss)),
        FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(l.notifyAskContinue)),
      ],
    );
  }
}

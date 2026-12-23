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

class _TrustedWifiCardState extends State<TrustedWifiCard> with WidgetsBindingObserver {
  /// The location permission on Android ('always', 'granted', 'denied');
  /// null until asked, and elsewhere.
  String? _location;

  /// The details under the short explanation are open.
  bool _more = false;

  /// A name that could not be added: the window opens with it again.
  String _failedName = '';

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _readLocation();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from the system's settings, where the permission is given.
  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) _readLocation();
  }

  void _readLocation() {
    if (!_needsLocation) return;
    locationState().then((v) {
      if (mounted) setState(() => _location = v);
    }, onError: (Object _) {});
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
    if (!mounted) return;
    final ok = await reported(context, state, () => state.setTrustedWifi([...state.settings.trustedWifi, trimmed]));
    _failedName = ok ? '' : trimmed;
  }

  /// A network by its name, typed into a window of its own.
  Future<void> _addByName() async {
    final name = await showPaDialog<String>(
      context: context,
      builder: (_) => _NameDialog(taken: state.settings.trustedWifi, name: _failedName),
    );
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
    // On a trusted network the VPN is paused: not a safe state, a warning.
    final paused = state.status?.trustedPause == true && state.status?.trustedNetwork == current;
    // An open network is never offered: it could not be trusted.
    final offerCurrent = current.isNotEmpty && !open && !list.contains(current);
    // With no network saved and nothing else to say, "Add a network by
    // name" follows "More" with no gap between them.
    final above = _more || list.isNotEmpty || (open && current.isNotEmpty) || offerCurrent;
    return PaCard(
      key: const Key('trusted-wifi'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.trustedTitle),
          const SizedBox(height: 6),
          Text(l.trustedBody, style: TextStyle(color: Pa.text2, fontSize: 14)),
          Flush(
            child: TextButton.icon(
              key: const Key('trusted-more'),
              onPressed: () => setState(() => _more = !_more),
              icon: Icon(_more ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18),
              label: Text(_more ? l.detailsHide : l.detailsShow),
            ),
          ),
          if (_more) Text(l.trustedMore, style: TextStyle(color: Pa.text2, fontSize: 14)),
          if (list.isNotEmpty) const SizedBox(height: 8),
          for (final name in list)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: Pa.line)),
              ),
              child: Row(
                children: [
                  Icon(Icons.wifi_rounded, size: 18, color: name == current && paused ? Pa.warning : Pa.muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      name != current
                          ? name
                          : paused
                          ? l.trustedHerePaused(name)
                          : l.trustedHere(name),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: name == current && paused ? Pa.warning : null,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l.trustedRemove(name),
                    icon: Icon(Icons.close_rounded, size: 18, color: Pa.muted),
                    onPressed: state.busy
                        ? null
                        : () => reported(
                            context,
                            state,
                            () => state.setTrustedWifi([...state.settings.trustedWifi]..remove(name)),
                          ),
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
          if (offerCurrent) ...[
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
          if (above) const SizedBox(height: 6),
          Flush(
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

/// The name of a network to trust: up to 32 bytes, as Wi-Fi names are,
/// and not one of [taken] already. What was typed is kept when the window
/// is closed by mistake.
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.taken, this.name = ''});
  final List<String> taken;
  final String name;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _ctrl = TextEditingController(text: widget.name);
  bool _tooLong = false;
  bool _taken = false;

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
    if (widget.taken.contains(name)) {
      setState(() => _taken = true);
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
        scrollable: true,
        content: TextField(
          key: const Key('trusted-name'),
          controller: _ctrl,
          autofocus: true,
          maxLength: 32,
          decoration: InputDecoration(
            hintText: l.trustedHint,
            counterText: '',
            errorText: _tooLong
                ? l.trustedTooLong
                : _taken
                ? l.trustedDuplicate
                : null,
            errorMaxLines: 2,
          ),
          onChanged: (_) {
            if (_tooLong || _taken) {
              setState(() {
                _tooLong = false;
                _taken = false;
              });
            }
          },
          onSubmitted: (_) => _done(),
        ),
        actions: [
          // Through the guard: a typed name is not thrown away unasked.
          TextButton(onPressed: () => Navigator.of(context).maybePop(), child: Text(l.close)),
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
      scrollable: true,
      content: Text(l.trustedLocationBody),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l.clipboardOfferDismiss)),
        FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(l.notifyAskContinue)),
      ],
    );
  }
}

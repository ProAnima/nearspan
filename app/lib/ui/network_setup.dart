import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/android_bridge.dart';
import '../core/app_state.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'dialogs.dart';

/// Opens a web page in the system browser (Tailscale's sign-in). The address
/// comes from the network's control server, so only a web address is opened:
/// on Windows a file or share path would be run, not shown.
Future<void> openInBrowser(String url) async {
  if (!isWebAddress(url)) return;
  if (Platform.isWindows) {
    await Process.start('rundll32', ['url.dll,FileProtocolHandler', url], mode: ProcessStartMode.detached);
  } else if (Platform.isLinux) {
    try {
      await Process.start('xdg-open', [url], mode: ProcessStartMode.detached);
    } on ProcessException {
      // No xdg-open (a minimal system): nothing opens the browser.
    }
  } else if (Platform.isAndroid || Platform.isIOS || Platform.isMacOS) {
    await AndroidBridge.openUrl(url);
  }
}

/// An absolute http or https address with a host.
bool isWebAddress(String url) {
  final uri = Uri.tryParse(url.trim());
  return uri != null && (uri.scheme == 'https' || uri.scheme == 'http') && uri.host.isNotEmpty;
}

/// Chooses and joins the private network: the relay's, an own Headscale
/// (address and key), the official Tailscale (sign-in in the browser) or
/// none. Used by onboarding, Settings and the Devices page.
class NetworkSetup extends StatefulWidget {
  const NetworkSetup({super.key, required this.state, this.allowNone = true, this.onJoined});
  final AppState state;
  final bool allowNone;

  /// Called after a network was joined (onboarding moves on).
  final VoidCallback? onJoined;

  @override
  State<NetworkSetup> createState() => _NetworkSetupState();
}

class _NetworkSetupState extends State<NetworkSetup> {
  /// The network chosen here; a choice not carried out yet outlives the page,
  /// with the fields typed for it.
  /// The pages offer different ones: a choice this page has not got, or no
  /// longer has (the relay was left), is no choice here.
  String get _kind {
    final chosen = widget.state.drafts['network'];
    return chosen != null && _offered.contains(chosen) ? chosen : _current();
  }

  late final _url = DraftController(
    widget.state,
    'headscale-url',
    initial: () => widget.state.mesh.network == 'headscale' ? widget.state.mesh.controlUrl : '',
  );
  late final _key = DraftController(widget.state, 'headscale-key');
  String? _error;

  /// Joining is on its way: the button shows it.
  bool _joining = false;

  String _current() {
    final n = widget.state.status?.network ?? widget.state.mesh.network;
    if (n != 'none' && _offered.contains(n)) return n;
    return widget.state.status?.enrolled == true ? 'relay' : 'tailscale';
  }

  List<String> get _offered => [
    if (widget.state.status?.enrolled == true) 'relay',
    'headscale',
    'tailscale',
    if (widget.allowNone) 'none',
  ];

  @override
  void dispose() {
    _url.dispose();
    _key.dispose();
    super.dispose();
  }

  /// Joins [_kind]. Leaving a network in use (another kind, or none) cuts
  /// its devices off, RDP sessions into this device included: asked first.
  Future<void> _join(String active, String Function(String) label) async {
    final l = AppLocalizations.of(context);
    final kind = _kind;
    final leaving = active.isNotEmpty && active != 'none' && active != kind;
    if (leaving) {
      final mobile = Platform.isAndroid || Platform.isIOS;
      final ok = kind == 'none'
          ? await confirmAction(
              context,
              title: l.networkOffTitle,
              body: mobile ? l.networkOffBodyMobile : l.networkOffBody,
              confirm: l.networkOffConfirm,
            )
          : await confirmAction(
              context,
              title: l.networkSwitchTitle(label(kind)),
              body: l.networkSwitchBody(label(active)),
              confirm: l.networkSwitchTo(label(kind)),
            );
      if (!ok || !mounted) return;
    }
    setState(() {
      _joining = true;
      _error = null;
    });
    final state = widget.state;
    final ok = await state.setNetwork(kind, controlUrl: _url.text.trim(), authKey: _key.text.trim());
    if (ok) {
      // Joined: neither the choice nor the key is waiting any more, also
      // when the page has gone (Devices shows the devices at once).
      for (final field in ['network', 'headscale-url', 'headscale-key']) {
        state.setDraft(field, null);
      }
    }
    if (!mounted) return;
    setState(() {
      _joining = false;
      _error = ok ? null : errorText(l, widget.state.errorCode, widget.state.error);
    });
    if (ok) widget.onJoined?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final st = widget.state.status;
    final mesh = widget.state.mesh;
    final active = st?.network ?? mesh.network;
    final kinds = <(String, String, IconData)>[
      if (st?.enrolled == true) ('relay', l.networkRelay, Icons.hub_rounded),
      ('headscale', l.networkHeadscale, Icons.dns_rounded),
      ('tailscale', l.networkTailscale, Icons.cloud_outlined),
      if (widget.allowNone) ('none', l.networkNone, Icons.block_rounded),
    ];
    String label(String kind) => switch (kind) {
      'relay' => l.networkRelay,
      'headscale' => l.networkHeadscale,
      'tailscale' => l.networkTailscale,
      _ => l.networkNone,
    };
    final joinedHere = active == _kind;
    // What runs now, apart from the chip being looked at.
    final (String, Color)? status = switch (active) {
      '' => null,
      'none' => widget.allowNone ? (l.networkStatusNone, Pa.muted) : null,
      _ when mesh.state == 'Running' => (
        [l.networkStatusUp(label(active)), if (mesh.name.isNotEmpty) mesh.name].join(' · '),
        Pa.success,
      ),
      _ when mesh.authUrl.isNotEmpty || mesh.state == 'NeedsLogin' => (l.networkStatusSignIn(label(active)), Pa.warning),
      _ => (l.networkStatusConnecting(label(active)), Pa.muted),
    };
    // The button for the chip being looked at: none for the network in use
    // (its status says it runs), but an own Headscale may get a new key and
    // a network that lost its sign-in with no page to open is joined again.
    final rejoin = _kind == 'headscale' || (_kind != 'none' && mesh.state == 'NeedsLogin' && mesh.authUrl.isEmpty);
    final String? action = switch (_kind) {
      _ when joinedHere && !rejoin => null,
      'none' => l.networkTurnOff,
      _ when active.isNotEmpty && active != 'none' && !joinedHere => l.networkSwitchTo(label(_kind)),
      _ => l.networkJoin,
    };
    final signIn = joinedHere && _kind != 'none' && mesh.authUrl.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: rowGap(context),
          children: [
            for (final (kind, text, icon) in kinds)
              ChoicePill(
                key: Key('network-chip-$kind'),
                icon: icon,
                // The network in use keeps its mark whichever chip is looked at.
                label: kind == active
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(child: Text('$text · ${l.networkCurrentMark}', overflow: TextOverflow.ellipsis)),
                          const SizedBox(width: 6),
                          Dot(kind == 'none' ? Pa.muted : Pa.success, size: 7),
                        ],
                      )
                    : Text(text),
                selected: _kind == kind,
                onSelected: () => setState(() {
                  _error = null;
                  if (kind == _current()) {
                    widget.state.drafts.remove('network');
                  } else {
                    widget.state.drafts['network'] = kind;
                  }
                }),
              ),
          ],
        ),
        if (status != null) ...[
          const SizedBox(height: 10),
          Row(
            key: const Key('network-status'),
            children: [
              Dot(status.$2),
              const SizedBox(width: 8),
              Expanded(
                child: Text(status.$1, style: TextStyle(color: status.$2, fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Text(
          switch (_kind) {
            'relay' => l.networkRelayBody,
            'headscale' => l.networkHeadscaleBody,
            'tailscale' => l.networkTailscaleBody,
            _ => l.networkNoneBody,
          },
          style: TextStyle(color: Pa.text2, fontSize: 14, height: 1.35),
        ),
        if (_kind == 'headscale') ...[
          const SizedBox(height: 12),
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(labelText: l.headscaleUrl, hintText: 'https://headscale.example.com'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _key,
            obscureText: true,
            onSubmitted: (_) => widget.state.busy || action == null ? null : _join(active, label),
            decoration: InputDecoration(labelText: l.headscaleKey, helperText: l.headscaleKeyHint),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: TextStyle(color: Pa.critical, fontSize: 13)),
        ],
        if (action != null || signIn) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (action != null)
                FilledButton(
                  key: const Key('network-join'),
                  onPressed: widget.state.busy ? null : () => _join(active, label),
                  child: BusyLabel(action, busy: _joining),
                ),
              if (signIn) ...[
                OutlinedButton.icon(
                  onPressed: () => openInBrowser(mesh.authUrl),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: Text(_kind == 'tailscale' ? l.tailscaleSignIn : l.signInPage),
                ),
                Text(l.tailscaleSignInBody, style: TextStyle(color: Pa.muted, fontSize: 13)),
              ],
            ],
          ),
          if (_joining) const WaitingNote(),
        ],
      ],
    );
  }
}

/// Asks before an action that cuts devices off (RDP sessions into this one
/// included); [confirm] names the action. Cancel has the focus. True to go
/// ahead.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
}) async {
  final l = AppLocalizations.of(context);
  return await showPaDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          key: const Key('confirm-dialog'),
          backgroundColor: Pa.card,
          title: Text(title),
          scrollable: true,
          content: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Text(body)),
          actions: [
            TextButton(autofocus: true, onPressed: () => Navigator.of(context).pop(false), child: Text(l.cancel)),
            FilledButton(
              key: const Key('confirm-ok'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(confirm),
            ),
          ],
        ),
      ) ??
      false;
}

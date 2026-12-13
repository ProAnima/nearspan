import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/android_bridge.dart';
import '../core/app_state.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';

/// Opens a web page in the system browser (Tailscale's sign-in). The address
/// comes from the network's control server, so only a web address is opened:
/// on Windows a file or share path would be run, not shown.
Future<void> openInBrowser(String url) async {
  if (!isWebAddress(url)) return;
  if (Platform.isWindows) {
    await Process.start('rundll32', ['url.dll,FileProtocolHandler', url], mode: ProcessStartMode.detached);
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
  late String _kind = _current();
  late final _url = TextEditingController(text: widget.state.mesh.network == 'headscale' ? widget.state.mesh.controlUrl : '');
  final _key = TextEditingController();
  String? _error;

  String _current() {
    final n = widget.state.status?.network ?? widget.state.mesh.network;
    if (n.isNotEmpty && n != 'none') return n;
    return widget.state.status?.enrolled == true ? 'relay' : 'tailscale';
  }

  @override
  void dispose() {
    _url.dispose();
    _key.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final l = AppLocalizations.of(context);
    final ok = await widget.state.setNetwork(_kind, controlUrl: _url.text.trim(), authKey: _key.text.trim());
    if (!mounted) return;
    setState(() => _error = ok ? null : errorText(l, widget.state.errorCode, widget.state.error));
    if (ok) {
      _key.clear();
      widget.onJoined?.call();
    }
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
    final joinedHere = active == _kind;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (kind, label, icon) in kinds)
              ChoiceChip(
                avatar: Icon(icon, size: 18, color: _kind == kind ? Pa.accent : Pa.text2),
                label: Text(label),
                selected: _kind == kind,
                showCheckmark: false,
                backgroundColor: Pa.well,
                selectedColor: Pa.accentSurface,
                side: BorderSide(color: _kind == kind ? Pa.accent : Pa.lineStrong),
                labelStyle: TextStyle(color: _kind == kind ? Pa.text : Pa.text2, fontWeight: FontWeight.w600),
                onSelected: (_) => setState(() {
                  _kind = kind;
                  _error = null;
                }),
              ),
          ],
        ),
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
            decoration: InputDecoration(labelText: l.headscaleKey, helperText: l.headscaleKeyHint),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: TextStyle(color: Pa.critical, fontSize: 13)),
        ],
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton(
              onPressed: widget.state.busy || (joinedHere && _kind != 'headscale') ? null : _join,
              child: Text(switch ((_kind, joinedHere)) {
                ('none', true) => l.networkIsOff,
                ('none', false) => l.networkTurnOff,
                ('headscale', _) => l.networkJoin,
                (_, true) => l.networkJoined,
                _ => l.networkJoin,
              }),
            ),
            if (joinedHere && mesh.authUrl.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () => openInBrowser(mesh.authUrl),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: Text(_kind == 'tailscale' ? l.tailscaleSignIn : l.signInPage),
              ),
            if (joinedHere && _kind != 'none')
              Text(
                mesh.state == 'Running'
                    ? (mesh.name.isEmpty ? l.networkUnnamed : l.networkOnline(mesh.name))
                    : (mesh.authUrl.isNotEmpty ? l.tailscaleSignInBody : l.networkConnecting),
                style: TextStyle(color: mesh.state == 'Running' ? Pa.success : Pa.muted, fontSize: 13),
              ),
          ],
        ),
      ],
    );
  }
}

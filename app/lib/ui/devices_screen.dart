import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../core/enroll_input.dart';
import '../core/locale_controller.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'device_manager.dart';
import 'dialogs.dart';
import 'network_setup.dart';
import 'onboarding_screen.dart';

/// T1: this PC's "Allow connections" switch and the private network's
/// devices (device_manager.dart) with one-click RDP and a path check. While
/// devices are selected a bar at the bottom of the page acts on all of them.
class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key, required this.state, required this.locale});
  final AppState state;
  final LocaleController locale;

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  final _selection = DeviceSelection();

  AppState get state => widget.state;
  LocaleController get locale => widget.locale;

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: _page(context)),
        PositionedDirectional(
          start: 16,
          end: 16,
          bottom: 16,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: DeviceBulkBar(selection: _selection),
            ),
          ),
        ),
      ],
    );
  }

  Widget _page(BuildContext context) {
    final l = AppLocalizations.of(context);
    final devices = state.mesh.devices;
    final self = devices.where((d) => d.self).firstOrNull;
    final peers = devices.where((d) => !d.self).toList();
    // The list shows the other devices only: so does the count.
    final online = peers.where((d) => d.online).length;
    final stopped = state.mesh.state == 'stopped';
    final none = (state.status?.network ?? state.mesh.network) == 'none';
    // A code adds a device to the relay's network only.
    final canAdd = !(state.enrollment.deviceId.isEmpty || state.enrollment.revoked || state.mesh.network != 'relay');

    return ListView(
      padding: pagePadding(context),
      children: [
        PageHeader(
          title: l.navDevices,
          subtitle: peers.isEmpty || stopped || none
              ? l.devicesSubtitle
              : '${l.devicesSubtitle} · ${l.devicesCount(online, peers.length)}',
          trailing: !canAdd
              ? null
              : FilledButton.icon(
                  onPressed: state.busy ? null : () => showAddDeviceDialog(context, state),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: Text(l.addDevice),
                ),
        ),
        const SizedBox(height: Pa.headerGap),
        if (Platform.isWindows) ...[
          _ThisPc(state: state, name: self?.name ?? state.status?.deviceName ?? ''),
          const SizedBox(height: Pa.gap),
        ],
        if (state.mesh.state == 'NeedsLogin' && state.mesh.network != 'relay')
          // An own Headscale or Tailscale wants a (new) key or a sign-in.
          PaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.meshNeedsSignIn, style: TextStyle(color: Pa.text2, fontSize: 14)),
                const SizedBox(height: 12),
                NetworkSetup(state: state, allowNone: false),
              ],
            ),
          )
        else if (state.mesh.state == 'NeedsLogin')
          // The node lost its sign-in (an interrupted first start): a new
          // code brings a fresh one-time key.
          PaCard(
            color: Pa.warningSurface,
            borderColor: Pa.warning.withValues(alpha: 0.35),
            child: NoticeRow(
              icon: Icons.key_rounded,
              color: Pa.warning,
              text: l.meshNeedsLogin,
              action: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Pa.warning,
                  side: BorderSide(color: Pa.warning.withValues(alpha: 0.5)),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      body: OnboardingScreen(state: state, locale: locale, startAtCode: true),
                    ),
                  ),
                ),
                child: Text(l.enterNewCode),
              ),
            ),
          )
        else if (none)
          PaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle(l.networkTitle),
                const SizedBox(height: 6),
                Text(l.networkBody, style: TextStyle(color: Pa.text2, fontSize: 14)),
                const SizedBox(height: 14),
                NetworkSetup(state: state, allowNone: false),
              ],
            ),
          )
        else if (stopped)
          _MeshStopped(state: state)
        else if (devices.isEmpty)
          // Running, but the device list has not come yet.
          PaCard(
            child: Text(l.networkConnecting, style: TextStyle(color: Pa.text2)),
          )
        else
          DeviceManager(state: state, locale: locale, peers: peers, canAdd: canAdd, selection: _selection),
        // Room under the last row for the selection bar.
        ListenableBuilder(
          listenable: _selection,
          builder: (context, _) => SizedBox(height: _selection.active ? 76 : 0),
        ),
      ],
    );
  }
}

/// The private network is stopped (the VPN is off and the network is not
/// kept on): say what that means and offer both ways to start it.
class _MeshStopped extends StatelessWidget {
  const _MeshStopped({required this.state});
  final AppState state;

  /// At once, not in turn with the other actions: the press is for the VPN
  /// as it is now, and a second one waiting behind it would turn it off.
  Future<void> _connect(BuildContext context, AppLocalizations l) async {
    final messenger = ScaffoldMessenger.of(context);
    await state.toggleConnection();
    final error = state.homeError;
    if (error != null) showNote(messenger, errorText(l, state.homeErrorCode, error), failed: true);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final mobile = Platform.isAndroid || Platform.isIOS;
    final st = state.status;
    final actions = [
      if (!state.settings.meshAlways)
        FilledButton(
          key: const Key('mesh-turn-on'),
          onPressed: state.busy ? null : () => reported(context, state, () => state.setMeshAlways(true)),
          child: Text(l.meshTurnOn),
        ),
      if (st != null && st.canConnect && !st.active)
        OutlinedButton(
          key: const Key('mesh-connect-vpn'),
          onPressed: state.toggling ? null : () => _connect(context, l),
          child: Text(l.connectVpn),
        ),
    ];
    return PaCard(
      key: const Key('mesh-stopped'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(mobile ? l.meshStoppedMobile : l.meshStopped, style: TextStyle(color: Pa.text2, fontSize: 14)),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: rowGap(context), children: actions),
          ],
        ],
      ),
    );
  }
}

/// "Set up remote access" in one click, with a checklist of what it did.
class _ThisPc extends StatefulWidget {
  const _ThisPc({required this.state, required this.name});
  final AppState state;
  final String name;

  @override
  State<_ThisPc> createState() => _ThisPcState();
}

class _ThisPcState extends State<_ThisPc> {
  /// What came of the last press of "Set up" (done, or why it failed). It
  /// goes as soon as access changes: it would describe the old state.
  String? _message;
  bool _messageFailed = false;
  late bool _allowed = state.rdp.allowed;
  late bool _complete = state.rdp.complete;

  /// "Set up" is at work (not just any action).
  bool _setting = false;

  /// The full checklist, with every item green (folded to one line then).
  bool _showChecks = false;

  AppState get state => widget.state;

  @override
  void didUpdateWidget(covariant _ThisPc oldWidget) {
    super.didUpdateWidget(oldWidget);
    final rdp = state.rdp;
    if (rdp.allowed != _allowed || rdp.complete != _complete) {
      _allowed = rdp.allowed;
      _complete = rdp.complete;
      _message = null;
    }
  }

  Future<void> _setup() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _message = null;
      _setting = true;
    });
    final ok = await state.setupRdp();
    if (!mounted) return;
    setState(() {
      _setting = false;
      _allowed = state.rdp.allowed;
      _complete = state.rdp.complete;
      _messageFailed = state.actionError != null;
      _message = _messageFailed ? errorText(l, state.errorCode, state.actionError) : (ok ? l.rdpDone : null);
    });
  }

  /// Turning access off from inside an RDP session ends it: asked first.
  Future<void> _turnOff() async {
    final l = AppLocalizations.of(context);
    final ok = await confirmAction(context, title: l.rdpTurnOffTitle, body: l.rdpTurnOffBody, confirm: l.rdpTurnOff);
    if (!ok || !mounted) return;
    await _change(state.disableRdp);
  }

  Future<void> _closeBuiltin() => _change(state.closeBuiltinRdp);

  /// Closes a way in. When it could not, that is said here: silence would
  /// read as done, with the computer still open.
  Future<void> _change(Future<void> Function() action) async {
    final l = AppLocalizations.of(context);
    setState(() => _message = null);
    final error = await attempt(l, state, action);
    if (mounted && error != null) {
      setState(() {
        _message = error;
        _messageFailed = true;
      });
    }
  }

  /// Set up or repair, the details, turn access off.
  Widget _actions(AppLocalizations l, bool folded) {
    final rdp = state.rdp;
    final setup = rdp.complete
        ? null
        : FilledButton.icon(
            onPressed: state.busy ? null : _setup,
            icon: _setting
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.auto_fix_high_rounded, size: 20),
            // Room for a label that wraps at a large font.
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8)),
            label: Text(rdp.allowed ? l.rdpRepair : l.rdpSetup),
          );
    final details = TextButton.icon(
      key: const Key('rdp-details'),
      onPressed: () => setState(() => _showChecks = !_showChecks),
      icon: Icon(folded ? Icons.expand_more_rounded : Icons.expand_less_rounded, size: 20),
      label: Text(folded ? l.detailsShow : l.detailsHide),
    );
    final off = TextButton(
      key: const Key('rdp-turn-off'),
      onPressed: state.busy ? null : _turnOff,
      child: Text(l.rdpTurnOff, style: TextStyle(color: Pa.text2)),
    );
    // On a phone the text button goes under the filled one, in line with it.
    if (setup != null && rdp.allowed && layoutWidth(context) < 600) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [setup, Flush(child: off)]);
    }
    return Wrap(
      spacing: 8,
      runSpacing: rowGap(context),
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [?setup, if (rdp.complete) Flush(inline: true, child: details), if (rdp.allowed) off],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final rdp = state.rdp;
    final unsupported = rdp.edition.isNotEmpty && !rdp.supported;
    final checks = <(String, bool)>[
      (l.rdpCheckEnabled, rdp.rdpEnabled),
      (l.rdpCheckNla, rdp.nla),
      (l.rdpCheckService, rdp.serviceRunning),
      (l.rdpCheckFirewall, rdp.meshRule),
      (l.rdpCheckPing, rdp.pingRule),
      if (rdp.user.isNotEmpty) (l.rdpCheckUser(rdp.user), rdp.userAllowed),
      (l.rdpCheckListening, rdp.listening),
    ];
    final failed = state.errorCode == 'needs_admin' || state.errorCode == 'admin_required' || _messageFailed;
    // On, but some item fails: not the green "On".
    final incomplete = rdp.allowed && !rdp.complete;
    final (String status, Color statusColor) = unsupported
        ? (l.rdpUnsupported(rdp.edition), Pa.text2)
        : incomplete
        ? (l.rdpOnIncomplete, Pa.warning)
        : rdp.allowed
        ? (l.rdpOn, Pa.success)
        : (l.rdpSetupBody, Pa.text2);
    final folded = rdp.complete && !_showChecks;
    return PaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.thisDevice(widget.name.isEmpty ? '—' : widget.name),
            style: TextStyle(color: Pa.muted, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            // Windows Home takes no connections: no promise in the title.
            unsupported ? l.rdpUnsupportedTitle : l.allowRdp,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(status, key: const Key('rdp-status'), style: TextStyle(color: statusColor, fontSize: 14)),
          if (rdp.userNoPassword) ...[
            const SizedBox(height: 6),
            Text(l.rdpNoPassword, style: TextStyle(color: Pa.critical, fontSize: 14)),
          ],
          if (!unsupported) ...[
            const SizedBox(height: 16),
            if (folded)
              // Everything green: one line, the list on request.
              Row(
                children: [
                  Icon(Icons.check_circle_rounded, size: 18, color: Pa.success),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(l.rdpChecksPassed(checks.length), style: TextStyle(color: Pa.text, fontSize: 14)),
                  ),
                ],
              )
            else
              LayoutBuilder(
                builder: (context, c) {
                  final perRow = layoutWidth(context, c.maxWidth) >= 640 ? 2 : 1;
                  final width = (c.maxWidth - 16 * (perRow - 1)) / perRow;
                  return Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      for (final (text, ok) in checks)
                        SizedBox(
                          width: width,
                          child: Row(
                            children: [
                              Icon(
                                ok
                                    ? Icons.check_circle_rounded
                                    : (rdp.allowed ? Icons.error_outline_rounded : Icons.radio_button_unchecked_rounded),
                                size: 18,
                                color: ok ? Pa.success : (rdp.allowed ? Pa.warning : Pa.muted),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(text, style: TextStyle(color: ok ? Pa.text : Pa.text2, fontSize: 14)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            SizedBox(height: rdp.complete ? 6 : 14),
            _actions(l, folded),
            if (_message != null) ...[
              const SizedBox(height: 10),
              Text(_message!, style: TextStyle(color: failed ? Pa.critical : Pa.success, fontSize: 14)),
            ],
          ],
          if (rdp.allowed && !unsupported) ...[
            const SizedBox(height: 10),
            Text(l.rdpSignInHint, style: TextStyle(color: Pa.muted, fontSize: 13)),
          ],
          if (rdp.builtinOpen && !unsupported) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Pa.warningSurface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Pa.warning.withValues(alpha: 0.35)),
              ),
              child: NoticeRow(
                icon: Icons.warning_amber_rounded,
                color: Pa.warning,
                text: l.rdpBuiltinOpen,
                action: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Pa.warning,
                    side: BorderSide(color: Pa.warning.withValues(alpha: 0.5)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  ),
                  onPressed: state.busy ? null : _closeBuiltin,
                  child: Text(l.rdpCloseBuiltin, textAlign: TextAlign.center),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Asks the panel for a one-time connection key and shows the server
/// address and the key, large enough to read off the screen and type on the
/// new device, each with its own copy button, and the link with both. The
/// window opens at once and says that it waits: a panel far away takes
/// seconds.
Future<void> showAddDeviceDialog(BuildContext context, AppState state) => showPaDialog<void>(
  context: context,
  builder: (_) => _AddDeviceWindow(state: state),
);

class _AddDeviceWindow extends StatefulWidget {
  const _AddDeviceWindow({required this.state});
  final AppState state;

  @override
  State<_AddDeviceWindow> createState() => _AddDeviceWindowState();
}

class _AddDeviceWindowState extends State<_AddDeviceWindow> {
  EnrollCode? _code;

  /// Why there is no key; null while it is asked for.
  String? _error;
  bool _asked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    // The state tells its listeners at once: not while this window is built.
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  Future<void> _ask() async {
    if (!mounted) return;
    final l = AppLocalizations.of(context);
    setState(() => _error = null);
    EnrollCode? code;
    final error = await attempt(l, widget.state, () async => code = await widget.state.issueCode());
    if (!mounted) return;
    setState(() {
      _code = code;
      _error = code == null ? error ?? l.errBusy : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final code = _code;
    final error = _error;
    return AlertDialog(
      title: Text(l.addDeviceTitle),
      scrollable: true,
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, minWidth: 280),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (code != null) ...[
              Text(l.addDeviceBody),
              const SizedBox(height: 18),
              _NewDeviceKey(share: newDeviceShare(code, widget.state.enrollment.panelBase), expiresAt: code.expiresAt),
            ] else if (error != null)
              Semantics(
                liveRegion: true,
                child: Text(error, key: const Key('add-device-error'), style: TextStyle(color: Pa.critical)),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: CircularProgressIndicator(
                    key: const Key('add-device-wait'),
                    semanticsLabel: l.addDeviceTitle,
                    color: Pa.accent,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.close)),
        if (error != null) FilledButton(key: const Key('add-device-retry'), onPressed: _ask, child: Text(l.retry)),
      ],
    );
  }
}

/// The server address and the key, each with its copy button, when the key
/// expires, and "Copy link". A copied value shows a check mark.
class _NewDeviceKey extends StatefulWidget {
  const _NewDeviceKey({required this.share, required this.expiresAt});
  final ({String server, String code, String link}) share;
  final DateTime expiresAt;

  @override
  State<_NewDeviceKey> createState() => _NewDeviceKeyState();
}

class _NewDeviceKeyState extends State<_NewDeviceKey> {
  /// What was copied last: 'server', 'key' or 'link'.
  String _copied = '';

  /// Tells when the key's time is over.
  Timer? _end;
  bool _expired = false;

  @override
  void initState() {
    super.initState();
    // The key has just been made: when this computer's clock says that its
    // time is over, it is the clock that is wrong. The relay gives ten
    // minutes.
    final left = widget.expiresAt.difference(DateTime.now());
    _end = Timer(left > Duration.zero ? left : const Duration(minutes: 10), () => setState(() => _expired = true));
  }

  @override
  void dispose() {
    _end?.cancel();
    super.dispose();
  }

  Future<void> _copy(String what, String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) setState(() => _copied = what);
  }

  Widget _value(String what, String label, String value, String tooltip, Widget text) => Container(
    padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 4, 8),
    decoration: BoxDecoration(color: Pa.well, borderRadius: BorderRadius.circular(Pa.radiusControl)),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(color: Pa.muted, fontSize: 12)),
              const SizedBox(height: 2),
              text,
            ],
          ),
        ),
        IconButton(
          key: Key('copy-$what'),
          tooltip: tooltip,
          onPressed: () => _copy(what, value),
          icon: Icon(_copied == what ? Icons.check_rounded : Icons.copy_rounded, size: 20),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final share = widget.share;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _value(
          'server',
          l.enrollServerLabel,
          share.server,
          l.copyServer,
          Text(share.server, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        ),
        const SizedBox(height: 10),
        _value(
          'key',
          l.enrollCodeLabel,
          share.code,
          l.copyKey,
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              share.code,
              maxLines: 1,
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: 4, color: Pa.text),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            _expired ? l.keyExpired : l.keyValidUntil(formatTime(context, widget.expiresAt)),
            key: const Key('key-valid'),
            textAlign: TextAlign.center,
            style: TextStyle(color: _expired ? Pa.critical : Pa.muted, fontSize: 13),
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          key: const Key('copy-link'),
          onPressed: () => _copy('link', share.link),
          icon: Icon(_copied == 'link' ? Icons.check_rounded : Icons.link_rounded, size: 18),
          label: Text(_copied == 'link' ? l.copied : l.shareCopy),
        ),
      ],
    );
  }
}

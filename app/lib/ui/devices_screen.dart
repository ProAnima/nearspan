import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/android_bridge.dart';
import '../core/app_state.dart';
import '../core/enroll_input.dart';
import '../core/locale_controller.dart';
import '../core/models.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'dialogs.dart';
import 'folder_drag.dart';
import 'network_setup.dart';
import 'onboarding_screen.dart';

/// T1: this PC's "Allow connections" switch and the private network list
/// with one-click RDP and a path check.
class DevicesScreen extends StatelessWidget {
  const DevicesScreen({super.key, required this.state, required this.locale});
  final AppState state;
  final LocaleController locale;

  @override
  Widget build(BuildContext context) {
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
          _DeviceList(state: state, peers: peers, canAdd: canAdd),
      ],
    );
  }
}

/// The private network is stopped (the VPN is off and the network is not
/// kept on): say what that means and offer both ways to start it.
class _MeshStopped extends StatelessWidget {
  const _MeshStopped({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final mobile = Platform.isAndroid || Platform.isIOS;
    final st = state.status;
    final actions = [
      if (!state.settings.meshAlways)
        FilledButton(
          key: const Key('mesh-turn-on'),
          onPressed: state.busy ? null : () => state.setMeshAlways(true),
          child: Text(l.meshTurnOn),
        ),
      if (st != null && st.canConnect && !st.active)
        OutlinedButton(
          key: const Key('mesh-connect-vpn'),
          onPressed: state.toggling ? null : state.toggleConnection,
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
            Wrap(spacing: 10, runSpacing: 10, children: actions),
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
  late bool _allowed = state.rdp.allowed;
  late bool _complete = state.rdp.complete;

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
    setState(() => _message = null);
    final ok = await state.setupRdp();
    if (!mounted) return;
    setState(() {
      _allowed = state.rdp.allowed;
      _complete = state.rdp.complete;
      _message = state.actionError != null ? errorText(l, state.errorCode, state.actionError) : (ok ? l.rdpDone : null);
    });
  }

  /// Turning access off from inside an RDP session ends it: asked first.
  Future<void> _turnOff() async {
    final l = AppLocalizations.of(context);
    final ok = await confirmAction(context, title: l.rdpTurnOffTitle, body: l.rdpTurnOffBody, confirm: l.rdpTurnOff);
    if (!ok || !mounted) return;
    setState(() => _message = null);
    await state.disableRdp();
  }

  Future<void> _closeBuiltin() async {
    setState(() => _message = null);
    await state.closeBuiltinRdp();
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
    final failed =
        state.errorCode == 'needs_admin' ||
        state.errorCode == 'admin_required' ||
        (_message != null && state.actionError != null);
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
      padding: const EdgeInsets.all(24),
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
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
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
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (!rdp.complete)
                  FilledButton.icon(
                    onPressed: state.busy ? null : _setup,
                    icon: state.busy
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.auto_fix_high_rounded, size: 20),
                    // Room for a label that wraps at a large font.
                    style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8)),
                    label: Text(rdp.allowed ? l.rdpRepair : l.rdpSetup),
                  ),
                if (rdp.complete)
                  TextButton.icon(
                    key: const Key('rdp-details'),
                    onPressed: () => setState(() => _showChecks = !_showChecks),
                    icon: Icon(folded ? Icons.expand_more_rounded : Icons.expand_less_rounded, size: 20),
                    label: Text(folded ? l.detailsShow : l.detailsHide),
                  ),
                if (rdp.allowed)
                  TextButton(
                    key: const Key('rdp-turn-off'),
                    onPressed: state.busy ? null : _turnOff,
                    child: Text(l.rdpTurnOff, style: TextStyle(color: Pa.text2)),
                  ),
              ],
            ),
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

/// The path to a device: latency first (a narrow pill keeps it), "relayed"
/// in plain words; a failure says "No reply", the technical reason only in
/// the tooltip.
String _pathText(AppLocalizations l, PathInfo p) {
  if (p.error.isNotEmpty) return l.pathNoReply;
  if (p.direct) return l.pathDirectMs(p.latencyMs);
  final relay = p.relay.replaceFirst('derp:', '').replaceFirst('peer:', '');
  return l.pathRelayMs(relay.isEmpty ? '?' : relay, p.latencyMs);
}

/// The private network's devices as a list: by folder (the relay's or this
/// device's own), each folder folding away, a search over names and
/// addresses, and the devices in no folder at the end.
class _DeviceList extends StatefulWidget {
  const _DeviceList({required this.state, required this.peers, required this.canAdd});
  final AppState state;
  final List<MeshDevice> peers;

  /// A device can be added from here (the relay's network, by code).
  final bool canAdd;

  @override
  State<_DeviceList> createState() => _DeviceListState();
}

class _DeviceListState extends State<_DeviceList> {
  final _collapsed = <String>{};
  final _search = TextEditingController();
  String _query = '';

  AppState get state => widget.state;
  bool get _local => state.mesh.folderSource != 'relay';

  @override
  void initState() {
    super.initState();
    _drag.addListener(_dragged);
  }

  @override
  void dispose() {
    _search.dispose();
    _drag.dispose();
    super.dispose();
  }

  /// Asks for a folder name; a name another folder has is refused inside
  /// the window, which stays open.
  Future<String?> _askName({required bool create, String initial = ''}) async {
    final l = AppLocalizations.of(context);
    final taken = {for (final f in _ownFolders) f.name}..remove(initial);
    final c = TextEditingController(text: initial);
    final name = await showPaDialog<String>(
      context: context,
      builder: (context) => UnsavedGuard(
        dirty: () => c.text != initial,
        child: ValueListenableBuilder<TextEditingValue>(
          valueListenable: c,
          builder: (context, value, _) {
            final text = value.text.trim();
            final exists = taken.contains(text);
            final ok = text.isNotEmpty && !exists;
            void submit() {
              if (ok) Navigator.of(context).pop(text);
            }

            return AlertDialog(
              backgroundColor: Pa.card,
              title: Text(create ? l.folderNew : l.folderRename),
              content: TextField(
                key: const Key('folder-name'),
                controller: c,
                autofocus: true,
                maxLength: 64,
                decoration: InputDecoration(labelText: l.folderName, errorText: exists ? l.folderExists : null),
                onSubmitted: (_) => submit(),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.cancel)),
                FilledButton(
                  key: const Key('folder-save'),
                  onPressed: ok ? submit : null,
                  child: Text(create ? l.folderCreate : l.save),
                ),
              ],
            );
          },
        ),
      ),
    );
    // After the closing animation, which still shows the field.
    Future<void>.delayed(const Duration(seconds: 1), c.dispose);
    return name;
  }

  List<DeviceFolder> get _ownFolders => [for (final f in state.settings.folders) DeviceFolder(f.name, [...f.devices])];

  Future<void> _newFolder() async {
    final name = (await _askName(create: true))?.trim() ?? '';
    if (name.isEmpty) return;
    final folders = _ownFolders;
    if (folders.any((f) => f.name == name)) return;
    await state.saveFolders([...folders, DeviceFolder(name)]);
  }

  Future<void> _rename(DeviceFolder f) async {
    final name = (await _askName(create: false, initial: f.name))?.trim() ?? '';
    if (name.isEmpty || name == f.name) return;
    final folders = _ownFolders;
    if (folders.any((x) => x.name == name)) return;
    // Folding is kept by name: it follows the folder.
    if (_collapsed.remove(f.name)) _collapsed.add(name);
    await state.saveFolders([for (final x in folders) x.name == f.name ? DeviceFolder(name, x.devices) : x]);
  }

  /// Deletes at once and offers to bring the folder back.
  Future<void> _delete(DeviceFolder f) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final before = _ownFolders;
    await state.saveFolders([for (final x in before) if (x.name != f.name) x]);
    if (state.actionError != null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(l.folderDeleted),
        action: SnackBarAction(label: l.undo, onPressed: () => state.saveFolders(before)),
      ),
    );
  }

  Future<void> _move(MeshDevice d, String? folder) => state.saveFolders([
    for (final x in _ownFolders)
      DeviceFolder(x.name, [
        for (final n in x.devices) if (n != d.name) n,
        if (x.name == folder) d.name,
      ]),
  ]);

  /// A device dragged onto a folder; the list follows it to show "No
  /// folder" while one is dragged.
  final _drag = FolderDrag();
  String? _dragging;


  /// The device that was just moved, and how many moves there were: its
  /// row sends one ring for each, until the ring is over.
  String? _landed;
  var _drops = 0;

  /// A device moved from one folder to another (null: "No folder"), by a
  /// drop, its menu or Undo. It waits for a save already on its way; the
  /// snackbar says where the device went, or why not, and can take it back.
  Future<void> _drop(MeshDevice d, String? from, String? to, {bool undo = true}) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    for (var i = 0; i < 100 && state.busy; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (!mounted) return;
    await _move(d, to);
    if (!mounted) return;
    messenger.removeCurrentSnackBar();
    if (state.actionError != null) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(l, state.errorCode, state.actionError))));
      return;
    }
    setState(() {
      _landed = d.name;
      _drops++;
    });
    messenger.showSnackBar(
      SnackBar(
        content: Text(to == null ? l.deviceMovedOut(d.name) : l.deviceMovedTo(d.name, to)),
        action: undo ? SnackBarAction(label: l.undo, onPressed: () => _undo(d.name, from, to)) : null,
      ),
    );
  }

  /// Back where the device was, only if nothing moved it since and its old
  /// folder is still there.
  void _undo(String name, String? from, String? to) {
    final folders = _ownFolders;
    final now = folders.where((f) => f.devices.contains(name)).firstOrNull?.name;
    if (now != to || (from != null && !folders.any((f) => f.name == from))) return;
    final d = widget.peers.where((p) => p.name == name).firstOrNull;
    if (d != null) _drop(d, to, from, undo: false);
  }

  void _ringDone(String name) {
    if (mounted && _landed == name) setState(() => _landed = null);
  }

  void _dragged() {
    final name = _drag.device?.name;
    if (_dragging != name) setState(() => _dragging = name);
  }

  bool _matches(MeshDevice d) {
    final q = _query.trim().toLowerCase();
    return q.isEmpty || d.name.toLowerCase().contains(q) || d.address.contains(q) || d.os.toLowerCase().contains(q);
  }

  /// No other device yet: say how to add one.
  Widget _empty(AppLocalizations l) => PaCard(
    key: const Key('devices-empty'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.devices_other_rounded, color: Pa.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                state.mesh.network == 'relay' ? l.devicesEmpty : l.devicesEmptyOwn,
                style: TextStyle(color: Pa.text2, fontSize: 14, height: 1.35),
              ),
            ),
          ],
        ),
        if (widget.canAdd) ...[
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: state.busy ? null : () => showAddDeviceDialog(context, state),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(l.addDevice),
          ),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (widget.peers.isEmpty) return _empty(l);
    final mesh = state.mesh;
    final folders = mesh.folders;
    final searching = _query.trim().isNotEmpty;
    final shown = [for (final d in widget.peers) if (_matches(d)) d];
    final byName = {for (final d in shown) d.name: d};
    final placed = <String>{};
    final groups = <(DeviceFolder?, List<MeshDevice>)>[];
    for (final f in folders) {
      final members = [for (final n in f.devices) if (byName[n] != null && placed.add(n)) byName[n]!];
      // While searching, a folder without a match is only in the way.
      if (!searching || members.isNotEmpty) groups.add((f, members));
    }
    final rest = [for (final d in shown) if (!placed.contains(d.name)) d];
    // Devices drag onto the device's own folders only: the relay's are not
    // changed here.
    final canDrag = _local && folders.isNotEmpty;
    if (rest.isNotEmpty || (folders.isEmpty && !searching)) {
      groups.add((null, rest));
    } else if (canDrag && _dragging != null) {
      // Every device is in a folder: "No folder" shows up while one is
      // dragged, as the place to take it out of its folder, right under
      // the folder it comes from, so it is near and nothing above moves.
      final from = groups.indexWhere((g) => g.$2.any((d) => d.name == _dragging));
      groups.insert(from < 0 ? groups.length : from + 1, (null, const []));
    }
    // The folder each shown device is in, as the list shows it.
    final home = {
      for (final (folder, members) in groups)
        for (final d in members) d.name: folder?.name,
    };
    Widget group(DeviceFolder? folder, List<MeshDevice> members) {
      final collapsed = _collapsed.contains(folder?.name ?? '');
      final column = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (folder != null || folders.isNotEmpty)
            _FolderHeader(
              name: folder?.name ?? l.folderNone,
              online: members.where((d) => d.online).length,
              total: members.length,
              collapsed: collapsed,
              onToggle: () => setState(() {
                final key = folder?.name ?? '';
                if (!_collapsed.remove(key)) _collapsed.add(key);
              }),
              onRename: _local && folder != null ? () => _rename(folder) : null,
              onDelete: _local && folder != null ? () => _delete(folder) : null,
            ),
          if (folder == null && members.isEmpty && _dragging != null)
            Padding(
              key: const Key('folder-drop-out'),
              padding: const EdgeInsetsDirectional.fromSTEB(30, 0, 8, 12),
              child: Text(l.folderDropOut, style: TextStyle(color: Pa.muted, fontSize: 13)),
            ),
          if (!collapsed)
            for (final d in members)
              DraggableDevice(
                key: ValueKey('device-${d.name}'),
                device: d,
                drag: canDrag ? _drag : null,
                child: _DeviceRow(
                  state: state,
                  device: d,
                  // Moving is offered with own folders to move to.
                  folders: canDrag ? [for (final f in folders) f.name] : null,
                  folder: folder?.name,
                  onMove: (to) => _drop(d, folder?.name, to),
                  ring: _landed == d.name ? _drops : null,
                  onRingDone: () => _ringDone(d.name),
                ),
              ),
        ],
      );
      if (!canDrag) return column;
      return FolderDropZone(
        key: Key('folder-drop-${folder?.name ?? ''}'),
        drag: _drag,
        // Not back where it came from.
        accepts: (d) => home.containsKey(d.name) && home[d.name] != folder?.name,
        onDrop: (d) => _drop(d, home[d.name], folder?.name),
        child: column,
      );
    }

    final card = PaCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, c) => Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  // The whole width on a phone; on a desktop room for the
                  // hint, not the whole row.
                  width: c.maxWidth < 440 ? c.maxWidth : 420,
                  child: TextField(
                    key: const Key('devices-search'),
                    controller: _search,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      isDense: true,
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      hintText: l.devicesSearch,
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              key: const Key('devices-search-clear'),
                              tooltip: l.searchClear,
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () => setState(() {
                                _search.clear();
                                _query = '';
                              }),
                            ),
                    ),
                  ),
                ),
                if (mesh.relayFolders)
                  FitWidth(
                    child: SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: 'relay', label: Text(l.foldersRelay)),
                        ButtonSegment(value: 'local', label: Text(l.foldersLocal)),
                      ],
                      selected: {mesh.folderSource},
                      onSelectionChanged: state.busy ? null : (v) => state.setFolderSource(v.first),
                    ),
                  ),
                if (_local)
                  TextButton.icon(
                    onPressed: state.busy ? null : _newFolder,
                    icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                    label: Text(l.folderNew),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                l.devicesNoMatch(_query.trim()),
                key: const Key('devices-no-match'),
                style: TextStyle(color: Pa.text2, fontSize: 14),
              ),
            ),
          for (final (folder, members) in groups) group(folder, members),
        ],
      ),
    );
    // While a device is dragged the rows under it do not light up as if
    // hovered, and the pointer keeps the grabbing hand; the wheel still
    // scrolls the page.
    final dragging = _dragging != null;
    return MouseRegion(
      cursor: dragging ? SystemMouseCursors.grabbing : MouseCursor.defer,
      child: IgnorePointer(ignoring: dragging, child: card),
    );
  }
}

class _FolderHeader extends StatelessWidget {
  const _FolderHeader({
    required this.name,
    required this.online,
    required this.total,
    required this.collapsed,
    required this.onToggle,
    this.onRename,
    this.onDelete,
  });
  final String name;
  final int online;
  final int total;
  final bool collapsed;
  final VoidCallback onToggle;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final count = Text(
      total == 0 ? l.folderEmpty : l.devicesCount(online, total),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: Pa.muted, fontSize: 12),
    );
    final title = Text(
      name,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
    );
    // Narrow: the count goes under the name instead of squeezing it.
    final stacked = layoutWidth(context) < 520;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(collapsed ? Icons.chevron_right_rounded : Icons.expand_more_rounded, color: Pa.muted, size: 20),
            const SizedBox(width: 4),
            Icon(Icons.folder_outlined, color: Pa.muted, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: stacked
                  ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, count])
                  : title,
            ),
            if (!stacked) count,
            if (onRename != null || onDelete != null)
              PopupMenuButton<String>(
                tooltip: l.folderActions,
                color: Pa.popover,
                icon: Icon(Icons.more_horiz_rounded, color: Pa.muted, size: 20),
                onSelected: (v) => v == 'rename' ? onRename?.call() : onDelete?.call(),
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'rename', child: Text(l.folderRename)),
                  PopupMenuItem(value: 'delete', child: Text(l.folderDelete)),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _DeviceRow extends StatelessWidget {
  const _DeviceRow({
    required this.state,
    required this.device,
    required this.folders,
    required this.folder,
    required this.onMove,
    this.ring,
    this.onRingDone,
  });
  final AppState state;
  final MeshDevice device;

  /// Set right after the device was dropped on a folder: its avatar sends
  /// one ring for each new value.
  final int? ring;
  final VoidCallback? onRingDone;

  /// This device's own folders (moving is offered), or null (the relay's,
  /// or none yet).
  final List<String>? folders;
  final String? folder;
  final ValueChanged<String?> onMove;

  Future<void> _connect(BuildContext context) async {
    final l = AppLocalizations.of(context);
    // By address: mesh names resolve only through the VPN's DNS, and RDP
    // must work with the VPN off too.
    final target = device.address.isNotEmpty ? device.address : device.dnsName;
    // The PC itself says who to sign in as and whether it accepts
    // connections; an older version does not answer.
    final info = device.address.isEmpty ? const PeerInfo.unknown() : await state.fetchPeer(device.address);
    // "Not ready" asks first and says what to do on that PC; the user may
    // go ahead anyway: the PC's own check may be wrong (another port,
    // Remote Desktop set up outside the app).
    if (info.known && !info.ready) {
      if (!context.mounted) return;
      final ok = await confirmAction(
        context,
        title: l.rdpNotReadyTitle(device.name),
        body: l.rdpNotReadyBody,
        confirm: l.rdpConnectAnyway,
      );
      if (!ok) return;
    }
    if (Platform.isWindows) {
      if (info.user.isNotEmpty) await _suggestRdpUser(target, info.user);
      await Process.start('mstsc.exe', ['/v:$target'], mode: ProcessStartMode.detached);
    } else if (Platform.isAndroid && context.mounted) {
      await _phoneRdpSheet(context, device.name, target, info.user);
    }
  }

  /// No Remote Desktop client to start here (macOS, iOS, Linux): the
  /// address, to paste into one.
  Future<void> _copyAddress(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: device.address));
    messenger.showSnackBar(SnackBar(content: Text(l.rdpAddressCopied)));
  }

  /// What to enter in the Windows sign-in prompt, once the PC was asked.
  Widget? _signInHint(AppLocalizations l) {
    final info = state.peers[device.address];
    if (info == null) return null;
    final (String text, bool bad) = switch (info) {
      PeerInfo(known: true, ready: false) => (l.rdpPeerNotReady, true),
      PeerInfo(user: final u, noPassword: true) when u.isNotEmpty => (l.rdpPeerNoPassword(u), true),
      PeerInfo(user: final u) when u.isNotEmpty => (l.rdpPeerSignIn(u), false),
      _ => (l.rdpPeerSignInUnknown, false),
    };
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Text(text, style: TextStyle(color: bad ? Pa.critical : Pa.text2, fontSize: 12, height: 1.3)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final path = state.paths[device.address];
    final checking = state.pathsChecking.contains(device.address);
    final os = device.os.toLowerCase();
    final phone = os.contains('android') || os.contains('ios');
    final canRdp = (Platform.isWindows || Platform.isAndroid) && device.isWindows;
    final pathPill = path == null ? null : _PathPill(path: path, text: _pathText(l, path));
    final avatar = Stack(
      clipBehavior: Clip.none,
      children: [
        if (ring != null)
          Positioned.fill(
            child: LandingRing(key: ValueKey('ring-${device.name}-$ring'), onDone: onRingDone),
          ),
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: Pa.raised, borderRadius: BorderRadius.circular(11)),
          child: Icon(phone ? Icons.smartphone_rounded : Icons.desktop_windows_outlined, color: Pa.text2, size: 20),
        ),
        PositionedDirectional(
          end: -2,
          bottom: -2,
          child: Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              color: device.online ? Pa.success : Pa.off,
              shape: BoxShape.circle,
              border: Border.all(color: Pa.well, width: 2),
            ),
          ),
        ),
      ],
    );
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          device.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        // Online first, in its own colour: the line may be cut at its end.
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: device.online ? l.deviceOnline : l.deviceOffline,
                style: TextStyle(color: device.online ? Pa.success : Pa.muted, fontWeight: FontWeight.w600),
              ),
              for (final part in [
                if (device.os.isNotEmpty) _osName(device.os),
                if (device.address.isNotEmpty) device.address,
              ])
                TextSpan(text: ' · $part'),
            ],
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: Pa.muted, fontSize: 12),
        ),
        ?_signInHint(l),
      ],
    );
    final asked = state.peersAsked.contains(device.address);
    final Widget? rdp = canRdp
        ? FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            onPressed: device.online && !asked ? () => _connect(context) : null,
            child: asked
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(l.connectRdp, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis),
          )
        : device.isWindows && device.address.isNotEmpty
        ? OutlinedButton.icon(
            key: const Key('device-copy-address'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onPressed: () => _copyAddress(context),
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: Text(l.copyAddress, maxLines: 1, overflow: TextOverflow.ellipsis),
          )
        : null;
    final tools = <Widget>[
      IconButton(
        tooltip: l.checkPath,
        onPressed: device.online && device.address.isNotEmpty && !checking
            ? () => state.checkPath(device.address)
            : null,
        icon: checking
            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.network_check_rounded, size: 20),
      ),
      if (folders != null)
        PopupMenuButton<String>(
          tooltip: l.moveToFolder,
          color: Pa.popover,
          icon: Icon(Icons.drive_file_move_outline, color: Pa.muted, size: 20),
          onSelected: (v) => onMove(v.isEmpty ? null : v),
          itemBuilder: (_) => [
            for (final f in folders!) PopupMenuItem(value: f, enabled: f != folder, child: Text(f)),
            PopupMenuItem(value: '', enabled: folder != null, child: Text(l.folderNone)),
          ],
        ),
    ];
    final decoration = BoxDecoration(
      color: Pa.well,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Pa.line),
    );
    return LayoutBuilder(
      builder: (context, c) => _layout(context, c.maxWidth, avatar, info, pathPill, rdp, tools, decoration),
    );
  }

  Widget _layout(
    BuildContext context,
    double width,
    Widget avatar,
    Widget info,
    Widget? pathPill,
    Widget? rdp,
    List<Widget> tools,
    BoxDecoration decoration,
  ) {
    // One line needs room for the name next to the path, the button and the
    // tools; by the row's own width (the sidebar and a large font both take
    // from it), not the window's.
    final room = layoutWidth(context, width);
    if (room >= 440 && room < 660) {
      // In between (a small window, a tablet): the path goes under the
      // name, the button keeps its own size at the right.
      return Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
        decoration: decoration,
        child: Row(
          children: [
            avatar,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  info,
                  if (pathPill != null) Padding(padding: const EdgeInsets.only(top: 6), child: pathPill),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ?rdp,
            ...tools,
          ],
        ),
      );
    }
    final narrow = room < 440;
    if (narrow) {
      // Phones: the device on top, its actions under it, so the name keeps
      // the whole width.
      // Under the name, not the avatar; with a large font the actions take
      // the whole width.
      final indent = textScaleOf(context) > 1.2 ? 0.0 : 50.0;
      return Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 6),
        decoration: decoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [avatar, const SizedBox(width: 12), Expanded(child: info)],
            ),
            if (pathPill != null)
              Padding(
                padding: EdgeInsetsDirectional.only(top: 8, start: indent, end: 8),
                child: Align(alignment: AlignmentDirectional.centerStart, child: pathPill),
              ),
            const SizedBox(height: 6),
            Row(
              children: [
                SizedBox(width: indent),
                if (rdp != null) Expanded(child: rdp) else const Spacer(),
                ...tools,
              ],
            ),
          ],
        ),
      );
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
      decoration: decoration,
      child: Row(
        children: [
          avatar,
          const SizedBox(width: 12),
          Expanded(child: info),
          if (pathPill != null) ...[
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 220 * textScaleOf(context)),
              child: pathPill,
            ),
            const SizedBox(width: 8),
          ],
          ?rdp,
          ...tools,
        ],
      ),
    );
  }
}

/// The OS as people write it: "Windows", "iOS", not "windows".
String _osName(String os) => switch (os.toLowerCase()) {
  'windows' => 'Windows',
  'android' => 'Android',
  'ios' => 'iOS',
  'macos' || 'darwin' => 'macOS',
  'linux' => 'Linux',
  'freebsd' => 'FreeBSD',
  '' => '',
  final o => o[0].toUpperCase() + o.substring(1),
};

/// The measured path as a pill that may take two lines; a failure keeps its
/// technical reason in the tooltip.
class _PathPill extends StatelessWidget {
  const _PathPill({required this.path, required this.text});
  final PathInfo path;
  final String text;

  @override
  Widget build(BuildContext context) {
    final failed = path.error.isNotEmpty;
    final fg = failed ? Pa.critical : (path.direct ? Pa.success : Pa.info);
    final bg = failed ? Pa.criticalSurface : (path.direct ? Pa.successSurface : Pa.infoSurface);
    final pill = Container(
      key: const Key('path-pill'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: fg, fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
    );
    return failed ? Tooltip(message: path.error, child: pill) : pill;
  }
}

// Asks the panel for a one-time connection key and shows the server
/// address and the key, large enough to read off the screen and type on the
/// new device, each with its own copy button, and the link with both.
Future<void> showAddDeviceDialog(BuildContext context, AppState state) async {
  final l = AppLocalizations.of(context);
  final code = await state.issueCode();
  if (!context.mounted) return;
  await showPaDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: Pa.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Pa.radiusCard)),
      title: Text(l.addDeviceTitle),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (code == null)
              Text(errorText(l, state.errorCode, state.actionError), style: TextStyle(color: Pa.critical))
            else ...[
              Text(l.addDeviceBody, style: TextStyle(color: Pa.text2)),
              const SizedBox(height: 18),
              _NewDeviceKey(share: newDeviceShare(code, state.enrollment.panelBase), expiresAt: code.expiresAt),
            ],
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.close))],
    ),
  );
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
          child: Text(formatTime(context, widget.expiresAt), style: TextStyle(color: Pa.muted)),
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

/// Phones: Windows App needs the PC added by address once; say how, copy
/// the address and open the app.
/// Pre-fills the account in Windows' own sign-in prompt for [target] (the
/// Remote Desktop client reads this hint), unless the user already signed
/// in to it as someone: their choice stays. The password is never ours to
/// handle: Windows asks for it and can remember it.
Future<void> _suggestRdpUser(String target, String user) async {
  final key = 'HKCU\\Software\\Microsoft\\Terminal Server Client\\Servers\\$target';
  try {
    final has = await Process.run('reg', ['query', key, '/v', 'UsernameHint']);
    if (has.exitCode == 0) return;
    await Process.run('reg', ['add', key, '/v', 'UsernameHint', '/t', 'REG_SZ', '/d', user, '/f']);
  } on ProcessException {
    // No hint then: the prompt opens empty, as before.
  }
}

Future<void> _phoneRdpSheet(BuildContext context, String name, String address, String user) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  await showModalBottomSheet<void>(
    context: context,
    // A tap above the sheet does nothing (brand rule dlg-outside); Back and
    // a drag down close it: it holds nothing typed.
    isDismissible: false,
    backgroundColor: Pa.card,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Pa.radiusCard))),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 4, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.rdpPhoneTitle(name), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: Pa.well, borderRadius: BorderRadius.circular(Pa.radiusControl)),
              child: SelectableText(
                address,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Pa.text, letterSpacing: 0.5),
              ),
            ),
            const SizedBox(height: 12),
            // The sign-in line below says what to type (and that a PIN will
            // not do): the steps leave it out then.
            Text(user.isEmpty ? l.rdpPhoneSteps : l.rdpPhoneStepsShort, style: TextStyle(color: Pa.text2, fontSize: 14, height: 1.4)),
            if (user.isNotEmpty) ...[
              const SizedBox(height: 8),
              SelectableText(l.rdpPeerSignIn(user), style: TextStyle(color: Pa.text, fontSize: 14, height: 1.4)),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () async {
                Navigator.of(context).pop();
                // False: Windows App is not installed (or did not open).
                if (!await AndroidBridge.openRdp(address)) {
                  messenger.showSnackBar(SnackBar(content: Text(l.rdpPhoneInstall)));
                }
              },
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: Text(l.rdpPhoneOpen),
            ),
          ],
        ),
      ),
    ),
  );
}

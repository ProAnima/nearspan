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
    final online = devices.where((d) => d.online).length;

    return ListView(
      padding: pagePadding(context),
      children: [
        PageHeader(
          title: l.navDevices,
          subtitle: devices.isEmpty
              ? l.devicesSubtitle
              : '${l.devicesSubtitle} · ${l.devicesCount(online, devices.length)}',
          // A code adds a device to the relay's network only.
          trailing: state.enrollment.deviceId.isEmpty || state.enrollment.revoked || state.mesh.network != 'relay'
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
        else if ((state.status?.network ?? state.mesh.network) == 'none')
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
        else if (state.mesh.state == 'stopped' || devices.isEmpty)
          PaCard(
            child: Text(l.meshStopped, style: TextStyle(color: Pa.text2)),
          )
        else
          _DeviceList(state: state, peers: peers),
      ],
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
  String? _message;

  AppState get state => widget.state;

  Future<void> _setup() async {
    final l = AppLocalizations.of(context);
    final ok = await state.setupRdp();
    if (!mounted) return;
    setState(
      () => _message = state.actionError != null
          ? errorText(l, state.errorCode, state.actionError)
          : (ok ? l.rdpDone : null),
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
    final failed = state.errorCode == 'needs_admin' || (_message != null && state.actionError != null);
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
          Text(l.allowRdp, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
            unsupported ? l.rdpUnsupported(rdp.edition) : (rdp.allowed ? l.rdpOn : l.rdpSetupBody),
            style: TextStyle(color: unsupported ? Pa.warning : (rdp.allowed ? Pa.success : Pa.text2), fontSize: 14),
          ),
          if (rdp.userNoPassword) ...[
            const SizedBox(height: 6),
            Text(l.rdpNoPassword, style: TextStyle(color: Pa.critical, fontSize: 14)),
          ],
          if (!unsupported) ...[
            const SizedBox(height: 16),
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
                              ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                              size: 18,
                              color: ok ? Pa.success : Pa.muted,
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
                    label: Text(rdp.allowed ? l.rdpRepair : l.rdpSetup),
                  ),
                if (rdp.allowed)
                  TextButton(
                    onPressed: state.busy ? null : state.disableRdp,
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
                  ),
                  onPressed: state.busy ? null : state.closeBuiltinRdp,
                  child: Text(l.rdpCloseBuiltin),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _pathText(AppLocalizations l, PathInfo p) {
  if (p.error.isNotEmpty) return l.pathFailed(p.error);
  if (p.direct) return l.pathDirectMs(p.latencyMs);
  final relay = p.relay.replaceFirst('derp:', '').replaceFirst('peer:', '');
  return l.pathRelayMs(relay.isEmpty ? '?' : relay, p.latencyMs);
}

/// The private network's devices as a list: by folder (the relay's or this
/// device's own), each folder folding away, a search over names and
/// addresses, and the devices in no folder at the end.
class _DeviceList extends StatefulWidget {
  const _DeviceList({required this.state, required this.peers});
  final AppState state;
  final List<MeshDevice> peers;

  @override
  State<_DeviceList> createState() => _DeviceListState();
}

class _DeviceListState extends State<_DeviceList> {
  final _collapsed = <String>{};
  String _query = '';

  AppState get state => widget.state;
  bool get _local => state.mesh.folderSource != 'relay';

  Future<String?> _askName(String title, [String initial = '']) async {
    final l = AppLocalizations.of(context);
    final c = TextEditingController(text: initial);
    final name = await showPaDialog<String>(
      context: context,
      builder: (context) => UnsavedGuard(
        dirty: () => c.text != initial,
        child: AlertDialog(
          backgroundColor: Pa.card,
          title: Text(title),
          content: TextField(
            controller: c,
            autofocus: true,
            maxLength: 64,
            decoration: InputDecoration(labelText: l.folderName),
            onSubmitted: (v) => Navigator.of(context).pop(v),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.back)),
            FilledButton(onPressed: () => Navigator.of(context).pop(c.text), child: Text(l.save)),
          ],
        ),
      ),
    );
    // After the closing animation, which still shows the field.
    Future<void>.delayed(const Duration(seconds: 1), c.dispose);
    return name;
  }

  List<DeviceFolder> get _ownFolders => [for (final f in state.settings.folders) DeviceFolder(f.name, [...f.devices])];

  Future<void> _newFolder() async {
    final name = (await _askName(AppLocalizations.of(context).folderNew))?.trim() ?? '';
    if (name.isEmpty) return;
    final folders = _ownFolders;
    if (folders.any((f) => f.name == name)) return;
    await state.saveFolders([...folders, DeviceFolder(name)]);
  }

  Future<void> _rename(DeviceFolder f) async {
    final name = (await _askName(AppLocalizations.of(context).folderRename, f.name))?.trim() ?? '';
    if (name.isEmpty || name == f.name) return;
    await state.saveFolders([for (final x in _ownFolders) x.name == f.name ? DeviceFolder(name, x.devices) : x]);
  }

  Future<void> _delete(DeviceFolder f) =>
      state.saveFolders([for (final x in _ownFolders) if (x.name != f.name) x]);

  Future<void> _move(MeshDevice d, String? folder) => state.saveFolders([
    for (final x in _ownFolders)
      DeviceFolder(x.name, [
        for (final n in x.devices) if (n != d.name) n,
        if (x.name == folder) d.name,
      ]),
  ]);

  bool _matches(MeshDevice d) {
    final q = _query.trim().toLowerCase();
    return q.isEmpty || d.name.toLowerCase().contains(q) || d.address.contains(q) || d.os.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final mesh = state.mesh;
    final folders = mesh.folders;
    final shown = [for (final d in widget.peers) if (_matches(d)) d];
    final byName = {for (final d in shown) d.name: d};
    final placed = <String>{};
    final groups = <(DeviceFolder?, List<MeshDevice>)>[];
    for (final f in folders) {
      final members = [for (final n in f.devices) if (byName[n] != null && placed.add(n)) byName[n]!];
      groups.add((f, members));
    }
    final rest = [for (final d in shown) if (!placed.contains(d.name)) d];
    if (rest.isNotEmpty || folders.isEmpty) groups.add((null, rest));

    return PaCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 320,
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    hintText: l.devicesSearch,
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
          const SizedBox(height: 8),
          for (final (folder, members) in groups) ...[
            if (folder != null || folders.isNotEmpty)
            _FolderHeader(
              name: folder?.name ?? l.folderNone,
              online: members.where((d) => d.online).length,
              total: members.length,
              collapsed: _collapsed.contains(folder?.name ?? ''),
              onToggle: () => setState(() {
                final key = folder?.name ?? '';
                if (!_collapsed.remove(key)) _collapsed.add(key);
              }),
              onRename: _local && folder != null ? () => _rename(folder) : null,
              onDelete: _local && folder != null ? () => _delete(folder) : null,
            ),
            if (!_collapsed.contains(folder?.name ?? ''))
              for (final d in members)
                _DeviceRow(
                  state: state,
                  device: d,
                  folders: _local ? [for (final f in folders) f.name] : null,
                  folder: folder?.name,
                  onMove: (to) => _move(d, to),
                ),
          ],
        ],
      ),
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
      l.devicesCount(online, total),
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
                tooltip: name,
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
  });
  final AppState state;
  final MeshDevice device;

  /// This device's own folders (moving is offered), or null (the relay's).
  final List<String>? folders;
  final String? folder;
  final ValueChanged<String?> onMove;

  Future<void> _connect(BuildContext context) async {
    // By address: mesh names resolve only through the VPN's DNS, and RDP
    // must work with the VPN off too.
    final target = device.address.isNotEmpty ? device.address : device.dnsName;
    // The PC itself says who to sign in as and whether it accepts
    // connections (the row shows it); an older version does not answer.
    final before = state.peers[device.address];
    final info = device.address.isEmpty ? const PeerInfo.unknown() : await state.fetchPeer(device.address);
    // "Not ready" stops the first press (the row says why); a second press
    // goes ahead anyway: the PC's own check may be wrong (another port,
    // Remote Desktop set up outside the app).
    final insisted = before != null && before.known && !before.ready;
    if (info.known && !info.ready && !insisted) return;
    if (Platform.isWindows) {
      if (info.user.isNotEmpty) await _suggestRdpUser(target, info.user);
      await Process.start('mstsc.exe', ['/v:$target'], mode: ProcessStartMode.detached);
    } else if (Platform.isAndroid && context.mounted) {
      await _phoneRdpSheet(context, device.name, target, info.user);
    }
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
      child: Text(text, maxLines: 3, style: TextStyle(color: bad ? Pa.critical : Pa.text2, fontSize: 12, height: 1.3)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final path = state.paths[device.address];
    final os = device.os.toLowerCase();
    final phone = os.contains('android') || os.contains('ios');
    final canRdp = (Platform.isWindows || Platform.isAndroid) && device.isWindows;
    final pathPill = path == null
        ? null
        : Pill(
            _pathText(l, path),
            fg: path.error.isNotEmpty ? Pa.critical : (path.direct ? Pa.success : Pa.info),
            bg: path.error.isNotEmpty ? Pa.criticalSurface : (path.direct ? Pa.successSurface : Pa.infoSurface),
          );
    final avatar = Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: Pa.raised, borderRadius: BorderRadius.circular(11)),
          child: Icon(phone ? Icons.smartphone_rounded : Icons.desktop_windows_outlined, color: Pa.text2, size: 20),
        ),
        Positioned(
          right: -2,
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
        Text(device.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        Text(
          [
            if (device.os.isNotEmpty) device.os,
            if (device.address.isNotEmpty) device.address,
            device.online ? l.deviceOnline : l.deviceOffline,
          ].join(' · '),
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: Pa.muted, fontSize: 12),
        ),
        ?_signInHint(l),
      ],
    );
    final rdp = canRdp
        ? FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 14)),
            onPressed: device.online && !state.peersAsked.contains(device.address) ? () => _connect(context) : null,
            child: state.peersAsked.contains(device.address)
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : FittedBox(fit: BoxFit.scaleDown, child: Text(l.connectRdp, maxLines: 1)),
          )
        : null;
    final tools = <Widget>[
      IconButton(
        tooltip: l.checkPath,
        onPressed: device.online && device.address.isNotEmpty ? () => state.checkPath(device.address) : null,
        icon: const Icon(Icons.network_check_rounded, size: 20),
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
      return Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 6),
        decoration: decoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [avatar, const SizedBox(width: 12), Expanded(child: info)]),
            if (pathPill != null) Padding(padding: const EdgeInsetsDirectional.only(top: 8, start: 50), child: Align(alignment: AlignmentDirectional.centerStart, child: pathPill)),
            const SizedBox(height: 6),
            Row(
              children: [
                const SizedBox(width: 50),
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
              constraints: BoxConstraints(maxWidth: 200 * textScaleOf(context)),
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

/// Asks the panel for a one-time connection key and shows the server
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
            Text(l.rdpPhoneSteps, style: TextStyle(color: Pa.text2, fontSize: 14, height: 1.4)),
            if (user.isNotEmpty) ...[
              const SizedBox(height: 8),
              SelectableText(l.rdpPeerSignIn(user), style: TextStyle(color: Pa.text, fontSize: 14, height: 1.4)),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () async {
                Navigator.of(context).pop();
                await AndroidBridge.openRdp(address);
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

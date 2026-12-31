import 'dart:io';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/android_bridge.dart';
import '../core/app_state.dart';
import '../core/device_view.dart';
import '../core/locale_controller.dart';
import '../core/models.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'devices_screen.dart' show showAddDeviceDialog;
import 'dialogs.dart';
import 'folder_drag.dart';
import 'network_setup.dart' show confirmAction;

/// The devices selected in the list, and what can be done to all of them at
/// once. The list fills [actions] while it is shown; the bar at the bottom
/// of the page ([DeviceBulkBar]) calls them.
class DeviceSelection extends ChangeNotifier {
  final _names = <String>{};
  var _disposed = false;

  Set<String> get names => Set.unmodifiable(_names);
  bool get active => _names.isNotEmpty;
  int get length => _names.length;
  bool contains(String name) => _names.contains(name);

  /// Set by the list while it is on the page.
  DeviceBulkActions? actions;

  void toggle(String name) {
    if (!_names.remove(name)) _names.add(name);
    notifyListeners();
  }

  void addAll(Iterable<String> names) {
    final before = _names.length;
    _names.addAll(names);
    if (_names.length != before) notifyListeners();
  }

  void clear() {
    if (_disposed || _names.isEmpty) return;
    _names.clear();
    notifyListeners();
  }

  /// Forgets the devices that left the network.
  void retain(Set<String> present) {
    final before = _names.length;
    _names.removeWhere((n) => !present.contains(n));
    if (_names.length != before) WidgetsBinding.instance.addPostFrameCallback((_) => _changed());
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// What the selection bar asks of the list.
abstract interface class DeviceBulkActions {
  /// Devices move between own folders only.
  bool get canMove;
  bool get allFavorite;
  bool get allSelected;
  Future<void> moveSelected();
  Future<void> groupSelected();
  Future<void> favoriteSelected();
  void selectAll();
}

/// The private network's devices: Favourites, then the folders (the relay's
/// or this device's own, whichever the person chose), then the devices in no
/// folder. Search over names, own names, notes, addresses and groups;
/// filters by online state, system and group; three orders; several devices
/// at once by Ctrl and Shift, a long press or the check box; folders that
/// stay folded.
class DeviceManager extends StatefulWidget {
  const DeviceManager({
    super.key,
    required this.state,
    required this.locale,
    required this.peers,
    required this.canAdd,
    required this.selection,
  });
  final AppState state;
  final LocaleController locale;
  final List<MeshDevice> peers;

  /// A device can be added from here (the relay's network, by code).
  final bool canAdd;
  final DeviceSelection selection;

  @override
  State<DeviceManager> createState() => _DeviceManagerState();
}

class _DeviceManagerState extends State<DeviceManager> implements DeviceBulkActions {
  final _search = TextEditingController();
  final _searchFocus = FocusNode(debugLabel: 'devices-search');
  String _query = '';

  /// The OS and group chips that are on; not kept between starts (the
  /// online filter and the order are).
  final _systems = <String>{};
  final _groups = <String>{};

  /// Where a Shift click selects from.
  String? _anchor;

  AppState get state => widget.state;
  LocaleController get locale => widget.locale;
  DeviceSelection get selection => widget.selection;
  bool get _local => state.mesh.folderSource != 'relay';
  String get _mode => _local ? 'local' : 'relay';
  Map<String, DeviceMark> get _marks => state.settings.deviceMarks;
  List<String> get _allGroups => state.settings.deviceGroups;
  DeviceMark _mark(String name) => _marks[name] ?? DeviceMark.none;
  String _title(MeshDevice d) => deviceTitle(d, _mark(d.name));

  /// The devices the list shows now, top to bottom, each once.
  List<MeshDevice> _visible = const [];

  @override
  void initState() {
    super.initState();
    _drag.addListener(_dragged);
    selection.actions = this;
    selection.addListener(_selectionChanged);
    // Ctrl+A means the text while the search has the cursor.
    _searchFocus.addListener(_selectionChanged);
    HardwareKeyboard.instance.addHandler(_find);
  }

  /// Ctrl+F goes to the search from anywhere on the page, also right after
  /// it opened, with the focus still in the navigation.
  bool _find(KeyEvent e) {
    final keys = HardwareKeyboard.instance;
    if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.keyF) return false;
    if (!(keys.isControlPressed || keys.isMetaPressed) || keys.isAltPressed || keys.isShiftPressed) return false;
    if (!mounted || ModalRoute.of(context)?.isCurrent == false) return false;
    _searchFocus.requestFocus();
    return true;
  }

  /// Escape clears the search it is pressed in, then the selection.
  void _escape() {
    if (_searchFocus.hasFocus && _search.text.isNotEmpty) {
      _search.clear();
      setState(() => _query = '');
      return;
    }
    selection.clear();
  }

  @override
  void didUpdateWidget(DeviceManager old) {
    super.didUpdateWidget(old);
    if (old.selection != selection) {
      old.selection.removeListener(_selectionChanged);
      if (old.selection.actions == this) old.selection.actions = null;
      selection
        ..actions = this
        ..addListener(_selectionChanged);
    }
    selection.retain({for (final d in widget.peers) d.name});
  }

  @override
  void dispose() {
    selection.removeListener(_selectionChanged);
    if (selection.actions == this) selection.actions = null;
    // The list leaves the page (the network stopped): nothing stays selected.
    final s = selection;
    WidgetsBinding.instance.addPostFrameCallback((_) => s.clear());
    HardwareKeyboard.instance.removeHandler(_find);
    _search.dispose();
    _searchFocus.dispose();
    _drag.dispose();
    super.dispose();
  }

  void _selectionChanged() {
    if (mounted) setState(() {});
  }

  // Folders ------------------------------------------------------------------

  List<DeviceFolder> get _ownFolders => [
    for (final f in state.settings.folders) DeviceFolder(f.name, [...f.devices]),
  ];

  /// The own folder a device is in, as the list shows it.
  String? _folderOf(String name) => state.mesh.folders.where((f) => f.devices.contains(name)).firstOrNull?.name;

  Future<void> _newFolder() async {
    final l = AppLocalizations.of(context);
    await askName(
      context,
      title: l.folderNew,
      label: l.folderName,
      taken: {for (final f in _ownFolders) f.name},
      exists: l.folderExists,
      confirm: l.folderCreate,
      save: (name) => attempt(l, state, () => state.saveFolders([..._ownFolders, DeviceFolder(name)])),
    );
  }

  Future<void> _renameFolder(DeviceFolder f) async {
    final l = AppLocalizations.of(context);
    final name = await askName(
      context,
      title: l.folderRename,
      label: l.folderName,
      taken: {for (final x in _ownFolders) x.name}..remove(f.name),
      exists: l.folderExists,
      confirm: l.save,
      initial: f.name,
      save: (name) => attempt(
        l,
        state,
        () => state.saveFolders([for (final x in _ownFolders) x.name == f.name ? DeviceFolder(name, x.devices) : x]),
      ),
    );
    if (name == null || name == f.name) return;
    // Folding is kept by name: it follows the folder.
    if (_collapsed.contains('folder:${f.name}')) {
      await locale.setDeviceSectionCollapsed(_mode, 'folder:${f.name}', false);
      await locale.setDeviceSectionCollapsed(_mode, 'folder:$name', true);
      if (mounted) setState(() {});
    }
  }

  /// Deletes at once and offers to bring the folder back.
  Future<void> _deleteFolder(DeviceFolder f) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    var at = -1;
    var gone = f;
    final error = await attempt(l, state, () {
      final before = _ownFolders;
      at = before.indexWhere((x) => x.name == f.name);
      if (at >= 0) gone = before.removeAt(at);
      return state.saveFolders(before);
    });
    if (error != null) {
      showNote(messenger, error, failed: true);
      return;
    }
    if (at < 0) return;
    showNote(
      messenger,
      l.folderDeleted,
      action: SnackBarAction(label: l.undo, onPressed: () => _restoreFolder(messenger, l, gone, at)),
    );
  }

  /// Undo: the deleted folder comes back to its place, among the folders as
  /// they are now; a device put elsewhere since then stays there.
  Future<void> _restoreFolder(ScaffoldMessengerState messenger, AppLocalizations l, DeviceFolder f, int at) async {
    final error = await attempt(l, state, () {
      final folders = _ownFolders;
      if (!folders.any((x) => x.name == f.name)) {
        final placed = {for (final x in folders) ...x.devices};
        folders.insert(
          at.clamp(0, folders.length),
          DeviceFolder(f.name, [
            for (final d in f.devices)
              if (!placed.contains(d)) d,
          ]),
        );
      }
      return state.saveFolders(folders, show: false);
    });
    if (error != null) showNote(messenger, error, failed: true);
  }

  /// A device dragged onto a folder; the list follows it to show "No
  /// folder" while one is dragged.
  final _drag = FolderDrag();
  String? _dragging;

  /// The devices that were just moved, and how many moves there were: each
  /// of their rows sends one ring per move, until the ring is over.
  Set<String> _landed = const {};
  var _drops = 0;

  /// Devices moved into folder [to] (null: "No folder"), by a drop or a menu;
  /// a failure is said at the bottom of the screen.
  Future<void> _moveTo(List<String> names, String? to) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await _move(AppLocalizations.of(context), messenger, names, to);
    if (error != null) showNote(messenger, error, failed: true);
  }

  /// Moves [names] into folder [to], made for them when there is no such
  /// folder and [create]; returns why it failed, or null. The snackbar says
  /// where they went and can take them back, also from another section.
  Future<String?> _move(
    AppLocalizations l,
    ScaffoldMessengerState messenger,
    List<String> names,
    String? to, {
    bool create = false,
    bool undoing = false,
  }) async {
    if (names.isEmpty) return null;
    String? from;
    var before = const <DeviceFolder>[], after = const <DeviceFolder>[];
    final error = await attempt(l, state, () {
      from = names.length == 1 ? _folderOf(names.first) : null;
      before = _ownFolders;
      if (create && to != null && !before.any((f) => f.name == to)) before.add(DeviceFolder(to));
      after = moveDevices(before, names, to);
      return state.saveFolders(after, show: !undoing);
    });
    if (error != null) return error;
    if (mounted) {
      setState(() {
        _landed = names.toSet();
        _drops++;
      });
    }
    final one = widget.peers.where((p) => p.name == names.first).firstOrNull;
    final title = one == null ? names.first : _title(one);
    final text = names.length == 1
        ? (to == null ? l.deviceMovedOut(title) : l.deviceMovedTo(title, to))
        : (to == null ? l.devicesMovedOut(names.length) : l.devicesMovedTo(names.length, to));
    showNote(
      messenger,
      text,
      action: undoing
          ? null
          : SnackBarAction(
              label: l.undo,
              onPressed: () async {
                final error = names.length == 1
                    ? await _undoOne(l, messenger, names.first, from, to)
                    : await _undoMany(l, before, after);
                if (error != null) showNote(messenger, error, failed: true);
              },
            ),
    );
    return null;
  }

  /// Back where the device was, only if nothing moved it since and its old
  /// folder is still there.
  Future<String?> _undoOne(
    AppLocalizations l,
    ScaffoldMessengerState messenger,
    String name,
    String? from,
    String? to,
  ) async {
    final folders = _ownFolders;
    final now = folders.where((f) => f.devices.contains(name)).firstOrNull?.name;
    if (now != to || (from != null && !folders.any((f) => f.name == from))) return null;
    return _move(l, messenger, [name], from, undoing: true);
  }

  /// The folders as they were, only if nothing changed them since.
  Future<String?> _undoMany(AppLocalizations l, List<DeviceFolder> before, List<DeviceFolder> after) {
    String key(List<DeviceFolder> f) => [for (final x in f) '${x.name}:${x.devices.join(',')}'].join('|');
    return attempt(l, state, () async {
      if (key(_ownFolders) == key(after)) await state.saveFolders(before, show: false);
    });
  }

  void _ringDone(String name) {
    if (mounted && _landed.contains(name)) setState(() => _landed = {..._landed}..remove(name));
  }

  void _dragged() {
    final name = _drag.device?.name;
    if (_dragging != name) setState(() => _dragging = name);
  }

  /// What a drag of [d] carries: the whole selection when [d] is in it.
  List<String> _carried(MeshDevice d) {
    if (!selection.contains(d.name) || selection.length < 2) return [d.name];
    return [
      for (final v in _visible)
        if (selection.contains(v.name)) v.name,
    ];
  }

  // Marks --------------------------------------------------------------------

  /// Saves what [change] makes of the marks as they are once the save
  /// before this one is done: two stars pressed in a row are both kept.
  Future<void> _saveMarks(Map<String, DeviceMark> Function() change) =>
      reported(context, state, () => state.saveDeviceMarks(change(), _allGroups));

  Future<void> _setFavorite(Iterable<String> names, bool on) =>
      _saveMarks(() => {..._marks, for (final n in names) n: _mark(n).copyWith(favorite: on)});

  Future<void> _editMark(MeshDevice d) async {
    final l = AppLocalizations.of(context);
    await showDeviceMarkDialog(
      context,
      device: d,
      mark: _mark(d.name),
      save: (label, note) => attempt(
        l,
        state,
        () => state.saveDeviceMarks({
          ..._marks,
          d.name: _mark(d.name).copyWith(label: label, note: note),
        }, _allGroups),
      ),
    );
  }

  Future<void> _editGroups(List<String> names) async {
    final l = AppLocalizations.of(context);
    await showDeviceGroupsDialog(
      context,
      count: names.length,
      groups: _allGroups,
      initial: {
        for (final g in _allGroups)
          g: names.every((n) => _mark(n).groups.contains(g))
              ? true
              : (names.any((n) => _mark(n).groups.contains(g)) ? null : false),
      },
      save: (change, groups) => attempt(
        l,
        state,
        () => state.saveDeviceMarks(setGroups(_marks, names, change), groups),
      ),
    );
  }

  Future<void> _manageGroups() async {
    await showPaDialog<void>(
      context: context,
      builder: (context) => _ManageGroups(state: state),
    );
    // A group that went may still be a chip that is on.
    if (mounted) setState(() => _groups.retainAll(_allGroups));
  }

  // Selection ----------------------------------------------------------------

  void _tapRow(MeshDevice d) {
    final keys = HardwareKeyboard.instance;
    if (keys.isShiftPressed && _anchor != null) {
      final names = [for (final v in _visible) v.name];
      final a = names.indexOf(_anchor!);
      final b = names.indexOf(d.name);
      if (a >= 0 && b >= 0) {
        selection.addAll(names.sublist(a < b ? a : b, (a < b ? b : a) + 1));
        return;
      }
    }
    if (keys.isControlPressed || keys.isMetaPressed || selection.active) {
      _anchor = d.name;
      selection.toggle(d.name);
    }
  }

  void _toggle(MeshDevice d) {
    _anchor = d.name;
    selection.toggle(d.name);
  }

  void _hold(MeshDevice d) {
    _anchor = d.name;
    if (!selection.contains(d.name)) selection.toggle(d.name);
  }

  List<String> get _selected => [
    for (final v in widget.peers)
      if (selection.contains(v.name)) v.name,
  ];

  @override
  bool get canMove => _local;

  @override
  bool get allFavorite => _selected.every((n) => _mark(n).favorite);

  @override
  bool get allSelected => _visible.isNotEmpty && _visible.every((d) => selection.contains(d.name));

  @override
  void selectAll() => selection.addAll([for (final d in _visible) d.name]);

  @override
  Future<void> favoriteSelected() => _setFavorite(_selected, !allFavorite);

  @override
  Future<void> groupSelected() => _editGroups(_selected);

  @override
  Future<void> moveSelected() async {
    final names = _selected;
    final folders = {for (final n in names) _folderOf(n)};
    await _pickFolder(names, folders.length == 1 ? folders.first : '', picked: selection.clear);
  }

  /// Asks where to move [names], an own folder, "No folder" or a new folder,
  /// and moves them. [current] is the folder they are all in ('' when they
  /// are in different ones); [picked] is called once the answer is final.
  Future<void> _pickFolder(List<String> names, String? current, {VoidCallback? picked}) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final to = await showPaDialog<String>(
      context: context,
      builder: (context) =>
          _FolderPicker(count: names.length, folders: [for (final f in _ownFolders) f.name], current: current),
    );
    if (to == null || !mounted) return;
    if (to != _FolderPicker.create) {
      picked?.call();
      await _moveTo(names, to == _FolderPicker.none ? null : to);
      return;
    }
    final name = await askName(
      context,
      title: l.folderNew,
      label: l.folderName,
      taken: {for (final f in _ownFolders) f.name},
      exists: l.folderExists,
      confirm: l.folderCreate,
      save: (name) => _move(l, messenger, names, name, create: true),
    );
    if (name != null && mounted) picked?.call();
  }

  Future<void> _rowAction(MeshDevice d, DeviceAction action) async {
    switch (action) {
      case DeviceAction.edit:
        await _editMark(d);
      case DeviceAction.groups:
        await _editGroups(selection.contains(d.name) && selection.length > 1 ? _selected : [d.name]);
      case DeviceAction.favorite:
        await _setFavorite([d.name], !_mark(d.name).favorite);
      case DeviceAction.move:
        await _pickFolder([d.name], _folderOf(d.name));
      case DeviceAction.select:
        _toggle(d);
    }
  }

  // Filters ------------------------------------------------------------------

  Set<String> get _collapsed => locale.devicesCollapsed[_mode] ?? const {};

  DeviceFilter get _filter =>
      DeviceFilter(query: _query, onlineOnly: locale.devicesOnlineOnly, systems: _systems, groups: _groups);

  void _resetFilters() {
    _search.clear();
    _query = '';
    _clearChips();
  }

  /// The chips off; what is typed in the search stays.
  void _clearChips() {
    _systems.clear();
    _groups.clear();
    locale.setDevicesOnlineOnly(false);
    setState(() {});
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
    if (widget.peers.isEmpty) {
      _visible = const [];
      return _empty(l);
    }
    final mesh = state.mesh;
    final folders = mesh.folders;
    final filter = _filter;
    final sections = deviceSections(
      peers: widget.peers,
      folders: folders,
      marks: _marks,
      filter: filter,
      sort: locale.devicesSort,
    );
    final hasFavorites = sections.any((s) => s.kind == DeviceSectionKind.favorites);
    // Devices drag onto the device's own folders only: the relay's are not
    // changed here.
    final canDrag = _local && folders.isNotEmpty;
    if (canDrag && _dragging != null && !sections.any((s) => s.kind == DeviceSectionKind.none)) {
      // Every device is in a folder: "No folder" shows up while one is
      // dragged, as the place to take it out of its folder, right under
      // the folder it comes from, so it is near and nothing above moves.
      final from = sections.indexWhere((s) => s.folder != null && s.folder!.devices.contains(_dragging));
      sections.insert(from < 0 ? sections.length : from + 1, const DeviceSection(DeviceSectionKind.none, []));
    }
    final collapsed = _collapsed;
    // What a search finds is shown, also inside a folded folder.
    final searching = _query.trim().isNotEmpty;
    final seen = <String>{};
    _visible = [
      for (final s in sections)
        if (searching || !collapsed.contains(s.key))
          for (final d in s.devices)
            if (seen.add(d.name)) d,
    ];
    final shown = {for (final s in sections) ...s.devices.map((d) => d.name)};
    final hidden = hiddenByFilters(widget.peers, _marks, filter);
    final selecting = selection.active;

    Widget section(DeviceSection s) {
      final folder = s.folder;
      final folded = !searching && collapsed.contains(s.key);
      final members = s.devices;
      final ownFolder = _local && folder != null;
      // A search opens every folder: there is nothing to fold then.
      final toggle = searching ? null : () => _fold(s.key, !folded);
      final header = switch (s.kind) {
        DeviceSectionKind.favorites => _SectionHeader(
          key: const Key('section-favorites'),
          icon: Icons.star_rounded,
          iconColor: Pa.accent,
          name: l.devicesFavorites,
          online: members.where((d) => d.online).length,
          total: members.length,
          collapsed: folded,
          onToggle: toggle,
        ),
        DeviceSectionKind.folder => _SectionHeader(
          icon: Icons.folder_outlined,
          name: folder!.name,
          online: members.where((d) => d.online).length,
          total: members.length,
          collapsed: folded,
          onToggle: toggle,
          onRename: ownFolder ? () => _renameFolder(folder) : null,
          onDelete: ownFolder ? () => _deleteFolder(folder) : null,
        ),
        DeviceSectionKind.none =>
          folders.isEmpty && !hasFavorites
              ? null
              : _SectionHeader(
                  icon: folders.isEmpty ? Icons.devices_rounded : Icons.folder_off_outlined,
                  name: folders.isEmpty ? l.devicesAll : l.folderNone,
                  online: members.where((d) => d.online).length,
                  total: members.length,
                  collapsed: folded,
                  onToggle: toggle,
                ),
      };
      final column = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?header,
          if (s.kind == DeviceSectionKind.none && members.isEmpty && _dragging != null)
            Padding(
              key: const Key('folder-drop-out'),
              padding: const EdgeInsetsDirectional.fromSTEB(30, 0, 8, 12),
              child: Text(l.folderDropOut, style: TextStyle(color: Pa.muted, fontSize: 13)),
            ),
          if (ownFolder && members.isEmpty && !filter.narrows && !folded && _dragging == null)
            Padding(
              key: Key('folder-hint-${folder.name}'),
              padding: const EdgeInsetsDirectional.fromSTEB(30, 0, 8, 12),
              child: Text(l.folderEmptyHint, style: TextStyle(color: Pa.muted, fontSize: 13, height: 1.35)),
            ),
          if (!folded)
            for (final d in members) _row(d, s, canDrag: canDrag, selecting: selecting),
        ],
      );
      if (!canDrag || s.kind == DeviceSectionKind.favorites) return column;
      final target = folder?.name;
      return FolderDropZone(
        key: Key('folder-drop-${target ?? ''}'),
        drag: _drag,
        // Not back where it came from.
        accepts: (d) => _carried(d).any((n) => _folderOf(n) != target),
        onDrop: (d) {
          final names = [
            for (final n in _carried(d))
              if (_folderOf(n) != target) n,
          ];
          // A finger's long press selected the device to pick it up.
          if (names.any(selection.contains)) selection.clear();
          _moveTo(names, target);
        },
        child: column,
      );
    }

    final narrow = layoutWidth(context) < 600;
    final card = PaCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _toolbar(l, narrow),
          if (narrow) ...[SizedBox(height: rowGap(context, 10)), _chips(l)],
          SizedBox(height: rowGap(context, 6) + 2),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: filter.filtersOn
                  ? Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          l.devicesNoFilterMatch,
                          key: const Key('devices-no-match'),
                          style: TextStyle(color: Pa.text2, fontSize: 14),
                        ),
                        TextButton(
                          key: const Key('devices-filters-reset'),
                          onPressed: _resetFilters,
                          child: Text(l.filtersReset),
                        ),
                      ],
                    )
                  : Text(
                      l.devicesNoMatch(_query.trim()),
                      key: const Key('devices-no-match'),
                      style: TextStyle(color: Pa.text2, fontSize: 14),
                    ),
            ),
          if (shown.isNotEmpty && hidden > 0)
            Wrap(
              key: const Key('devices-hidden'),
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(l.devicesHidden(hidden), style: TextStyle(color: Pa.text2, fontSize: 13)),
                TextButton(
                  key: const Key('devices-show-all'),
                  onPressed: _clearChips,
                  child: Text(l.filtersReset),
                ),
              ],
            ),
          for (final s in sections) section(s),
        ],
      ),
    );
    // While a device is dragged the rows under it do not light up as if
    // hovered, and the pointer keeps the grabbing hand; the wheel still
    // scrolls the page.
    final dragging = _dragging != null;
    return CallbackShortcuts(
      bindings: {
        if (!_searchFocus.hasFocus) ...{
          const SingleActivator(LogicalKeyboardKey.keyA, control: true): selectAll,
          const SingleActivator(LogicalKeyboardKey.keyA, meta: true): selectAll,
        },
        const SingleActivator(LogicalKeyboardKey.escape): _escape,
      },
      child: FocusTraversalGroup(
        child: MouseRegion(
          cursor: dragging ? SystemMouseCursors.grabbing : MouseCursor.defer,
          child: IgnorePointer(ignoring: dragging, child: card),
        ),
      ),
    );
  }

  void _fold(String key, bool fold) {
    locale.setDeviceSectionCollapsed(_mode, key, fold);
    setState(() {});
  }

  Widget _row(MeshDevice d, DeviceSection s, {required bool canDrag, required bool selecting}) {
    final mark = _mark(d.name);
    final favorites = s.kind == DeviceSectionKind.favorites;
    final selected = selection.contains(d.name);
    final row = _DeviceRow(
      state: state,
      device: d,
      mark: mark,
      selected: selected,
      selecting: selecting,
      canMove: _local,
      ring: _landed.contains(d.name) ? _drops : null,
      onRingDone: () => _ringDone(d.name),
      onTap: () => _tapRow(d),
      onToggleSelect: () => _toggle(d),
      onAction: (a) => _rowAction(d, a),
    );
    // A favourite is listed twice: each copy has a key of its own.
    final key = ValueKey('${favorites ? 'fav-' : ''}device-${d.name}');
    if (!canDrag) {
      return KeyedSubtree(
        key: key,
        child: GestureDetector(onLongPress: () => _hold(d), child: row),
      );
    }
    return DraggableDevice(
      key: key,
      device: d,
      drag: _drag,
      title: _title(d),
      others: selected ? _carried(d).length - 1 : 0,
      onHold: () => _hold(d),
      child: row,
    );
  }

  Widget _toolbar(AppLocalizations l, bool narrow) {
    final mesh = state.mesh;
    final sort = PopupMenuButton<String>(
      key: const Key('devices-sort'),
      tooltip: l.devicesSort,
      color: Pa.popover,
      icon: Icon(Icons.sort_rounded, color: Pa.text2, size: 20),
      onSelected: (v) {
        locale.setDevicesSort(v);
        setState(() {});
      },
      itemBuilder: (_) => [
        for (final (value, label) in [
          ('name', l.devicesSortName),
          ('online', l.devicesSortOnline),
          ('os', l.devicesSortOs),
        ])
          CheckedPopupMenuItem(value: value, checked: locale.devicesSort == value, child: Text(label)),
      ],
    );
    return LayoutBuilder(
      builder: (context, c) => Wrap(
        spacing: 10,
        runSpacing: rowGap(context, 10),
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Container(
            // The whole width on a phone; on a desktop room for the hint,
            // and the filters on the same line, so the page still opens
            // without a scrollbar in the default window.
            width: c.maxWidth < 480 ? c.maxWidth : 300,
            // The lines under it bring the padding of their tap targets on a
            // phone; a field has none.
            padding: EdgeInsets.only(bottom: c.maxWidth < 480 ? 10 - rowGap(context, 10) : 0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('devices-search'),
                    controller: _search,
                    focusNode: _searchFocus,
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
                const SizedBox(width: 4),
                sort,
              ],
            ),
          ),
          if (mesh.relayFolders)
            FitWidth(
              child: SegmentedButton<String>(
                key: const Key('folder-source'),
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: 'relay',
                    icon: const Icon(Icons.dns_outlined, size: 18),
                    label: Text(l.foldersRelay),
                  ),
                  ButtonSegment(
                    value: 'local',
                    icon: const Icon(Icons.folder_outlined, size: 18),
                    label: Text(l.foldersLocal),
                  ),
                ],
                selected: {mesh.folderSource},
                onSelectionChanged: state.busy
                    ? null
                    : (v) {
                        selection.clear();
                        reported(context, state, () => state.setFolderSource(v.first));
                      },
              ),
            ),
          if (_local)
            Flush(
              inline: true,
              child: TextButton.icon(
                onPressed: state.busy ? null : _newFolder,
                icon: const Icon(Icons.create_new_folder_outlined, size: 18),
                label: Text(l.folderNew),
              ),
            ),
          // On a desktop the filters follow on the same line (a phone has
          // them in a line of their own that scrolls sideways: _chips).
          if (!narrow) ..._chipItems(l, compact: true),
        ],
      ),
    );
  }

  /// The filters on a phone: one line that scrolls sideways.
  Widget _chips(AppLocalizations l) {
    final chips = _chipItems(l);
    return SingleChildScrollView(
      key: const Key('filter-chips'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (i, c) in chips.indexed) ...[if (i > 0) const SizedBox(width: 8), c],
        ],
      ),
    );
  }

  /// The filter chips (online, each system, each group) and the button for
  /// the groups: with its name on a phone, where it ends a line of its own,
  /// and as an icon with the name in its tooltip on a desktop (compact), so
  /// it stays on the toolbar's line.
  List<Widget> _chipItems(AppLocalizations l, {bool compact = false}) {
    final peers = widget.peers;
    final systems = {
      for (final d in peers)
        if (osFamily(d.os).isNotEmpty) osFamily(d.os),
    }.toList()..sort();
    final online = peers.where((d) => d.online).length;
    Widget chip(
      Key key,
      String label,
      int count,
      bool on,
      ValueChanged<bool> onSelected, {
      IconData? icon,
      Color? iconColor,
      double iconSize = 16,
    }) => FilterChip(
      key: key,
      avatar: icon == null ? null : Icon(icon, size: iconSize, color: iconColor ?? (on ? Pa.accent : Pa.text2)),
      label: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: label),
            TextSpan(
              text: '  $count',
              style: TextStyle(color: on ? Pa.accent : Pa.muted, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
      selected: on,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      backgroundColor: Pa.well,
      selectedColor: Pa.accentSurface,
      side: BorderSide(color: on ? Pa.accent : Pa.lineStrong),
      labelStyle: TextStyle(color: on ? Pa.text : Pa.text2, fontSize: 13, fontWeight: FontWeight.w600),
      onSelected: onSelected,
    );
    final chips = <Widget>[
      chip(
        const Key('filter-online'),
        l.filterOnline,
        online,
        locale.devicesOnlineOnly,
        (v) {
          locale.setDevicesOnlineOnly(v);
          setState(() {});
        },
        icon: Icons.circle,
        iconColor: Pa.success,
        iconSize: 10,
      ),
      if (systems.length > 1)
        for (final os in systems)
          chip(
            Key('filter-os-$os'),
            osName(os),
            peers.where((d) => osFamily(d.os) == os).length,
            _systems.contains(os),
            (v) => setState(() => v ? _systems.add(os) : _systems.remove(os)),
          ),
      for (final g in _allGroups)
        chip(
          Key('filter-group-$g'),
          g,
          peers.where((d) => _mark(d.name).groups.contains(g)).length,
          _groups.contains(g),
          (v) => setState(() => v ? _groups.add(g) : _groups.remove(g)),
          icon: Icons.label_outline_rounded,
        ),
      if (compact)
        IconButton(
          key: const Key('groups-manage'),
          tooltip: _allGroups.isEmpty ? l.deviceGroupsCreate : l.deviceGroupsManage,
          onPressed: state.busy ? null : _manageGroups,
          icon: Icon(Icons.new_label_outlined, size: 20, color: Pa.accent),
        )
      else
        TextButton.icon(
          key: const Key('groups-manage'),
          onPressed: state.busy ? null : _manageGroups,
          icon: const Icon(Icons.new_label_outlined, size: 18),
          label: Text(_allGroups.isEmpty ? l.deviceGroupsCreate : l.deviceGroupsManage),
        ),
    ];
    return chips;
  }
}

/// What the row's menu hands to the list.
enum DeviceAction { edit, groups, favorite, move, select }

/// The bar at the bottom of the page while devices are selected: how many,
/// and what can be done to all of them.
class DeviceBulkBar extends StatelessWidget {
  const DeviceBulkBar({super.key, required this.selection});
  final DeviceSelection selection;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: selection,
      builder: (context, _) {
        final actions = selection.actions;
        if (!selection.active || actions == null) return const SizedBox.shrink();
        return LayoutBuilder(builder: (context, c) => _bar(context, l, actions, c.maxWidth));
      },
    );
  }

  Widget _bar(BuildContext context, AppLocalizations l, DeviceBulkActions actions, double width) {
    // Labels where there is room for them in every language; icons with
    // tooltips on a phone or a narrow window.
    final wide = layoutWidth(context, width) >= 820;
    Widget action(Key key, IconData icon, String label, VoidCallback onPressed) => wide
        ? TextButton.icon(key: key, onPressed: onPressed, icon: Icon(icon, size: 18), label: Text(label))
        : IconButton(key: key, tooltip: label, onPressed: onPressed, icon: Icon(icon, size: 20));
    final favorite = actions.allFavorite;
    return Material(
      key: const Key('bulk-bar'),
      color: Pa.popover,
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Pa.radiusCard),
        side: BorderSide(color: Pa.lineStrong),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 10, 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: const Key('bulk-clear'),
              tooltip: l.selectionClear,
              onPressed: selection.clear,
              icon: const Icon(Icons.close_rounded, size: 20),
            ),
            Flexible(
              child: Text(
                l.selectedCount(selection.length),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Pa.text, fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            if (actions.canMove)
              action(const Key('bulk-move'), Icons.drive_file_move_outline, l.moveToFolder, actions.moveSelected),
            action(const Key('bulk-groups'), Icons.label_outline_rounded, l.deviceGroups, actions.groupSelected),
            action(
              const Key('bulk-favorite'),
              favorite ? Icons.star_rounded : Icons.star_outline_rounded,
              favorite ? l.favoriteRemove : l.favoriteAdd,
              actions.favoriteSelected,
            ),
            if (!actions.allSelected)
              action(const Key('bulk-select-all'), Icons.select_all_rounded, l.selectAll, actions.selectAll),
          ],
        ),
      ),
    );
  }
}

/// Asks for a name (a folder's or a group's); a name that is taken is
/// refused inside the window, which stays open. [save] keeps the name and
/// returns why it could not, or null: said in the window too, with the name
/// still in it. Null when cancelled.
Future<String?> askName(
  BuildContext context, {
  required String title,
  required String label,
  required Set<String> taken,
  required String exists,
  required String confirm,
  String initial = '',
  int maxLength = 64,
  Future<String?> Function(String name)? save,
}) => showPaDialog<String>(
  context: context,
  builder: (context) => _NameWindow(
    title: title,
    label: label,
    taken: taken,
    exists: exists,
    confirm: confirm,
    initial: initial,
    maxLength: maxLength,
    save: save,
  ),
);

class _NameWindow extends StatefulWidget {
  const _NameWindow({
    required this.title,
    required this.label,
    required this.taken,
    required this.exists,
    required this.confirm,
    required this.initial,
    required this.maxLength,
    required this.save,
  });
  final String title;
  final String label;
  final Set<String> taken;
  final String exists;
  final String confirm;
  final String initial;
  final int maxLength;
  final Future<String?> Function(String name)? save;

  @override
  State<_NameWindow> createState() => _NameWindowState();
}

class _NameWindowState extends State<_NameWindow> {
  late final _name = TextEditingController(text: widget.initial);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _taken => widget.taken.contains(_name.text.trim());

  Future<void> _submit() async {
    final name = _name.text.trim();
    if (_saving || name.isEmpty || _taken) return;
    final save = widget.save;
    if (save != null && name != widget.initial) {
      setState(() {
        _saving = true;
        _error = null;
      });
      final error = await save(name);
      if (!mounted) return;
      if (error != null) {
        setState(() {
          _saving = false;
          _error = error;
        });
        return;
      }
    }
    closeWindow(context, name);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return UnsavedGuard(
      dirty: () => _name.text != widget.initial,
      saving: () => _saving,
      child: AlertDialog(
        backgroundColor: Pa.card,
        title: Text(widget.title),
        scrollable: true,
        content: TextField(
          key: const Key('folder-name'),
          controller: _name,
          autofocus: true,
          maxLength: widget.maxLength,
          decoration: InputDecoration(
            labelText: widget.label,
            errorText: _taken ? widget.exists : _error,
            errorMaxLines: 4,
          ),
          onChanged: (_) => setState(() => _error = null),
          onSubmitted: (_) => _submit(),
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(), child: Text(l.cancel)),
          FilledButton(
            key: const Key('folder-save'),
            onPressed: _saving || _name.text.trim().isEmpty || _taken ? null : _submit,
            child: BusyLabel(widget.confirm, busy: _saving),
          ),
        ],
      ),
    );
  }
}

/// The person's own name for a device and a note. [save] keeps them and
/// returns why it could not, or null: the window stays with what was typed.
Future<void> showDeviceMarkDialog(
  BuildContext context, {
  required MeshDevice device,
  required DeviceMark mark,
  required Future<String?> Function(String label, String note) save,
}) => showPaDialog<void>(
  context: context,
  builder: (context) => _MarkWindow(device: device, mark: mark, save: save),
);

class _MarkWindow extends StatefulWidget {
  const _MarkWindow({required this.device, required this.mark, required this.save});
  final MeshDevice device;
  final DeviceMark mark;
  final Future<String?> Function(String label, String note) save;

  @override
  State<_MarkWindow> createState() => _MarkWindowState();
}

class _MarkWindowState extends State<_MarkWindow> {
  late final _label = TextEditingController(text: widget.mark.label);
  late final _note = TextEditingController(text: widget.mark.note);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _label.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.save(_label.text.trim(), _note.text.trim());
    if (!mounted) return;
    if (error == null) {
      closeWindow<void>(context);
      return;
    }
    setState(() {
      _saving = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return UnsavedGuard(
      dirty: () => _label.text != widget.mark.label || _note.text != widget.mark.note,
      saving: () => _saving,
      child: AlertDialog(
        backgroundColor: Pa.card,
        title: Text(l.deviceEdit),
        scrollable: true,
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.deviceEditBody(widget.device.name), style: TextStyle(color: Pa.text2, fontSize: 14, height: 1.35)),
              const SizedBox(height: 14),
              TextField(
                key: const Key('device-label'),
                controller: _label,
                autofocus: true,
                maxLength: 64,
                decoration: InputDecoration(labelText: l.deviceLabel, hintText: widget.device.name),
                onSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 6),
              TextField(
                key: const Key('device-note'),
                controller: _note,
                maxLength: 500,
                minLines: 2,
                maxLines: 5,
                decoration: InputDecoration(labelText: l.deviceNote, alignLabelWithHint: true),
              ),
              if (_error != null) ...[
                const SizedBox(height: 6),
                Text(_error!, style: TextStyle(color: Pa.critical, fontSize: 13)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(), child: Text(l.cancel)),
          FilledButton(
            key: const Key('device-mark-save'),
            onPressed: _saving ? null : _save,
            child: BusyLabel(l.save, busy: _saving),
          ),
        ],
      ),
    );
  }
}

/// The groups of [count] devices: each group on (all of them are in it),
/// off, or mixed (some are) until it is touched; a new group can be made
/// here. [save] gets the change of each touched group and the list of groups
/// with the new ones, and returns why it could not keep them, or null: the
/// window stays then, with what was chosen and typed.
Future<void> showDeviceGroupsDialog(
  BuildContext context, {
  required int count,
  required List<String> groups,
  required Map<String, bool?> initial,
  required Future<String?> Function(Map<String, bool> change, List<String> groups) save,
}) => showPaDialog<void>(
  context: context,
  builder: (context) => _GroupsDialog(count: count, groups: groups, initial: initial, save: save),
);

class _GroupsDialog extends StatefulWidget {
  const _GroupsDialog({required this.count, required this.groups, required this.initial, required this.save});
  final int count;
  final List<String> groups;
  final Map<String, bool?> initial;
  final Future<String?> Function(Map<String, bool> change, List<String> groups) save;

  @override
  State<_GroupsDialog> createState() => _GroupsDialogState();
}

class _GroupsDialogState extends State<_GroupsDialog> {
  late final _groups = [...widget.groups];
  late final _value = {...widget.initial};
  final _new = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _new.dispose();
    super.dispose();
  }

  bool get _dirty =>
      _groups.length != widget.groups.length || _value.entries.any((e) => widget.initial[e.key] != e.value);

  void _add() {
    final name = _new.text.trim();
    if (name.isEmpty || _groups.contains(name)) return;
    setState(() {
      _groups.add(name);
      _value[name] = true;
      _new.clear();
    });
  }

  /// A new group typed but not added yet is meant too.
  Future<void> _save() async {
    if (_saving) return;
    _add();
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await widget.save({
      for (final e in _value.entries)
        if (e.value != null && e.value != widget.initial[e.key]) e.key: e.value!,
    }, _groups);
    if (!mounted) return;
    if (error == null) {
      closeWindow<void>(context);
      return;
    }
    setState(() {
      _saving = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = _new.text.trim();
    final taken = _groups.contains(text);
    return UnsavedGuard(
      dirty: () => _dirty || _new.text.isNotEmpty,
      saving: () => _saving,
      child: AlertDialog(
        backgroundColor: Pa.card,
        title: Text(widget.count == 1 ? l.deviceGroups : l.deviceGroupsFor(widget.count)),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_groups.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(l.deviceGroupsEmpty, style: TextStyle(color: Pa.text2, fontSize: 14, height: 1.35)),
                  ),
                for (final g in _groups)
                  CheckboxListTile(
                    key: Key('group-check-$g'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    tristate: widget.initial[g] == null && widget.groups.contains(g),
                    value: _value[g],
                    title: Text(g),
                    onChanged: (v) => setState(() => _value[g] = v ?? false),
                  ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('group-new'),
                        controller: _new,
                        maxLength: 32,
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: l.deviceGroupNew,
                          errorText: taken ? l.deviceGroupExists : null,
                        ),
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _add(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: OutlinedButton(
                        key: const Key('group-add'),
                        onPressed: text.isEmpty || taken ? null : _add,
                        child: Text(l.add),
                      ),
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _error!,
                    key: const Key('groups-save-error'),
                    style: TextStyle(color: Pa.critical, fontSize: 13),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.of(context).pop(), child: Text(l.cancel)),
          FilledButton(
            key: const Key('groups-save'),
            onPressed: taken || _saving ? null : _save,
            child: BusyLabel(l.save, busy: _saving),
          ),
        ],
      ),
    );
  }
}

/// Every group with its size: rename, delete (with Undo in the window, where
/// a snackbar would sit under its barrier), make a new one. Each change is
/// saved at once.
class _ManageGroups extends StatefulWidget {
  const _ManageGroups({required this.state});
  final AppState state;

  @override
  State<_ManageGroups> createState() => _ManageGroupsState();
}

class _ManageGroupsState extends State<_ManageGroups> {
  AppState get state => widget.state;

  /// The group deleted last: its place and the devices that were in it.
  ({String name, int at, Set<String> devices})? _deleted;

  /// Why the last change could not be saved.
  String? _error;

  Future<void> _create(BuildContext context) async {
    final l = AppLocalizations.of(context);
    await askName(
      context,
      title: l.deviceGroupNew,
      label: l.deviceGroupName,
      taken: state.settings.deviceGroups.toSet(),
      exists: l.deviceGroupExists,
      confirm: l.add,
      maxLength: 32,
      save: (name) => attempt(
        l,
        state,
        () => state.saveDeviceMarks(state.settings.deviceMarks, [...state.settings.deviceGroups, name]),
      ),
    );
  }

  Future<void> _rename(BuildContext context, String g) async {
    final l = AppLocalizations.of(context);
    await askName(
      context,
      title: l.deviceGroupRename,
      label: l.deviceGroupName,
      taken: state.settings.deviceGroups.toSet()..remove(g),
      exists: l.deviceGroupExists,
      confirm: l.save,
      initial: g,
      maxLength: 32,
      save: (name) => attempt(
        l,
        state,
        () => state.saveDeviceMarks(renameGroup(state.settings.deviceMarks, g, name), [
          for (final x in state.settings.deviceGroups) x == g ? name : x,
        ]),
      ),
    );
  }

  Future<void> _delete(BuildContext context, String g) async {
    var marks = const <String, DeviceMark>{};
    var groups = const <String>[];
    final error = await attempt(AppLocalizations.of(context), state, () {
      marks = state.settings.deviceMarks;
      groups = state.settings.deviceGroups;
      return state.saveDeviceMarks(renameGroup(marks, g, null), [
        for (final x in groups)
          if (x != g) x,
      ]);
    });
    if (!mounted) return;
    setState(() {
      _error = error;
      if (error != null) return;
      _deleted = (
        name: g,
        at: groups.indexOf(g),
        devices: {
          for (final e in marks.entries)
            if (e.value.groups.contains(g)) e.key,
        },
      );
    });
  }

  /// The deleted group comes back with its devices, among the groups and
  /// marks as they are now. Refused, it can be asked for again.
  Future<void> _undo() async {
    final d = _deleted;
    if (d == null) return;
    final error = await attempt(AppLocalizations.of(context), state, () async {
      final groups = [...state.settings.deviceGroups];
      // Only if no group of that name was made meanwhile.
      if (groups.contains(d.name)) return;
      groups.insert(d.at.clamp(0, groups.length), d.name);
      await state.saveDeviceMarks(
        setGroups(state.settings.deviceMarks, d.devices.toList(), {d.name: true}),
        groups,
      );
    });
    if (!mounted) return;
    setState(() {
      _error = error;
      if (error == null && _deleted == d) _deleted = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final groups = state.settings.deviceGroups;
        final marks = state.settings.deviceMarks;
        return AlertDialog(
          backgroundColor: Pa.card,
          title: Text(l.deviceGroupsTitle),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    groups.isEmpty ? l.deviceGroupsEmpty : l.deviceGroupsBody,
                    style: TextStyle(color: Pa.text2, fontSize: 14, height: 1.35),
                  ),
                  const SizedBox(height: 10),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        _error!,
                        key: const Key('groups-error'),
                        style: TextStyle(color: Pa.critical, fontSize: 13),
                      ),
                    ),
                  if (_deleted case final d?)
                    Container(
                      key: const Key('group-deleted'),
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 4),
                      decoration: BoxDecoration(color: Pa.well, borderRadius: BorderRadius.circular(Pa.radiusControl)),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(l.deviceGroupDeleted(d.name), style: TextStyle(color: Pa.text2, fontSize: 14)),
                          ),
                          TextButton(
                            key: const Key('group-undo'),
                            onPressed: state.busy ? null : _undo,
                            child: Text(l.undo),
                          ),
                        ],
                      ),
                    ),
                  for (final g in groups)
                    ListTile(
                      key: Key('group-row-$g'),
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.label_outline_rounded, color: Pa.text2, size: 20),
                      title: Text(g, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        l.deviceGroupSize(marks.values.where((m) => m.groups.contains(g)).length),
                        style: TextStyle(color: Pa.muted, fontSize: 12),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            key: Key('group-rename-$g'),
                            tooltip: l.deviceGroupRename,
                            onPressed: state.busy ? null : () => _rename(context, g),
                            icon: const Icon(Icons.edit_outlined, size: 20),
                          ),
                          IconButton(
                            key: Key('group-delete-$g'),
                            tooltip: l.deviceGroupDelete,
                            onPressed: state.busy ? null : () => _delete(context, g),
                            icon: const Icon(Icons.delete_outline_rounded, size: 20),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton.icon(
              key: const Key('group-create'),
              onPressed: state.busy ? null : () => _create(context),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l.deviceGroupNew),
            ),
            FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.close)),
          ],
        );
      },
    );
  }
}

/// Where to move devices: an own folder, "No folder" or a new folder.
class _FolderPicker extends StatelessWidget {
  const _FolderPicker({required this.count, required this.folders, required this.current});
  final int count;
  final List<String> folders;

  /// The folder they are in now (null: none; '' when it differs).
  final String? current;

  static const none = '\u0000none';
  static const create = '\u0000new';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    Widget option(String value, IconData icon, String label, {bool enabled = true}) => ListTile(
      key: Key('folder-pick-$label'),
      enabled: enabled,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(icon, size: 20),
      title: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: enabled ? null : Icon(Icons.check_rounded, size: 18, color: Pa.muted),
      onTap: () => Navigator.of(context).pop(value),
    );
    return AlertDialog(
      backgroundColor: Pa.card,
      title: Text(count == 1 ? l.moveToFolder : l.moveDevicesTitle(count)),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final f in folders) option(f, Icons.folder_outlined, f, enabled: f != current),
              option(none, Icons.folder_off_outlined, l.folderNone, enabled: current != null),
              option(create, Icons.create_new_folder_outlined, l.folderNew),
            ],
          ),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.cancel))],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    super.key,
    required this.icon,
    required this.name,
    required this.online,
    required this.total,
    required this.collapsed,
    required this.onToggle,
    this.iconColor,
    this.onRename,
    this.onDelete,
  });
  final IconData icon;
  final Color? iconColor;
  final String name;
  final int online;
  final int total;
  final bool collapsed;

  /// Null: it cannot be folded now.
  final VoidCallback? onToggle;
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
    return Semantics(
      button: onToggle != null,
      expanded: onToggle == null ? null : !collapsed,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              if (onToggle == null)
                const SizedBox(width: 20)
              else
                Icon(collapsed ? Icons.chevron_right_rounded : Icons.expand_more_rounded, color: Pa.muted, size: 20),
              const SizedBox(width: 4),
              Icon(icon, color: iconColor ?? Pa.muted, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: stacked ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [title, count]) : title,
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

/// What the row's menu and keys do in the row itself.
enum _Local { connect, copyAddress, copyName, checkPath }

class _DeviceRow extends StatefulWidget {
  const _DeviceRow({
    required this.state,
    required this.device,
    required this.mark,
    required this.selected,
    required this.selecting,
    required this.canMove,
    required this.onTap,
    required this.onToggleSelect,
    required this.onAction,
    this.ring,
    this.onRingDone,
  });
  final AppState state;
  final MeshDevice device;
  final DeviceMark mark;
  final bool selected;

  /// Some device is selected: a tap selects rather than does nothing.
  final bool selecting;

  /// "Move to folder" is offered (own folders).
  final bool canMove;
  final VoidCallback onTap;
  final VoidCallback onToggleSelect;
  final ValueChanged<DeviceAction> onAction;

  /// Set right after the device was moved: its avatar sends one ring for
  /// each new value.
  final int? ring;
  final VoidCallback? onRingDone;

  @override
  State<_DeviceRow> createState() => _DeviceRowState();
}

class _DeviceRowState extends State<_DeviceRow> {
  final _focus = FocusNode(debugLabel: 'device-row');
  var _hover = false;
  var _focused = false;

  AppState get state => widget.state;
  MeshDevice get device => widget.device;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  bool get _canRdp => (Platform.isWindows || Platform.isAndroid) && device.isWindows;

  Future<void> _connect() async {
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
      if (!mounted) return;
      final ok = await confirmAction(
        context,
        title: l.rdpNotReadyTitle(deviceTitle(device, widget.mark)),
        body: l.rdpNotReadyBody,
        confirm: l.rdpConnectAnyway,
      );
      if (!ok) return;
    }
    if (Platform.isWindows) {
      if (info.user.isNotEmpty) await _suggestRdpUser(target, info.user);
      await Process.start('mstsc.exe', ['/v:$target'], mode: ProcessStartMode.detached);
    } else if (Platform.isAndroid && mounted) {
      await _phoneRdpSheet(context, deviceTitle(device, widget.mark), target, info.user);
    }
  }

  Future<void> _copy(String text, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: text));
    showNote(messenger, done);
  }

  Future<void> _local(_Local a) async {
    final l = AppLocalizations.of(context);
    switch (a) {
      case _Local.connect:
        if (device.online && _canRdp && !state.peersAsked.contains(device.address)) await _connect();
      case _Local.copyAddress:
        // No Remote Desktop client to start here: the address, to paste into
        // one (Windows App on macOS and iOS).
        await _copy(device.address, device.isWindows && (Platform.isMacOS || Platform.isIOS) ? l.rdpAddressCopied : l.addressCopied);
      case _Local.copyName:
        await _copy(device.dnsName, l.nameCopied);
      case _Local.checkPath:
        if (device.online && device.address.isNotEmpty) await state.checkPath(device.address);
    }
  }

  List<PopupMenuEntry<Object>> _menu(AppLocalizations l) {
    final favorite = widget.mark.favorite;
    PopupMenuItem<Object> item(Object value, IconData icon, String text, {bool enabled = true, Key? key}) =>
        PopupMenuItem<Object>(
          key: key,
          value: value,
          enabled: enabled,
          child: Row(
            children: [
              Icon(icon, size: 18, color: enabled ? Pa.text2 : Pa.off),
              const SizedBox(width: 12),
              Flexible(child: Text(text)),
            ],
          ),
        );
    return [
      if (_canRdp) item(_Local.connect, Icons.desktop_windows_outlined, l.connectRdp, enabled: device.online),
      if (device.address.isNotEmpty) item(_Local.copyAddress, Icons.copy_rounded, l.copyAddress),
      if (device.dnsName.isNotEmpty) item(_Local.copyName, Icons.alternate_email_rounded, l.copyName),
      item(
        _Local.checkPath,
        Icons.network_check_rounded,
        l.checkPath,
        enabled: device.online && device.address.isNotEmpty,
      ),
      const PopupMenuDivider(),
      item(DeviceAction.edit, Icons.edit_outlined, l.deviceEdit, key: const Key('menu-edit')),
      item(DeviceAction.groups, Icons.label_outline_rounded, l.deviceGroups, key: const Key('menu-groups')),
      item(
        DeviceAction.favorite,
        favorite ? Icons.star_rounded : Icons.star_outline_rounded,
        favorite ? l.favoriteRemove : l.favoriteAdd,
      ),
      if (widget.canMove)
        item(DeviceAction.move, Icons.drive_file_move_outline, l.moveToFolder, key: const Key('menu-move')),
      item(
        DeviceAction.select,
        widget.selected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
        widget.selected ? l.deviceUnselect : l.deviceSelect,
      ),
    ];
  }

  void _picked(Object? v) {
    if (v is _Local) _local(v);
    if (v is DeviceAction) widget.onAction(v);
  }

  Future<void> _menuAt(Offset global) async {
    final l = AppLocalizations.of(context);
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final at = overlay.globalToLocal(global);
    final v = await showMenu<Object>(
      context: context,
      color: Pa.popover,
      position: RelativeRect.fromRect(at & const Size(1, 1), Offset.zero & overlay.size),
      items: _menu(l),
    );
    _picked(v);
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    // The row's own keys, not those of a button inside it.
    if (!_focus.hasPrimaryFocus || e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter) {
      _local(_Local.connect);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.space) {
      widget.onToggleSelect();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.f2) {
      widget.onAction(DeviceAction.edit);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.contextMenu ||
        (k == LogicalKeyboardKey.f10 && HardwareKeyboard.instance.isShiftPressed)) {
      final box = context.findRenderObject() as RenderBox;
      _menuAt(box.localToGlobal(box.size.center(Offset.zero)));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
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
    final mark = widget.mark;
    final path = state.paths[device.address];
    final checking = state.pathsChecking.contains(device.address);
    final os = device.os.toLowerCase();
    final phone = os.contains('android') || os.contains('ios');
    final pathPill = path == null ? null : _PathPill(path: path, text: _pathText(l, path));
    final showCheck = widget.selecting || widget.selected || _hover;
    final avatar = Stack(
      clipBehavior: Clip.none,
      children: [
        if (widget.ring != null)
          Positioned.fill(
            child: LandingRing(key: ValueKey('ring-${device.name}-${widget.ring}'), onDone: widget.onRingDone),
          ),
        if (showCheck)
          SizedBox(
            width: 38,
            height: 38,
            child: Center(
              child: Checkbox(
                key: Key('device-check-${device.name}'),
                value: widget.selected,
                onChanged: (_) => widget.onToggleSelect(),
              ),
            ),
          )
        else ...[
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
      ],
    );
    final title = deviceTitle(device, mark);
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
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
                // The network's own name, under the person's.
                if (title != device.name) device.name,
                if (device.os.isNotEmpty) osName(device.os),
                if (device.address.isNotEmpty) device.address,
              ])
                TextSpan(text: ' · $part'),
            ],
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: Pa.muted, fontSize: 12),
        ),
        if (mark.note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Tooltip(
              message: mark.note,
              child: Text(
                mark.note,
                key: Key('device-note-${device.name}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Pa.text2, fontSize: 12, height: 1.3),
              ),
            ),
          ),
        if (mark.groups.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final g in mark.groups)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                    decoration: BoxDecoration(
                      color: Pa.raised,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Pa.line),
                    ),
                    child: Text(
                      g,
                      style: TextStyle(color: Pa.text2, fontSize: 11.5, fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
          ),
        ?_signInHint(l),
      ],
    );
    final asked = state.peersAsked.contains(device.address);
    final Widget? rdp = _canRdp
        ? FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            onPressed: device.online && !asked ? _connect : null,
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
            onPressed: () => _local(_Local.copyAddress),
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: Text(l.copyAddress, maxLines: 1, overflow: TextOverflow.ellipsis),
          )
        : null;
    final star = IconButton(
      key: Key('device-star-${device.name}'),
      tooltip: mark.favorite ? l.favoriteRemove : l.favoriteAdd,
      onPressed: () => widget.onAction(DeviceAction.favorite),
      icon: Icon(
        mark.favorite ? Icons.star_rounded : Icons.star_outline_rounded,
        size: 20,
        color: mark.favorite ? Pa.accent : Pa.muted,
      ),
    );
    final ping = IconButton(
      key: Key('device-ping-${device.name}'),
      tooltip: l.checkPath,
      onPressed: device.online && device.address.isNotEmpty && !checking ? () => state.checkPath(device.address) : null,
      icon: checking
          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.network_check_rounded, size: 20),
    );
    final more = PopupMenuButton<Object>(
      key: Key('device-menu-${device.name}'),
      tooltip: l.deviceActions,
      color: Pa.popover,
      icon: Icon(Icons.more_horiz_rounded, color: Pa.muted, size: 20),
      onSelected: _picked,
      itemBuilder: (_) => _menu(l),
    );
    final keyboard = _focused && FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    final decoration = BoxDecoration(
      color: widget.selected ? Pa.accentSurface : (_hover ? Pa.raised : Pa.well),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color: keyboard ? Pa.accent : (widget.selected ? Pa.accentBorder : Pa.line),
        width: keyboard ? 1.5 : 1,
      ),
    );
    return Semantics(
      selected: widget.selected,
      label: title,
      child: Focus(
        focusNode: _focus,
        onKeyEvent: _key,
        onFocusChange: (f) => setState(() => _focused = f),
        child: MouseRegion(
          onEnter: (e) {
            if (e.kind == PointerDeviceKind.mouse) setState(() => _hover = true);
          },
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              _focus.requestFocus();
              widget.onTap();
            },
            onSecondaryTapUp: (d) => _menuAt(d.globalPosition),
            child: LayoutBuilder(
              builder: (context, c) {
                // A phone row has room for the button and two tools: the
                // path check stays in the menu there.
                final narrow = layoutWidth(context, c.maxWidth) < 480;
                final tools = narrow ? [star, more] : [star, ping, more];
                return _layout(context, c.maxWidth, avatar, info, pathPill, rdp, tools, decoration);
              },
            ),
          ),
        ),
      ),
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
    if (room >= 480 && room < 700) {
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
    if (room < 480) {
      // Phones: the device on top, its actions under it, so the name keeps
      // the whole width; under the name, not the avatar; with a large font
      // the actions take the whole width.
      final large = textScaleOf(context) > 1.2;
      final indent = large ? 0.0 : 50.0;
      // Nothing to connect with: the tools stand by the name, not alone on a
      // line of their own; a large font needs that place for the address.
      final beside = rdp == null && !large;
      return Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 4, 6),
        decoration: decoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                avatar,
                const SizedBox(width: 12),
                Expanded(child: info),
                if (beside) ...tools,
              ],
            ),
            if (pathPill != null)
              Padding(
                padding: EdgeInsetsDirectional.only(top: 8, start: indent, end: 8),
                child: Align(alignment: AlignmentDirectional.centerStart, child: pathPill),
              ),
            if (beside)
              const SizedBox(height: 4)
            else ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  SizedBox(width: indent),
                  Expanded(child: rdp ?? const SizedBox.shrink()),
                  ...tools,
                ],
              ),
            ],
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
String osName(String os) => switch (os.toLowerCase()) {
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

/// Phones: Windows App needs the PC added by address once; say how, copy
/// the address and open the app.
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
            Text(
              user.isEmpty ? l.rdpPhoneSteps : l.rdpPhoneStepsShort,
              style: TextStyle(color: Pa.text2, fontSize: 14, height: 1.4),
            ),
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

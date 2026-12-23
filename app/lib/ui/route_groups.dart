import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'dialogs.dart';

/// The most groups the core keeps (contract.MaxRouteGroups).
const maxRouteGroups = 32;

/// The longest name of a group, in characters.
const maxGroupLabel = 48;

/// Opens the editor of the groups of routes: a window on a wide screen, a
/// page of its own on a phone.
Future<void> showRouteGroupsEditor(BuildContext context, AppState state) async {
  final editor = RouteGroupsEditor(state: state);
  if (layoutWidth(context) < 600) {
    await Navigator.of(context).push<void>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => editor.asPage()));
    return;
  }
  await showPaDialog<void>(context: context, builder: (_) => editor);
}

/// The groups of routes: their order, their names, which routes each holds
/// and in what order, and what a group does when none of its routes
/// answers. Nothing is stored until Save; "By country" asks the core to
/// make the groups at once (only with nothing changed here).
class RouteGroupsEditor extends StatefulWidget {
  const RouteGroupsEditor({super.key, required this.state, this.page = false});
  final AppState state;

  /// Shown as a page of its own (a phone) rather than a dialog.
  final bool page;

  RouteGroupsEditor asPage() => RouteGroupsEditor(key: key, state: state, page: true);

  @override
  State<RouteGroupsEditor> createState() => _RouteGroupsEditorState();
}

class _RouteGroupsEditorState extends State<RouteGroupsEditor> {
  List<RouteGroup> _loaded = const [];
  List<RouteGroup> _draft = const [];
  final Map<String, TextEditingController> _labels = {};

  /// The name fields' focus: Save goes to the first one that needs attention.
  final Map<String, FocusNode> _names = {};

  /// The text each name field started with: a country's name the core gave
  /// in English is shown in the app's language, and saved as it was unless
  /// the person changes it.
  final Map<String, String> _shownAs = {};
  String? _error;
  bool _tried = false;

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Takes the groups as the core has them. The name fields are made when
  /// they are first built: they need the app's language.
  void _load() {
    _loaded = state.settings.routeGroups;
    _draft = [..._loaded];
    for (final c in _labels.values) {
      c.dispose();
    }
    _labels.clear();
    _shownAs.clear();
  }

  TextEditingController _label(RouteGroup g, AppLocalizations l) => _labels.putIfAbsent(g.id, () {
    final shown = groupLabel(g, l.localeName);
    _shownAs[g.id] = shown;
    final c = TextEditingController(text: shown);
    c.addListener(() => setState(() {}));
    return c;
  });

  /// A group's name as typed; the name it was shown with stands for the one
  /// it has.
  String _typed(RouteGroup g) {
    final text = _labels[g.id]?.text.trim();
    if (text == null || text == _shownAs[g.id]) return g.label;
    return text;
  }

  @override
  void dispose() {
    for (final c in _labels.values) {
      c.dispose();
    }
    for (final n in _names.values) {
      n.dispose();
    }
    super.dispose();
  }

  /// The groups with the names as typed.
  List<RouteGroup> _current() => [for (final g in _draft) g.copyWith(label: _typed(g))];

  bool _dirty() {
    final now = _current();
    if (now.length != _loaded.length) return true;
    for (var i = 0; i < now.length; i++) {
      if (now[i] != _loaded[i]) return true;
    }
    return false;
  }

  String? _labelProblem(AppLocalizations l, String id) {
    final text = _labels[id]?.text.trim() ?? '';
    if (text.isEmpty) return l.groupNameRequired;
    if (text.runes.length > maxGroupLabel) return l.groupNameTooLong(maxGroupLabel);
    return null;
  }

  static String _newId() {
    final r = Random.secure();
    return 'g-${List.generate(10, (_) => r.nextInt(16).toRadixString(16)).join()}';
  }

  void _add(AppLocalizations l) {
    final g = RouteGroup(id: _newId(), label: l.groupNewName(_draft.length + 1));
    setState(() {
      _draft = [..._draft, g];
      _label(g, l);
    });
  }

  void _replace(RouteGroup g) => setState(() => _draft = [for (final o in _draft) o.id == g.id ? g : o]);

  void _moveGroup(int from, int to) {
    if (to < 0 || to >= _draft.length) return;
    setState(() {
      final next = [..._draft];
      next.insert(to, next.removeAt(from));
      _draft = next;
    });
  }

  void _removeGroup(RouteGroup g) => setState(
    () => _draft = [
      for (final o in _draft)
        if (o.id != g.id) o,
    ],
  );

  /// Puts a route into a group ('' for none), at its end.
  void _moveRoute(String routeId, String groupId) => setState(() {
    _draft = [
      for (final g in _draft)
        if (g.id == groupId)
          g.copyWith(routes: [...g.routes.where((r) => r != routeId), routeId])
        else
          g.copyWith(
            routes: [
              for (final r in g.routes)
                if (r != routeId) r,
            ],
          ),
    ];
  });

  Future<void> _byCountry() async {
    await state.groupByCountry();
    if (!mounted) return;
    final l = AppLocalizations.of(context);
    setState(() {
      if (state.actionError != null) {
        _error = errorText(l, state.errorCode, state.actionError);
      } else {
        _error = null;
        _load();
      }
    });
  }

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _tried = true;
      _error = null;
    });
    final wrong = _draft.where((g) => _labelProblem(l, g.id) != null).firstOrNull;
    if (wrong != null) {
      // The name that needs attention may be far out of sight.
      final focus = _names[wrong.id];
      focus?.requestFocus();
      final at = focus?.context;
      if (at != null) await Scrollable.ensureVisible(at, duration: Pa.motion, alignment: 0.2);
      return;
    }
    await state.setRouteGroups(_current());
    if (!mounted) return;
    if (state.actionError != null) {
      setState(() => _error = errorText(l, state.errorCode, state.actionError));
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => UnsavedGuard(dirty: _dirty, child: _form(context));

  Widget _form(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final busy = state.busy;
        final routes = state.status?.routes ?? const <RouteInfo>[];
        final byId = {for (final r in routes) r.id: r};
        final grouped = {for (final g in _draft) ...g.routes};
        final loose = [
          for (final r in routes)
            if (!grouped.contains(r.id)) r,
        ];
        final dirty = _dirty();
        final form = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.groupsIntro, style: TextStyle(color: Pa.text2, fontSize: 13.5, height: 1.35)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                Tooltip(
                  message: dirty ? l.groupsByCountrySaveFirst : l.groupsByCountryHint,
                  child: OutlinedButton.icon(
                    key: const Key('groups-by-country'),
                    onPressed: busy || dirty || routes.isEmpty ? null : _byCountry,
                    icon: const Icon(Icons.public_rounded, size: 18),
                    label: Text(l.groupsByCountry),
                  ),
                ),
                OutlinedButton.icon(
                  key: const Key('groups-add'),
                  onPressed: busy || _draft.length >= maxRouteGroups ? null : () => _add(l),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(l.groupAdd),
                ),
              ],
            ),
            for (final (i, g) in _draft.indexed) ...[
              const SizedBox(height: 12),
              _GroupCard(
                key: ValueKey(g.id),
                group: g,
                label: _label(g, l),
                focus: _names.putIfAbsent(g.id, FocusNode.new),
                labelError: _tried ? _labelProblem(l, g.id) : null,
                routes: [for (final id in g.routes) byId[id]].whereType<RouteInfo>().toList(),
                missing: g.routes.where((id) => !byId.containsKey(id)).length,
                others: [
                  for (final o in _draft)
                    if (o.id != g.id) o,
                ],
                labelOf: (o) => _labels[o.id]?.text.trim().isNotEmpty == true ? _labels[o.id]!.text.trim() : o.label,
                onUp: i == 0 ? null : () => _moveGroup(i, i - 1),
                onDown: i == _draft.length - 1 ? null : () => _moveGroup(i, i + 1),
                onRemove: () => _removeGroup(g),
                onWhenDown: (w) => _replace(g.copyWith(whenDown: w)),
                onReorder: (ids) {
                  final gone = [
                    for (final id in g.routes)
                      if (!byId.containsKey(id)) id,
                  ];
                  _replace(g.copyWith(routes: [...ids, ...gone]));
                },
                onMove: _moveRoute,
              ),
            ],
            if (loose.isNotEmpty) ...[
              const SizedBox(height: 12),
              _LooseRoutes(
                routes: loose,
                groups: _draft,
                labelOf: (o) => _labels[o.id]?.text.trim().isNotEmpty == true ? _labels[o.id]!.text.trim() : o.label,
                onMove: _moveRoute,
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                key: const Key('groups-error'),
                style: TextStyle(color: Pa.critical, fontSize: 13),
              ),
            ],
          ],
        );
        final save = FilledButton(key: const Key('groups-save'), onPressed: busy ? null : _save, child: Text(l.save));
        if (widget.page) {
          return Scaffold(
            backgroundColor: Pa.bg,
            appBar: AppBar(
              backgroundColor: Pa.bg,
              // Short, so Save beside it does not cut it on a phone.
              title: Text(l.groupsTitleShort),
              actions: [Padding(padding: const EdgeInsetsDirectional.only(end: 12), child: save)],
            ),
            body: SafeArea(
              child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), child: form),
            ),
          );
        }
        final padding = FormPadding.of(context);
        return AlertDialog(
          backgroundColor: Pa.card,
          title: Text(l.groupsTitle),
          titlePadding: padding.title,
          contentPadding: padding.content,
          actionsPadding: padding.actions,
          content: SizedBox(width: 560, child: SingleChildScrollView(child: form)),
          actions: [
            // Close, not Cancel: it asks before typed changes are thrown away.
            TextButton(
              key: const Key('groups-close'),
              onPressed: () => Navigator.of(context).maybePop(),
              child: Text(l.close),
            ),
            save,
          ],
        );
      },
    );
  }
}

/// One group in the editor: its name, its place among the groups, what it
/// does when it is down, and its routes in order (drag the handle).
class _GroupCard extends StatelessWidget {
  const _GroupCard({
    super.key,
    required this.group,
    required this.label,
    required this.labelError,
    required this.routes,
    required this.missing,
    required this.others,
    required this.focus,
    required this.labelOf,
    required this.onUp,
    required this.onDown,
    required this.onRemove,
    required this.onWhenDown,
    required this.onReorder,
    required this.onMove,
  });
  final RouteGroup group;
  final TextEditingController label;
  final FocusNode focus;
  final String? labelError;

  /// The group's routes that are there now, in its order.
  final List<RouteInfo> routes;

  /// Its routes that are gone for now (a subscription dropped them); they
  /// keep their places for when they come back.
  final int missing;
  final List<RouteGroup> others;
  final String Function(RouteGroup) labelOf;
  final VoidCallback? onUp;
  final VoidCallback? onDown;
  final VoidCallback onRemove;
  final ValueChanged<WhenDown> onWhenDown;
  final ValueChanged<List<String>> onReorder;
  final void Function(String route, String group) onMove;

  void _reorder(int from, int to) {
    final ids = [for (final r in routes) r.id];
    ids.insert(to, ids.removeAt(from));
    onReorder(ids);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final flag = countryFlag(group.country);
    // Whole tap targets on a phone; compact in the desktop window.
    final compact = layoutWidth(context) >= 600;
    Widget icon(IconData i, String tip, VoidCallback? onTap, {Key? key}) => IconButton(
      key: key,
      tooltip: tip,
      visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
      icon: Icon(i, size: 19, color: onTap == null ? Pa.off : Pa.text2),
      onPressed: onTap,
    );
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 6, 10),
      decoration: BoxDecoration(
        color: Pa.well,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Pa.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (flag.isNotEmpty) ...[CountryTag(group.country), const SizedBox(width: 8)],
              Expanded(
                child: TextField(
                  key: ValueKey('group-name-${group.id}'),
                  controller: label,
                  focusNode: focus,
                  maxLength: maxGroupLabel,
                  decoration: InputDecoration(
                    labelText: l.groupName,
                    errorText: labelError,
                    counterText: '',
                    isDense: true,
                  ),
                ),
              ),
              icon(Icons.arrow_upward_rounded, l.groupMoveUp, onUp),
              icon(Icons.arrow_downward_rounded, l.groupMoveDown, onDown),
              icon(Icons.delete_outline_rounded, l.groupRemove, onRemove, key: ValueKey('group-remove-${group.id}')),
            ],
          ),
          const SizedBox(height: 10),
          Text(l.groupWhenDownLabel, style: TextStyle(color: Pa.text2, fontSize: 12.5)),
          const SizedBox(height: 6),
          // A phone or a large font: two choices one under the other, each
          // with what it does, at full size; never a shrunken segmented row.
          if (layoutWidth(context) < 600 || textScaleOf(context) > 1.3)
            RadioGroup<WhenDown>(
              groupValue: group.whenDown,
              onChanged: (w) {
                if (w != null) onWhenDown(w);
              },
              // The tiles' ink needs a Material above the card's fill.
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  key: ValueKey('group-when-down-${group.id}'),
                  children: [
                    for (final (w, title, hint) in [
                      (WhenDown.next, l.groupWhenDownNext, l.groupWhenDownNextHint),
                      (WhenDown.wait, l.groupWhenDownWait, l.groupWhenDownWaitHint),
                    ])
                      RadioListTile<WhenDown>(
                        value: w,
                        contentPadding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        activeColor: Pa.accent,
                        title: Text(title, style: const TextStyle(fontSize: 14)),
                        subtitle: Text(hint, style: TextStyle(color: Pa.muted, fontSize: 12, height: 1.3)),
                      ),
                  ],
                ),
              ),
            )
          else ...[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SegmentedButton<WhenDown>(
                key: ValueKey('group-when-down-${group.id}'),
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  backgroundColor: Pa.card,
                  foregroundColor: Pa.text2,
                  selectedBackgroundColor: Pa.accentSurface,
                  selectedForegroundColor: Pa.accent,
                  side: BorderSide(color: Pa.lineStrong),
                ),
                segments: [
                  ButtonSegment(value: WhenDown.next, label: Text(l.groupWhenDownNext)),
                  ButtonSegment(value: WhenDown.wait, label: Text(l.groupWhenDownWait)),
                ],
                selected: {group.whenDown},
                onSelectionChanged: (s) => onWhenDown(s.first),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              group.whenDown == WhenDown.wait ? l.groupWhenDownWaitHint : l.groupWhenDownNextHint,
              style: TextStyle(color: Pa.muted, fontSize: 12, height: 1.3),
            ),
          ],
          const SizedBox(height: 8),
          if (routes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(l.groupEmpty, style: TextStyle(color: Pa.muted, fontSize: 13)),
            )
          else
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderItem: _reorder,
              children: [
                for (final (i, r) in routes.indexed)
                  _RouteLine(
                    key: ValueKey(r.id),
                    index: i,
                    route: r,
                    draggable: routes.length > 1,
                    targets: others,
                    labelOf: labelOf,
                    onMove: onMove,
                    leave: true,
                    onUp: i == 0 ? null : () => _reorder(i, i - 1),
                    onDown: i == routes.length - 1 ? null : () => _reorder(i, i + 1),
                  ),
              ],
            ),
          if (missing > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(l.groupMissing(missing), style: TextStyle(color: Pa.muted, fontSize: 12)),
            ),
        ],
      ),
    );
  }
}

/// The routes in no group: each can be put into one.
class _LooseRoutes extends StatelessWidget {
  const _LooseRoutes({required this.routes, required this.groups, required this.labelOf, required this.onMove});
  final List<RouteInfo> routes;
  final List<RouteGroup> groups;
  final String Function(RouteGroup) labelOf;
  final void Function(String route, String group) onMove;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 6, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Pa.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.groupsUngrouped, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          const SizedBox(height: 2),
          Text(l.groupsUngroupedHint, style: TextStyle(color: Pa.muted, fontSize: 12, height: 1.3)),
          const SizedBox(height: 6),
          for (final (i, r) in routes.indexed)
            _RouteLine(
              key: ValueKey(r.id),
              index: i,
              route: r,
              draggable: false,
              targets: groups,
              labelOf: labelOf,
              onMove: onMove,
              leave: false,
            ),
        ],
      ),
    );
  }
}

/// A route in the editor: its handle (inside a group), its name and a menu
/// that moves it to another group or out of its own ([leave]).
class _RouteLine extends StatelessWidget {
  const _RouteLine({
    super.key,
    required this.index,
    required this.route,
    required this.draggable,
    required this.targets,
    required this.labelOf,
    required this.onMove,
    required this.leave,
    this.onUp,
    this.onDown,
  });

  /// One place up or down in the group: what dragging does, for the keyboard
  /// and a screen reader.
  final VoidCallback? onUp;
  final VoidCallback? onDown;
  final int index;
  final RouteInfo route;
  final bool draggable;
  final List<RouteGroup> targets;
  final String Function(RouteGroup) labelOf;
  final void Function(String route, String group) onMove;
  final bool leave;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final handle = Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: Icon(Icons.drag_indicator_rounded, size: 18, color: draggable ? Pa.muted : Colors.transparent),
    );
    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 1),
        child: Row(
          children: [
            if (leave)
              draggable
                  ? ReorderableDragStartListener(
                      index: index,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.grab,
                        child: Tooltip(message: l.routesDragHint, child: handle),
                      ),
                    )
                  : handle,
            SizedBox(
              width: 22,
              child: Text('${index + 1}', style: TextStyle(color: Pa.muted, fontSize: 12.5)),
            ),
            Expanded(
              child: Text(
                route.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13.5),
              ),
            ),
            PopupMenuButton<String>(
              key: ValueKey('route-move-${route.id}'),
              tooltip: l.groupMoveRoute,
              enabled: leave || targets.isNotEmpty,
              color: Pa.popover,
              padding: EdgeInsets.zero,
              style: IconButton.styleFrom(
                minimumSize: layoutWidth(context) < 600 ? const Size(48, 48) : const Size(32, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: Icon(Icons.drive_file_move_outline, size: 18, color: Pa.text2),
              // Places in the group, which no group's id looks like.
              onSelected: (g) => switch (g) {
                '#up' => onUp?.call(),
                '#down' => onDown?.call(),
                _ => onMove(route.id, g),
              },
              itemBuilder: (_) => [
                if (onUp != null) PopupMenuItem(value: '#up', child: Text(l.routeMoveUp)),
                if (onDown != null) PopupMenuItem(value: '#down', child: Text(l.routeMoveDown)),
                if ((onUp != null || onDown != null) && targets.isNotEmpty) const PopupMenuDivider(),
                for (final g in targets)
                  PopupMenuItem(
                    value: g.id,
                    child: Text(
                      l.groupMoveTo(groupName(g.copyWith(label: labelOf(g)), l)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                if (leave) PopupMenuItem(value: '', child: Text(l.groupTakeOut)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

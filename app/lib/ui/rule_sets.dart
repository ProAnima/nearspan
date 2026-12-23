import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../core/rule_set_files.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'dialogs.dart';

/// Words for a refused rule set: the core's codes (core/contract
/// rulesets.go) and the app's own for files it could not read.
String setErrorText(AppLocalizations l, String code, {String entry = '', String? message}) => switch (code) {
  'set_name' => l.errSetName,
  'set_action' => l.errSetAction,
  'set_empty' => l.setEmptyEntries,
  'set_domain' || 'set_ip' || 'set_app' => l.errSetEntry(entry),
  'set_entries' => l.setTooMany(maxRuleSetEntries),
  'set_limit' => l.errSetLimit(200),
  'set_total' => l.errSetTotal(50000),
  'set_id' => l.errSetId,
  'set_schema' => l.errSetSchema,
  'set_duplicate' => l.errSetDuplicate,
  'set_not_found' => l.errSetNotFound,
  'set_relay_gone' => l.errSetRelayGone,
  'too_large' => l.errSetFileTooLarge,
  'unreadable' => l.errSetFileUnreadable,
  'json' => l.errSetFileJson,
  _ => errorText(l, code, message),
};

/// What an import came to, without the parts that would say 0.
String setImportSummary(AppLocalizations l, RuleSetImportReport r) => [
  if (r.added.isNotEmpty || (r.updated.isEmpty && r.skipped.isEmpty)) l.setImportAddedPart(r.added.length),
  if (r.updated.isNotEmpty) l.setImportReplacedPart(r.updated.length),
  if (r.skipped.isNotEmpty) l.setImportSkippedPart(r.skipped.length),
].join(' ');

/// The three actions of a rule or a set, side by side while they fit at
/// the user's text size; one under another when they do not, never shrunk
/// to an unreadable size.
class RuleActionChoice extends StatelessWidget {
  const RuleActionChoice({super.key, required this.value, required this.onChanged});
  final RuleAction value;
  final ValueChanged<RuleAction> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final look = actionStyle(l, value);
    return LayoutBuilder(
      builder: (context, c) {
        // The words as the button writes them (theme.dart).
        final style = (Theme.of(context).textTheme.labelLarge ?? const TextStyle()).copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w700,
        );
        var widest = 0.0;
        for (final a in RuleAction.values) {
          final painter = TextPainter(
            text: TextSpan(text: actionStyle(l, a).label, style: style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 1,
          )..layout();
          widest = math.max(widest, painter.width);
          painter.dispose();
        }
        // The segments share one width: the widest label and its padding.
        final needed = RuleAction.values.length * (widest + 26) + 2;
        // A little short of room (a phone): slightly smaller words with less
        // room around them, rather than three lines for three words.
        final tight = needed > c.maxWidth;
        final vertical = tight && RuleAction.values.length * (widest * 13 / 14 + 18) + 2 > c.maxWidth;
        // On a phone the control is as wide as the field and the button.
        final fill = !vertical && c.maxWidth.isFinite && layoutWidth(context, c.maxWidth) < 400;
        final button = SegmentedButton<RuleAction>(
          key: const Key('rule-action'),
          direction: vertical ? Axis.vertical : Axis.horizontal,
          expandedInsets: fill ? EdgeInsets.zero : null,
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            backgroundColor: Pa.well,
            foregroundColor: Pa.text2,
            selectedBackgroundColor: look.bg,
            selectedForegroundColor: look.fg,
            side: BorderSide(color: Pa.lineStrong),
            textStyle: tight && !vertical ? style.copyWith(fontSize: 13) : null,
            padding: tight && !vertical ? const EdgeInsets.symmetric(horizontal: 8) : null,
            // One under another: a list's corners, the whole width.
            shape: vertical ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)) : null,
          ),
          segments: [
            for (final a in RuleAction.values) ButtonSegment(value: a, label: Text(actionStyle(l, a).label)),
          ],
          selected: {value},
          onSelectionChanged: (s) => onChanged(s.first),
        );
        return vertical && c.maxWidth.isFinite ? SizedBox(width: c.maxWidth, child: button) : button;
      },
    );
  }
}

/// The sets on the exceptions screen: the user's own (made here or
/// imported, changed and deleted here) and the relay's (switched and given a
/// route here, but changed only on the relay; they can be copied to own
/// sets). Import and export pass own sets around as files.
class RuleSetsSection extends StatefulWidget {
  const RuleSetsSection({super.key, required this.state});
  final AppState state;

  @override
  State<RuleSetsSection> createState() => _RuleSetsSectionState();
}

class _RuleSetsSectionState extends State<RuleSetsSection> {
  AppState get state => widget.state;

  /// What an import, export or copy came to: a message at the bottom of the
  /// screen, where a phone shows it whatever is scrolled into view, and
  /// which goes by itself.
  void _say(String text, {bool failed = false}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(text, key: const Key('sets-feedback'), style: failed ? TextStyle(color: Pa.critical) : null),
        duration: Duration(seconds: failed ? 8 : 5),
        showCloseIcon: failed,
      ),
    );
  }

  String _stateError(AppLocalizations l) =>
      setErrorText(l, state.errorCode, entry: state.errorEntry, message: state.error);

  Future<void> _import() async {
    final l = AppLocalizations.of(context);
    final List<SetFileRead>? read;
    try {
      read = await RuleSetIo.instance.pickImport(allFiles: l.fileTypeAll);
    } on Object catch (e) {
      _say(l.errGeneric('$e'), failed: true);
      return;
    }
    if (read == null || !mounted) return;
    final good = [
      for (final r in read)
        if (r.set != null) (file: r.file, set: r.set!),
    ];
    final skipped = [
      for (final r in read)
        if (r.set == null) (file: r.file, code: r.code, entry: ''),
    ];
    if (good.isEmpty && skipped.isEmpty) {
      _say(l.setImportNone, failed: true);
      return;
    }
    var report = const RuleSetImportReport();
    if (good.isNotEmpty) {
      // A dry run first: sets that would be replaced are named, and the user
      // says yes once.
      final dry = await state.importRuleSets(good, dryRun: true);
      if (!mounted) return;
      if (dry == null) {
        _say(_stateError(l), failed: true);
        return;
      }
      if (dry.updated.isNotEmpty && !await _confirmReplace(dry.updated)) return;
      final done = await state.importRuleSets(good);
      if (!mounted) return;
      if (done == null) {
        _say(_stateError(l), failed: true);
        return;
      }
      report = done;
    }
    report = report.withSkipped(skipped);
    // With files skipped, the window that names them says the rest too.
    if (report.skipped.isEmpty) {
      _say(setImportSummary(l, report));
    } else if (mounted) {
      await _showSkipped(report);
    }
  }

  Future<bool> _confirmReplace(List<ImportedSet> updated) async {
    final l = AppLocalizations.of(context);
    final ok = await showPaDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Pa.card,
        title: Text(l.setImportConfirmTitle),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.setImportConfirmBody),
                const SizedBox(height: 8),
                for (final u in updated)
                  Text('• ${u.name}  (${u.file})', style: TextStyle(color: Pa.text2, fontSize: 14)),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l.back)),
          FilledButton(
            key: const Key('set-import-replace'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.setImportReplace),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _showSkipped(RuleSetImportReport report) {
    final l = AppLocalizations.of(context);
    return showPaDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Pa.card,
        title: Text(l.setImport),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(setImportSummary(l, report)),
                const SizedBox(height: 10),
                for (final s in report.skipped)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: s.file,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          TextSpan(
                            text: ' — ${setErrorText(l, s.code, entry: s.entry)}',
                            style: TextStyle(color: Pa.text2),
                          ),
                        ],
                      ),
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.close))],
      ),
    );
  }

  Future<void> _export() async {
    final l = AppLocalizations.of(context);
    final sets = await state.ownRuleSets();
    if (!mounted) return;
    if (sets == null) {
      _say(_stateError(l), failed: true);
      return;
    }
    try {
      final written = await RuleSetIo.instance.export(sets);
      if (written != null) {
        _say(
          written.folder.isEmpty ? l.setExportDone(written.count) : l.setExportDoneIn(written.count, written.folder),
        );
      }
    } on Object catch (e) {
      _say(l.errGeneric('$e'), failed: true);
    }
  }

  Future<void> _copy(RuleSetInfo s) async {
    final l = AppLocalizations.of(context);
    final copy = await state.copyRuleSet(s.id);
    if (copy == null) {
      _say(_stateError(l), failed: true);
    } else {
      _say(l.setCopied(copy.name));
    }
  }

  Future<void> _delete(RuleSetInfo s) async {
    final l = AppLocalizations.of(context);
    final ok = await showPaDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Pa.card,
        title: Text(l.setDeleteTitle(s.label)),
        scrollable: true,
        content: Text(l.setDeleteBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l.back)),
          FilledButton(
            key: const Key('set-delete-confirm'),
            style: FilledButton.styleFrom(backgroundColor: Pa.critical),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.setDelete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (!await state.deleteRuleSet(s.id)) _say(_stateError(l), failed: true);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final sets = state.status?.ruleSets ?? const <RuleSetInfo>[];
    final own = sets.where((s) => s.own).toList();
    final relay = sets.where((s) => !s.own).toList();
    final busy = state.busy;
    final newButton = FilledButton.icon(
      key: const Key('set-new'),
      onPressed: busy ? null : () => showRuleSetEditor(context, state),
      icon: const Icon(Icons.add_rounded, size: 18),
      label: Text(l.setNew),
    );
    final importButton = OutlinedButton.icon(
      key: const Key('set-import'),
      onPressed: busy ? null : _import,
      icon: const Icon(Icons.file_download_outlined, size: 18),
      label: Text(l.setImport),
    );
    final exportButton = OutlinedButton.icon(
      key: const Key('set-export'),
      onPressed: busy || own.isEmpty ? null : _export,
      icon: const Icon(Icons.file_upload_outlined, size: 18),
      label: Text(l.setExport),
    );
    final candidates = state.status?.allRoutes ?? const <RouteInfo>[];
    final pickable = (state.status?.serviceRoutes.isNotEmpty ?? false) || candidates.length > 1;

    // A grid of equal columns; the cards of a row share their height, so the
    // switches, the lines and the actions of a row line up.
    Widget cards(List<RuleSetInfo> list) => LayoutBuilder(
      builder: (context, c) {
        const gap = 14.0;
        final min = 340 * textScaleOf(context);
        final columns = ((c.maxWidth + gap) / (min + gap)).floor().clamp(1, 4);
        Widget card(RuleSetInfo s) => _SetCard(
          set: s,
          state: state,
          routes: candidates,
          pickable: pickable,
          onEdit: () => showRuleSetEditor(context, state, set: s),
          onDelete: () => _delete(s),
          onCopy: () => _copy(s),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < list.length; i += columns) ...[
              if (i > 0) const SizedBox(height: gap),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = i; j < i + columns; j++) ...[
                      if (j > i) const SizedBox(width: gap),
                      Expanded(child: j < list.length ? card(list[j]) : const SizedBox()),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );

    Widget subheading(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(color: Pa.text2, fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
    );

    return LayoutBuilder(
      builder: (context, c) {
        // On a phone the title keeps its line, "New set" takes the whole
        // width and import and export share the next one.
        final narrow = layoutWidth(context, c.maxWidth) < 600;
        final fileButtons = LayoutBuilder(
          builder: (context, c) => layoutWidth(context, c.maxWidth) >= 300
              ? Row(
                  children: [
                    Expanded(child: importButton),
                    const SizedBox(width: 8),
                    Expanded(child: exportButton),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [importButton, const SizedBox(height: 8), exportButton],
                ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionTitle(
              l.presetsTitle,
              trailing: sets.isEmpty || narrow
                  ? null
                  : Wrap(spacing: 8, runSpacing: 8, children: [newButton, importButton, exportButton]),
            ),
            if (sets.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(l.setsOrderNote, key: const Key('sets-order'), style: TextStyle(color: Pa.muted, fontSize: 13)),
            ],
            if (sets.isNotEmpty && narrow) ...[
              const SizedBox(height: 12),
              newButton,
              const SizedBox(height: 8),
              fileButtons,
            ],
            const SizedBox(height: 12),
            if (sets.isEmpty)
              PaCard(
                key: const Key('sets-empty'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.setsEmpty, style: TextStyle(color: Pa.text2, fontSize: 14)),
                    const SizedBox(height: 14),
                    Wrap(spacing: 8, runSpacing: 8, children: [newButton, importButton]),
                  ],
                ),
              ),
            // Own sets first: they win over the relay's.
            if (own.isNotEmpty) ...[if (relay.isNotEmpty) subheading(l.setsMine), cards(own)],
            if (own.isNotEmpty && relay.isNotEmpty) const SizedBox(height: 18),
            if (relay.isNotEmpty) ...[subheading(l.setsFromRelay), cards(relay)],
          ],
        );
      },
    );
  }
}

/// One set, laid out the same way for every set: the action's mark, the
/// name (two lines at most) with its action and size, the switch; below a
/// line, where the set comes from, its route (a "through the VPN" set, when
/// there is a route to pick) and its actions: edit and delete for an own
/// set, "copy to mine" for the relay's.
class _SetCard extends StatelessWidget {
  const _SetCard({
    required this.set,
    required this.state,
    required this.routes,
    required this.pickable,
    required this.onEdit,
    required this.onDelete,
    required this.onCopy,
  });
  final RuleSetInfo set;
  final AppState state;

  /// Every route: the picker names the set's route, or says it is gone.
  final List<RouteInfo> routes;

  /// A route is worth picking (one kept for chosen services, or several).
  final bool pickable;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onCopy;

  static IconData actionIcon(RuleAction a) => switch (a) {
    RuleAction.direct => Icons.north_east_rounded,
    RuleAction.proxy => Icons.shield_outlined,
    RuleAction.block => Icons.block_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = set;
    final busy = state.busy;
    final groups = state.settings.routeGroups;
    // A set given a route or group shows it, also one that is gone.
    final routed = s.route.isNotEmpty || s.group.isNotEmpty;
    final picker = s.action == RuleAction.proxy && (pickable || groups.isNotEmpty || routed)
        ? RoutePicker(
            routes: routes,
            value: s.route,
            onChanged: busy ? null : (v) => reported(context, state, () => state.setRuleSetRoute(s.id, v)),
            groups: groups,
            group: s.group,
            onGroup: busy ? null : (g) => reported(context, state, () => state.setRuleSetGroup(s.id, g)),
          )
        : null;
    // The relay's card has a labelled button in its footer: the route goes
    // on a line of its own there too.
    final stacked = textScaleOf(context) > 1.3 || layoutWidth(context) < 600 || !s.own;
    final look = actionStyle(l, s.action);
    final on = s.enabled;
    Widget action(IconData icon, String tip, VoidCallback onTap) => IconButton(
      tooltip: tip,
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, size: 18, color: Pa.text2),
      onPressed: busy ? null : onTap,
    );
    final copy = TextButton.icon(
      key: Key('set-copy-${s.id}'),
      onPressed: busy ? null : onCopy,
      icon: const Icon(Icons.library_add_outlined, size: 18),
      label: Text(l.setCopyShort, maxLines: 2, overflow: TextOverflow.ellipsis),
    );
    final copyBelow = textScaleOf(context) > 1.3;
    return PaCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      borderColor: on ? look.fg.withValues(alpha: 0.45) : Pa.line,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedContainer(
                duration: Pa.motion,
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: on ? look.bg : Pa.well,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(actionIcon(s.action), size: 20, color: on ? look.fg : Pa.off),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: on ? Pa.text : Pa.text2),
                    ),
                    const SizedBox(height: 3),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: look.label,
                            style: TextStyle(color: on ? look.fg : Pa.text2, fontWeight: FontWeight.w600),
                          ),
                          TextSpan(text: ' · ${l.presetCount(s.count)}'),
                        ],
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Pa.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Read out with the set's name: a bare "on" says nothing.
              MergeSemantics(
                child: Semantics(
                  label: s.label,
                  child: Switch(
                    value: on,
                    onChanged: busy ? null : (v) => reported(context, state, () => state.setRuleSet(s.id, v)),
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          const SizedBox(height: 10),
          Divider(height: 1, color: Pa.line),
          const SizedBox(height: 4),
          // On a phone or with a large font the route takes a line of its own.
          if (picker != null && stacked) ...[const SizedBox(height: 6), picker, const SizedBox(height: 2)],
          Row(
            children: [
              Icon(s.own ? Icons.person_outline_rounded : Icons.dns_outlined, size: 16, color: Pa.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  s.own ? l.setMine : l.setFromRelay,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Pa.muted, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
              if (picker != null && !stacked)
                ConstrainedBox(constraints: BoxConstraints(maxWidth: 200 * textScaleOf(context)), child: picker),
              if (s.own) ...[
                action(Icons.edit_outlined, l.setEditTitle, onEdit),
                action(Icons.delete_outline_rounded, l.setDelete, onDelete),
              ] else if (!copyBelow)
                Flush(end: true, child: copy),
            ],
          ),
          // With a large font the button keeps its words on a line of its own.
          if (!s.own && copyBelow) Flush(child: copy),
        ],
      ),
    );
  }
}

/// Opens the editor of an own set: [set] to change, none for a new one. A
/// dialog on a wide screen, a page of its own on a phone. True when saved.
Future<bool> showRuleSetEditor(BuildContext context, AppState state, {RuleSetInfo? set}) async {
  final editor = RuleSetEditor(state: state, set: set);
  if (layoutWidth(context) < 600) {
    return await Navigator.of(
          context,
        ).push<bool>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => editor.asPage())) ??
        false;
  }
  return await showPaDialog<bool>(context: context, builder: (_) => editor) ?? false;
}

/// An own set's name, action (and route, for "through the VPN") and its
/// entries, one per line, with a live count and the lines that are wrong.
/// The core checks everything again when it is saved.
class RuleSetEditor extends StatefulWidget {
  const RuleSetEditor({super.key, required this.state, this.set, this.page = false});
  final AppState state;

  /// The set to change; null makes a new one.
  final RuleSetInfo? set;

  /// Shown as a page of its own (a phone) rather than a dialog.
  final bool page;

  RuleSetEditor asPage() => RuleSetEditor(key: key, state: state, set: set, page: true);

  @override
  State<RuleSetEditor> createState() => _RuleSetEditorState();
}

class _RuleSetEditorState extends State<RuleSetEditor> {
  late final _name = TextEditingController(text: widget.set?.label ?? '');
  final _entries = TextEditingController();
  final _entriesFocus = FocusNode();
  final _problemKey = GlobalKey();
  late RuleAction _action = widget.set?.action ?? RuleAction.direct;
  late String _route = widget.set?.route ?? '';
  late String _group = widget.set?.group ?? '';
  late bool _loading = _editing;
  bool _tried = false;
  String? _error;

  /// The set could not be read: its entries are not known, so there is
  /// nothing to edit and nothing to save over them.
  bool _unread = false;

  /// The set's id once it is stored: a save that went half way (the set, not
  /// its route) goes on with the same set.
  late String _id = widget.set?.id ?? '';

  /// Lines the core refused (an entry it reads differently from the app).
  List<int> _refused = const [];

  /// The text the refused lines were found in: they hold until it changes
  /// (not when a line number moves the cursor).
  String _refusedIn = '';

  bool get _editing => widget.set != null;

  /// The entries as loaded (none for a new set), to tell typed input from none.
  String _loadedEntries = '';

  bool _dirty() =>
      _name.text != (widget.set?.label ?? '') ||
      _action != (widget.set?.action ?? RuleAction.direct) ||
      _route != (widget.set?.route ?? '') ||
      _group != (widget.set?.group ?? '') ||
      (!_loading && _entries.text != _loadedEntries);

  @override
  void initState() {
    super.initState();
    _entries.addListener(() {
      if (_refused.isNotEmpty && _entries.text != _refusedIn) _refused = const [];
      setState(() {});
    });
    _name.addListener(() => setState(() {}));
    // After the first frame: loading tells the app state, which must not
    // change while this editor is being built.
    if (_editing) WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final set = await widget.state.ownRuleSet(widget.set!.id);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _unread = set == null;
      if (set == null) {
        _error = setErrorText(AppLocalizations.of(context), widget.state.errorCode, message: widget.state.error);
      } else {
        _entries.text = _loadedEntries = setText(set);
      }
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _entries.dispose();
    _entriesFocus.dispose();
    super.dispose();
  }

  String? _nameProblem(AppLocalizations l) {
    final name = _name.text.trim();
    if (name.isEmpty) return l.setNameRequired;
    if (name.runes.length > maxRuleSetName) return l.setNameTooLong(maxRuleSetName);
    return null;
  }

  /// The wrong lines, by number from 1: the app's and the core's.
  List<int> _badLines(SetLines lines) => {...lines.badLines, ..._refused}.toList()..sort();

  String? _entriesProblem(AppLocalizations l, SetLines lines) {
    final bad = _badLines(lines);
    if (bad.isNotEmpty) return l.setBadLinesList(bad.length > 1 ? 'yes' : 'no', bad.take(12).join(', '));
    if (lines.count == 0) return l.setEmptyEntries;
    if (lines.count > maxRuleSetEntries) return l.setTooMany(maxRuleSetEntries);
    return null;
  }

  /// Selects line [n] (from 1) of the entries and puts the cursor there.
  void _goToLine(int n) {
    final lines = _entries.text.split('\n');
    if (n < 1 || n > lines.length) return;
    var start = 0;
    for (var i = 0; i < n - 1; i++) {
      start += lines[i].length + 1;
    }
    var end = start + lines[n - 1].length;
    if (end > start && _entries.text[end - 1] == '\r') end--;
    _entriesFocus.requestFocus();
    _entries.selection = TextSelection(baseOffset: start, extentOffset: end);
  }

  /// Brings what is wrong into view (a phone's page may be scrolled away).
  void _showProblem() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final at = _problemKey.currentContext;
      if (at != null && at.mounted) {
        Scrollable.ensureVisible(
          at,
          duration: Pa.motion,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
    });
  }

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    final lines = parseSetLines(_entries.text);
    setState(() {
      _tried = true;
      _error = null;
    });
    if (_nameProblem(l) != null) return;
    if (_entriesProblem(l, lines) != null) {
      _showProblem();
      return;
    }
    final state = widget.state;
    final saved = await state.saveRuleSet(
      OwnRuleSet(name: _name.text.trim(), action: _action, domains: lines.domains, ips: lines.ips, apps: lines.apps),
      id: _id,
    );
    if (!mounted) return;
    if (saved != null) _id = saved.id;
    if (saved == null) {
      setState(() {
        if (state.errorEntry.isNotEmpty) {
          _refused = linesOf(_entries.text, state.errorEntry);
          _refusedIn = _entries.text;
        }
        _error = setErrorText(l, state.errorCode, entry: state.errorEntry, message: state.error);
      });
      _showProblem();
      return;
    }
    // The route is a setting of this device, like a relay's set's.
    final route = _action == RuleAction.proxy ? _route : '';
    final group = _action == RuleAction.proxy && route.isEmpty ? _group : '';
    if (group.isNotEmpty) {
      if (group != (widget.set?.group ?? '')) await state.setRuleSetGroup(saved.id, group);
    } else {
      if (route != (widget.set?.route ?? '') || (widget.set?.group ?? '').isNotEmpty) {
        await state.setRuleSetRoute(saved.id, route);
      }
    }
    if (!mounted) return;
    if (state.actionError != null) {
      // Closing now would pass the set off as routed the way it was asked.
      setState(() => _error = l.setSavedNoRoute(errorText(l, state.errorCode, state.actionError)));
      _showProblem();
      return;
    }
    Navigator.of(context).pop(true);
  }

  /// The wrong lines in words, each number a link to its line; for a line
  /// that is one plain word ("Telegram"), how to write an app or a zone.
  Widget _badLinesText(AppLocalizations l, List<int> bad, SetLines lines) {
    final style = TextStyle(color: Pa.critical, fontSize: 13);
    // The numbers go where the sentence has them, in every language.
    const mark = '\u0000';
    final sentence = l.setBadLinesList(bad.length > 1 ? 'yes' : 'no', mark);
    final cut = sentence.indexOf(mark);
    final shown = bad.take(12).toList();
    Widget link(int n) => Tooltip(
      message: l.setGoToLine('$n'),
      child: InkWell(
        key: Key('set-line-$n'),
        onTap: () => _goToLine(n),
        borderRadius: BorderRadius.circular(4),
        child: Text(
          '$n',
          style: style.copyWith(
            fontWeight: FontWeight.w700,
            decoration: TextDecoration.underline,
            decorationColor: Pa.critical,
          ),
        ),
      ),
    );
    final text = _entries.text.split(RegExp(r'\r\n|\r|\n'));
    final bareAt = lines.badLines.where((n) => n <= text.length && setBareWord(text[n - 1]) != null).firstOrNull;
    final bare = bareAt == null ? null : setBareWord(text[bareAt - 1])!;
    return Column(
      key: const Key('set-problem'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            style: style,
            children: [
              TextSpan(text: cut < 0 ? sentence : sentence.substring(0, cut)),
              if (cut >= 0)
                for (var i = 0; i < shown.length; i++) ...[
                  if (i > 0) const TextSpan(text: ', '),
                  WidgetSpan(
                    alignment: PlaceholderAlignment.baseline,
                    baseline: TextBaseline.alphabetic,
                    child: link(shown[i]),
                  ),
                ],
              if (cut >= 0 && bad.length > shown.length) const TextSpan(text: '…'),
              if (cut >= 0) TextSpan(text: sentence.substring(cut + 1)),
            ],
          ),
        ),
        if (bare != null) ...[
          const SizedBox(height: 4),
          Text(l.setBareWord('$bareAt', bare, bare.toLowerCase()), key: const Key('set-bare-word'), style: style),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => UnsavedGuard(dirty: _dirty, child: _form(context));

  Widget _form(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final busy = widget.state.busy || _loading;
        final lines = parseSetLines(_entries.text);
        final nameProblem = _tried ? _nameProblem(l) : null;
        final problem = _entriesProblem(l, lines);
        final bad = _badLines(lines);
        // Wrong lines are said at once; "empty" only after a try.
        final shownProblem = problem != null && (_tried || bad.isNotEmpty) ? problem : null;
        final candidates = widget.state.status?.allRoutes ?? const <RouteInfo>[];
        final groups = widget.state.settings.routeGroups;
        final pickable =
            (widget.state.status?.serviceRoutes.isNotEmpty ?? false) ||
            candidates.length > 1 ||
            groups.isNotEmpty ||
            _route.isNotEmpty ||
            _group.isNotEmpty;
        final title = _editing ? l.setEditTitle : l.setNew;
        final form = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('set-name'),
              controller: _name,
              autofocus: !_editing,
              maxLength: maxRuleSetName,
              decoration: InputDecoration(labelText: l.setName, errorText: nameProblem, counterText: ''),
            ),
            const SizedBox(height: 14),
            Text(l.setAction, style: TextStyle(color: Pa.text2, fontSize: 13)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                RuleActionChoice(value: _action, onChanged: (a) => setState(() => _action = a)),
                if (_action == RuleAction.proxy && pickable)
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 260),
                    child: RoutePicker(
                      routes: candidates,
                      value: _route,
                      onChanged: (v) => setState(() {
                        _route = v;
                        _group = '';
                      }),
                      groups: groups,
                      group: _group,
                      onGroup: (g) => setState(() {
                        _route = '';
                        _group = g;
                      }),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_unread)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  key: const Key('set-retry'),
                  onPressed: busy
                      ? null
                      : () {
                          setState(() {
                            _loading = true;
                            _unread = false;
                            _error = null;
                          });
                          _load();
                        },
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(l.retry),
                ),
              )
            else
              TextField(
                key: const Key('set-entries'),
                controller: _entries,
                focusNode: _entriesFocus,
                minLines: 6,
                maxLines: widget.page ? 16 : 12,
                keyboardType: TextInputType.multiline,
                autocorrect: false,
                enableSuggestions: false,
                style: const TextStyle(fontSize: 14, height: 1.4),
                decoration: InputDecoration(
                  labelText: l.setEntries,
                  hintText: 'example.com\n*.example.org\n192.0.2.0/24\ncom.example.app',
                  helperText: l.setEntriesHint,
                  helperMaxLines: 3,
                  alignLabelWithHint: true,
                ),
              ),
            if (!_unread) ...[
              const SizedBox(height: 8),
              Text(
                l.setCount(lines.count),
                key: const Key('set-count'),
                style: TextStyle(color: Pa.text2, fontSize: 13),
              ),
            ],
            KeyedSubtree(
              key: _problemKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (shownProblem != null) ...[
                    const SizedBox(height: 6),
                    if (bad.isNotEmpty)
                      _badLinesText(l, bad, lines)
                    else
                      Text(
                        shownProblem,
                        key: const Key('set-problem'),
                        style: TextStyle(color: Pa.critical, fontSize: 13),
                      ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 6),
                    Text(_error!, key: const Key('set-error'), style: TextStyle(color: Pa.critical, fontSize: 13)),
                  ],
                ],
              ),
            ),
          ],
        );
        final saveLabel = Text(_editing ? l.save : l.setCreate);
        if (widget.page) {
          // A text button keeps the title its room on a narrow phone; with a
          // large font the button goes under the form instead.
          final below = textScaleOf(context) > 1.3;
          return Scaffold(
            backgroundColor: Pa.bg,
            appBar: AppBar(
              backgroundColor: Pa.bg,
              title: Text(title),
              actions: [
                if (!below)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: TextButton(key: const Key('set-save'), onPressed: busy || _loading || _unread ? null : _save, child: saveLabel),
                  ),
              ],
            ),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: below
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          form,
                          const SizedBox(height: 16),
                          FilledButton(key: const Key('set-save'), onPressed: busy || _loading || _unread ? null : _save, child: saveLabel),
                        ],
                      )
                    : form,
              ),
            ),
          );
        }
        final padding = FormPadding.of(context);
        return AlertDialog(
          backgroundColor: Pa.card,
          title: Text(title),
          titlePadding: padding.title,
          contentPadding: padding.content,
          actionsPadding: padding.actions,
          content: SizedBox(width: 520, child: SingleChildScrollView(child: form)),
          actions: [
            // Through the guard: typed entries are not thrown away unasked.
            TextButton(onPressed: () => Navigator.of(context).maybePop(), child: Text(l.close)),
            FilledButton(key: const Key('set-save'), onPressed: busy || _loading || _unread ? null : _save, child: saveLabel),
          ],
        );
      },
    );
  }
}

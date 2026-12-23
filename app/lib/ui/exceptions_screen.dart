import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/android_bridge.dart';
import '../core/app_state.dart';
import '../core/models.dart';
import '../core/rule_input.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'dialogs.dart';
import 'rule_sets.dart';

/// Android: app rules are written as package names, and the installed apps
/// can be picked from a list. Tests set it.
@visibleForTesting
bool? debugAndroidRules;
bool get _android => debugAndroidRules ?? Platform.isAndroid;

class ExceptionsScreen extends StatefulWidget {
  const ExceptionsScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ExceptionsScreen> createState() => _ExceptionsScreenState();
}

class _ExceptionsScreenState extends State<ExceptionsScreen> {
  late final _ctrl = DraftController(widget.state, 'exceptions');
  RuleAction _action = RuleAction.direct;

  /// With "through the VPN": the route the new rules name ('' for the
  /// VPN's own route).
  String _route = '';

  /// A group of routes picked instead of a route.
  String _group = '';
  String? _feedback;
  bool _failed = false;

  /// After adding: the pieces that were not recognised and stay in the field.
  String? _leftover;
  late String _fedText = _ctrl.text;

  @override
  void initState() {
    super.initState();
    // What was recognised follows the text; the message goes once the text
    // changes: not on a cursor move, and not when the field is refilled
    // after rules were added.
    _ctrl.addListener(() {
      if (_ctrl.text == _fedText) return;
      _fedText = _ctrl.text;
      setState(() {
        _feedback = null;
        _leftover = null;
      });
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// The first few pieces of [unknown], for a message.
  static String _some(List<String> unknown) {
    final shown = unknown.take(3).join(', ');
    return unknown.length > 3 ? '$shown…' : shown;
  }

  String _detectedText(AppLocalizations l, DetectedRules found) {
    if (_ctrl.text.trim().isEmpty) {
      // An app is a kind only where the VPN can tell apps apart.
      return [if (appRulesWork || _android) l.detectedEmpty, l.smartFieldBulkHint].join('\n');
    }
    if (found.rules.isEmpty) {
      if (_android) return l.detectedNothingAndroid(l.appBypassTitle);
      return appRulesWork ? l.detectedNothing : l.detectedNothingNoApps;
    }
    if (found.rules.length == 1 && found.skipped == 0) {
      final d = found.rules.single;
      return switch (d.kind) {
        RuleKind.domain => l.detectedSite(d.shown),
        RuleKind.ip => l.detectedIp(d.value),
        RuleKind.app => l.detectedApp(d.value),
      };
    }
    final many = l.detectedMany(found.rules.length);
    return found.skipped == 0 ? many : '$many · ${l.detectedSkippedNamed(found.skipped, _some(found.unknown))}';
  }

  Future<void> _add(DetectedRules found) async {
    if (found.rules.isEmpty || widget.state.busy) return;
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final state = widget.state;
    final routes = widget.state.status?.allRoutes ?? const <RouteInfo>[];
    final picked = routes.where((r) => r.id == _route).firstOrNull;
    final route = _action == RuleAction.proxy && picked != null ? _route : '';
    final pickedGroup = widget.state.settings.routeGroups.where((g) => g.id == _group).firstOrNull;
    final group = _action == RuleAction.proxy && route.isEmpty && pickedGroup != null ? _group : '';
    final rules = [
      for (final d in found.rules)
        LocalRule(kind: d.kind, value: d.value, action: _action, route: route, group: group),
    ];
    // The field is free for the next site at once: what is typed while the
    // rules are being saved stays. What was not recognised stays in it too,
    // one piece a line, to be fixed or deleted; nothing typed is thrown
    // away in silence.
    final typed = _ctrl.text;
    _fedText = found.unknown.join('\n');
    final left = _ctrl.text = _fedText;
    await state.addRules(rules);
    final err = state.actionError;
    if (err != null) {
      // Not saved: the text comes back, with what was typed since under it,
      // also into a page that was left or opened anew meanwhile.
      final now = state.drafts['exceptions'] ?? '';
      _fedText = now == left ? typed : '$typed\n$now';
      state.setDraft('exceptions', _fedText);
      if (!mounted) showNote(messenger, errorText(l, state.errorCode, err), failed: true);
    }
    if (!mounted) return;
    // Where the new rules send traffic, with the route or group they name.
    final where = route.isNotEmpty
        ? l.ruleAddedWhereVia(picked!.label)
        : group.isNotEmpty
        ? l.ruleAddedWhereVia(l.groupPickItem(groupName(pickedGroup!, l)))
        : l.ruleAddedWhere(_action.name);
    setState(() {
      _failed = err != null;
      _feedback = err != null
          ? errorText(l, widget.state.errorCode, err)
          : rules.length == 1
          ? l.ruleAddedOne(found.rules.single.shown, where)
          : l.rulesAddedCount(rules.length, where);
      _leftover = err == null && found.unknown.isNotEmpty ? l.rulesLeftInField(found.unknown.join(', ')) : null;
    });
  }

  /// Removes a rule at once and offers it back for a few seconds.
  Future<void> _remove(LocalRule rule) async {
    final l = AppLocalizations.of(context);
    final state = widget.state;
    final messenger = ScaffoldMessenger.of(context);
    final index = state.settings.rules.indexWhere((r) => r.kind == rule.kind && r.value == rule.value);
    final error = await attempt(l, state, () => state.removeRule(rule));
    if (error != null) {
      showNote(messenger, error, failed: true);
      return;
    }
    if (!mounted) return;
    showNote(
      messenger,
      l.ruleRemoved,
      action: SnackBarAction(
        key: const Key('rule-undo'),
        label: l.ruleRemovedUndo,
        onPressed: () async {
          final error = await attempt(l, state, () => state.insertRule(rule, index));
          if (error != null) showNote(messenger, error, failed: true);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = widget.state;
    final detected = detectRules(_ctrl.text, apps: appRulesWork);
    final nothing = detected.rules.isEmpty;
    final rules = state.settings.rules;
    // A route is worth picking once there is one kept for chosen services
    // (a bought proxy) or more than one route at all.
    final candidates = state.status?.allRoutes ?? const <RouteInfo>[];
    final groups = state.settings.routeGroups;
    final pickable = (state.status?.serviceRoutes.isNotEmpty ?? false) || candidates.length > 1 || groups.isNotEmpty;
    final known = state.status != null;

    /// The pill of a rule: its action, or the route or group it names; one
    /// that is gone is said, not passed off as the VPN's own route.
    ({String text, bool gone}) pill(LocalRule r) {
      final look = actionStyle(l, r.action);
      if (r.action != RuleAction.proxy) return (text: look.label, gone: false);
      if (r.route.isNotEmpty) {
        final route = candidates.where((c) => c.id == r.route).firstOrNull;
        if (route != null) return (text: l.ruleVia(route.label), gone: false);
        return known ? (text: '${look.label} · ${l.ruleRouteGone}', gone: true) : (text: look.label, gone: false);
      }
      if (r.group.isNotEmpty) {
        final g = groups.where((g) => g.id == r.group).firstOrNull;
        if (g != null) return (text: l.ruleVia(groupName(g, l)), gone: false);
        return (text: '${look.label} · ${l.ruleGroupGone}', gone: true);
      }
      return (text: look.label, gone: false);
    }

    // The mode of this session matters only while the VPN is on.
    final mode = state.status?.active == true ? state.status!.quickMode : 'rules';
    final unknownShown = (nothing || detected.skipped > 0) && _ctrl.text.trim().isNotEmpty;

    return ListView(
      padding: pagePadding(context),
      children: [
        PageHeader(title: l.navExceptions, subtitle: l.exceptionsSubtitle),
        const SizedBox(height: Pa.headerGap),
        // The quick mode of this session sets rules and sets aside: say so
        // here, where they are made, with the way back.
        if (mode != 'rules') ...[
          PaCard(
            key: const Key('exceptions-mode'),
            color: Pa.warningSurface,
            borderColor: Pa.warning.withValues(alpha: 0.4),
            child: NoticeRow(
              icon: Icons.info_outline_rounded,
              color: Pa.warning,
              text: l.exceptionsModeOff(mode == 'global' ? l.modeGlobal : l.modeDirect),
              action: OutlinedButton(
                key: const Key('exceptions-mode-rules'),
                onPressed: state.busy ? null : () => reported(context, state, () => state.setQuickMode('rules')),
                child: Text(l.exceptionsModeBack(l.modeRules)),
              ),
            ),
          ),
          const SizedBox(height: Pa.gap),
        ],
        PaCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.smartFieldLabel, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              const SizedBox(height: 14),
              // Enter adds, Shift+Enter starts a new line; a pasted list keeps
              // its line breaks.
              CallbackShortcuts(
                bindings: {const SingleActivator(LogicalKeyboardKey.enter): () => _add(detected)},
                child: TextField(
                  controller: _ctrl,
                  style: const TextStyle(fontSize: 16),
                  minLines: 1,
                  maxLines: 5,
                  keyboardType: TextInputType.multiline,
                  autocorrect: false,
                  decoration: InputDecoration(
                    hintText: _android
                        ? l.smartFieldHintAndroid
                        : (appRulesWork ? l.smartFieldHint : l.smartFieldHintNoApps),
                    hintMaxLines: 2,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              // What can be typed, or what the typed text was read as.
              Text(
                _detectedText(l, detected),
                key: const Key('exceptions-detected'),
                style: TextStyle(color: unknownShown ? Pa.critical : Pa.muted, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 14),
              _RuleControls(
                children: [
                  RuleActionChoice(value: _action, onChanged: (a) => setState(() => _action = a)),
                  if (_action == RuleAction.proxy && pickable)
                    RoutePicker(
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
                  FilledButton(
                    key: const Key('exceptions-add'),
                    onPressed: nothing || state.busy ? null : () => _add(detected),
                    child: Text(l.add),
                  ),
                ],
              ),
              if (_feedback != null) ...[
                const SizedBox(height: 10),
                Text(
                  _feedback!,
                  key: const Key('exceptions-feedback'),
                  style: TextStyle(color: _failed ? Pa.critical : Pa.success, fontSize: 14),
                ),
              ],
              if (_leftover != null) ...[
                const SizedBox(height: 4),
                Text(
                  _leftover!,
                  key: const Key('exceptions-leftover'),
                  style: TextStyle(color: Pa.warning, fontSize: 14),
                ),
              ],
            ],
          ),
        ),
        // In the order they apply: the user's rules first, then the sets.
        const SizedBox(height: Pa.gap),
        PaCard(
          key: const Key('exceptions-rules'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(l.yourRules),
              const SizedBox(height: 8),
              if (rules.isEmpty) Text(l.noRules, style: TextStyle(color: Pa.muted)),
              for (final r in rules)
                _RuleRow(
                  rule: r,
                  pill: pill(r),
                  onRemove: state.busy ? null : () => _remove(r),
                  last: r == rules.last,
                ),
            ],
          ),
        ),
        if (_android) ...[const SizedBox(height: Pa.gap), _AppBypassCard(state: state)],
        const SizedBox(height: Pa.gap),
        RuleSetsSection(state: state),
      ],
    );
  }
}

/// What to do with what was typed, and Add: side by side while there is
/// room; on a phone one under another, each as wide as the field above.
class _RuleControls extends StatelessWidget {
  const _RuleControls({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      if (layoutWidth(context, c.maxWidth) < 480) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, child) in children.indexed) ...[if (i > 0) SizedBox(height: rowGap(context, 10) + 4), child],
          ],
        );
      }
      return Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final child in children) ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: child),
        ],
      );
    },
  );
}

/// One of the user's rules: a table row when there is room; on a phone the
/// value keeps the whole width and its kind and action go under it.
class _RuleRow extends StatelessWidget {
  const _RuleRow({required this.rule, required this.pill, required this.onRemove, required this.last});
  final LocalRule rule;

  /// No line under the last rule: there is nothing to part it from.
  final bool last;
  final VoidCallback? onRemove;

  /// The action, or the route or group the rule names (or that it is gone).
  final ({String text, bool gone}) pill;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final style = actionStyle(l, rule.action);
    final shown = DetectedRule(rule.kind, rule.value).shown;
    final kind = Text(switch (rule.kind) {
      RuleKind.domain => l.kindSite,
      RuleKind.ip => l.kindIp,
      RuleKind.app => l.kindApp,
    }, style: TextStyle(color: Pa.muted, fontSize: 12));
    final value = Text(shown, style: const TextStyle(fontWeight: FontWeight.w500));
    // Two lines: a long route's name wraps rather than losing its end.
    final label = Pill(
      pill.text,
      fg: pill.gone ? Pa.warning : style.fg,
      bg: pill.gone ? Pa.warningSurface : style.bg,
      maxLines: 2,
    );
    final remove = IconButton(
      tooltip: l.removeRule(shown),
      visualDensity: VisualDensity.compact,
      icon: Icon(Icons.close_rounded, size: 18, color: Pa.muted),
      onPressed: onRemove,
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: Pa.line)),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          if (layoutWidth(context, c.maxWidth) < 460) {
            return Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        value,
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [label, kind],
                        ),
                      ],
                    ),
                  ),
                ),
                remove,
              ],
            );
          }
          return Row(
            children: [
              SizedBox(width: 96 * textScaleOf(context), child: kind),
              Expanded(child: value),
              const SizedBox(width: 8),
              Flexible(
                child: Align(alignment: AlignmentDirectional.centerEnd, child: label),
              ),
              const SizedBox(width: 4),
              remove,
            ],
          );
        },
      ),
    );
  }
}

/// Android: apps left out of the VPN altogether. Android tells every app
/// inside a VPN that its network is a VPN, whatever route its traffic takes,
/// and some apps refuse to work then; an app left out sees the real network.
/// None is left out unless the user picks it here, in a "direct" rule or in
/// a "direct" set.
class _AppBypassCard extends StatelessWidget {
  const _AppBypassCard({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final own = state.settings.rules.where((r) => r.kind == RuleKind.app && r.action == RuleAction.direct).length;
    return PaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.appBypassTitle),
          const SizedBox(height: 6),
          Text(l.appBypassBody, style: TextStyle(color: Pa.text2, fontSize: 14)),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              key: const Key('app-bypass-pick'),
              onPressed: () => showPaDialog<void>(
                context: context,
                builder: (_) => AppBypassPicker(state: state),
              ),
              icon: const Icon(Icons.apps_rounded, size: 18),
              label: Text(own == 0 ? l.appBypassPick : '${l.appBypassPick} · $own'),
            ),
          ),
        ],
      ),
    );
  }
}

/// The installed apps (Android); tests replace them.
@visibleForTesting
Future<List<({String package, String label})>> Function() installedApps = AndroidBridge.installedApps;

/// Installed apps with a switch each: on means "outside the VPN" (a direct
/// app rule). An app a switched-on "direct" set of the user's holds is
/// outside already: its switch is on and fixed, and says which set. The
/// apps outside come first.
@visibleForTesting
class AppBypassPicker extends StatefulWidget {
  const AppBypassPicker({super.key, required this.state});
  final AppState state;

  @override
  State<AppBypassPicker> createState() => _AppBypassPickerState();
}

class _AppBypassPickerState extends State<AppBypassPicker> {
  List<({String package, String label})>? _apps;
  String _query = '';

  /// The list of apps could not be read.
  bool _unread = false;

  /// Why the last switch could not be turned.
  String? _error;

  /// The apps outside the VPN when the window opened: they stay on top, so
  /// a switch does not jump away under the finger.
  Set<String> _firstOut = const {};

  /// Apps and package prefixes ("com.example.") of the user's switched-on
  /// "direct" sets, by the set's name. The relay's sets do not list their
  /// entries to the app, so they are not shown here.
  Map<String, String> _fromSets = const {};

  @override
  void initState() {
    super.initState();
    _read();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSets());
  }

  Future<void> _read() async {
    final List<({String package, String label})> apps;
    try {
      apps = await installedApps();
    } on Object {
      if (mounted) setState(() => _unread = true);
      return;
    }
    if (!mounted) return;
    setState(() {
      _apps = apps;
      _firstOut = {
        for (final a in apps)
          if (_directRule(a.package) != null || _setOf(a.package) != null) a.package,
      };
    });
  }

  /// Turns a switch and says in the window why it could not.
  Future<void> _change(Future<void> Function() action) async {
    final error = await attempt(AppLocalizations.of(context), widget.state, action);
    if (mounted) setState(() => _error = error);
  }

  Future<void> _loadSets() async {
    final state = widget.state;
    final on = {
      for (final s in state.status?.ruleSets ?? const <RuleSetInfo>[])
        if (s.own && s.enabled && s.action == RuleAction.direct) s.id,
    };
    if (on.isEmpty) return;
    final sets = await state.ownRuleSets();
    if (!mounted || sets == null) return;
    setState(() {
      _fromSets = {
        for (final s in sets)
          if (on.contains(s.id))
            for (final app in s.apps) (app.endsWith('.*') ? app.substring(0, app.length - 1) : app): s.name,
      };
      final apps = _apps;
      if (apps != null) _firstOut = {..._firstOut, for (final a in apps) if (_setOf(a.package) != null) a.package};
    });
  }

  LocalRule? _directRule(String package) => widget.state.settings.rules
      .where((r) => r.kind == RuleKind.app && r.value == package && r.action == RuleAction.direct)
      .firstOrNull;

  /// The name of the set that holds [package], or null.
  String? _setOf(String package) {
    for (final e in _fromSets.entries) {
      if (e.key.endsWith('.') ? package.startsWith(e.key) : package == e.key) return e.value;
    }
    return null;
  }

  /// Leaves an app out of the VPN; an app with a rule of another action
  /// (blocked, through the VPN) is asked about first.
  Future<void> _turnOn(({String package, String label}) app) async {
    final l = AppLocalizations.of(context);
    final state = widget.state;
    final other = state.settings.rules
        .where((r) => r.kind == RuleKind.app && r.value == app.package && r.action != RuleAction.direct)
        .firstOrNull;
    if (other != null) {
      final ok = await showPaDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          key: const Key('app-bypass-replace'),
          backgroundColor: Pa.card,
          title: Text(l.appBypassReplaceTitle(app.label)),
          scrollable: true,
          content: Text(l.appBypassReplaceBody(actionStyle(l, other.action).label)),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l.back)),
            FilledButton(
              key: const Key('app-bypass-replace-ok'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l.appBypassReplace),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    await _change(() => state.addRule(LocalRule(kind: RuleKind.app, value: app.package, action: RuleAction.direct)));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = widget.state;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final q = _query.trim().toLowerCase();
        final apps =
            (_apps ?? const [])
                .where((a) => q.isEmpty || a.label.toLowerCase().contains(q) || a.package.toLowerCase().contains(q))
                .toList()
              ..sort((a, b) {
                final out = (_firstOut.contains(a.package) ? 0 : 1) - (_firstOut.contains(b.package) ? 0 : 1);
                return out != 0 ? out : a.label.toLowerCase().compareTo(b.label.toLowerCase());
              });
        final padding = FormPadding.of(context);
        return AlertDialog(
          backgroundColor: Pa.card,
          title: Text(l.appBypassPick),
          insetPadding: padding.inset,
          titlePadding: padding.title,
          contentPadding: padding.content,
          actionsPadding: padding.actions,
          content: SizedBox(
            width: 420,
            height: 460,
            child: Column(
              children: [
                TextField(
                  decoration: InputDecoration(
                    hintText: l.appBypassSearch,
                    prefixIcon: const Icon(Icons.search_rounded),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: _unread
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(l.appsReadFailed, textAlign: TextAlign.center, style: TextStyle(color: Pa.critical)),
                              const SizedBox(height: 12),
                              OutlinedButton(
                                key: const Key('app-bypass-retry'),
                                onPressed: () {
                                  setState(() => _unread = false);
                                  _read();
                                },
                                child: Text(l.retry),
                              ),
                            ],
                          ),
                        )
                      : _apps == null
                      ? const Center(child: CircularProgressIndicator())
                      : apps.isEmpty && q.isNotEmpty
                      ? Center(
                          child: Text(
                            l.devicesNoMatch(_query.trim()),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Pa.text2),
                          ),
                        )
                      : ListView.builder(
                          itemCount: apps.length,
                          itemBuilder: (context, i) {
                            final a = apps[i];
                            final rule = _directRule(a.package);
                            final set = _setOf(a.package);
                            return SwitchListTile(
                              key: Key('app-${a.package}'),
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(a.label, overflow: TextOverflow.ellipsis),
                              subtitle: Text(
                                set == null ? a.package : '${a.package}\n${l.appBypassFromSet(set)}',
                                maxLines: set == null ? 1 : 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: Pa.muted, fontSize: 12),
                              ),
                              value: rule != null || set != null,
                              onChanged: state.busy || (set != null && rule == null)
                                  ? null
                                  : (v) => v ? _turnOn(a) : _change(() => state.removeRule(rule!)),
                            );
                          },
                        ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _error!,
                      key: const Key('app-bypass-error'),
                      style: TextStyle(color: Pa.critical, fontSize: 13),
                    ),
                  ),
              ],
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.close))],
        );
      },
    );
  }
}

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

class ExceptionsScreen extends StatefulWidget {
  const ExceptionsScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ExceptionsScreen> createState() => _ExceptionsScreenState();
}

class _ExceptionsScreenState extends State<ExceptionsScreen> {
  final _ctrl = TextEditingController();
  RuleAction _action = RuleAction.direct;

  /// With "through the VPN": the route the new rules name ('' for the
  /// VPN's own route).
  String _route = '';

  /// A group of routes picked instead of a route.
  String _group = '';
  String? _feedback;
  bool _failed = false;
  String _fedText = '';

  @override
  void initState() {
    super.initState();
    // What was recognised follows the text; the message goes once the text
    // changes: not on a cursor move, and not when the field is cleared after
    // a rule was added.
    _ctrl.addListener(() {
      if (_ctrl.text == _fedText) return;
      _fedText = _ctrl.text;
      setState(() => _feedback = null);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  String _detectedText(AppLocalizations l, DetectedRules found) {
    if (_ctrl.text.trim().isEmpty) return l.detectedEmpty;
    if (found.rules.isEmpty) return l.detectedNothing;
    if (found.rules.length == 1 && found.skipped == 0) {
      final d = found.rules.single;
      return switch (d.kind) {
        RuleKind.domain => l.detectedSite(d.value),
        RuleKind.ip => l.detectedIp(d.value),
        RuleKind.app => l.detectedApp(d.value),
      };
    }
    final many = l.detectedMany(found.rules.length);
    return found.skipped == 0 ? many : '$many · ${l.detectedSkipped(found.skipped)}';
  }

  Future<void> _add(DetectedRules found) async {
    if (found.rules.isEmpty || widget.state.busy) return;
    final l = AppLocalizations.of(context);
    final known = widget.state.status?.allRoutes.any((r) => r.id == _route) ?? false;
    final route = _action == RuleAction.proxy && known ? _route : '';
    final knownGroup = widget.state.settings.routeGroups.any((g) => g.id == _group);
    final group = _action == RuleAction.proxy && route.isEmpty && knownGroup ? _group : '';
    final rules = [
      for (final d in found.rules)
        LocalRule(kind: d.kind, value: d.value, action: _action, route: route, group: group),
    ];
    await widget.state.addRules(rules);
    if (!mounted) return;
    final err = widget.state.actionError;
    final action = actionStyle(l, _action).label.toLowerCase();
    if (err == null) {
      _fedText = '';
      _ctrl.clear();
    }
    setState(() {
      _failed = err != null;
      _feedback = err != null
          ? errorText(l, widget.state.errorCode, err)
          : (rules.length == 1 ? l.ruleAdded(rules.single.value, action) : l.rulesAdded(rules.length, action));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = widget.state;
    final detected = detectRules(_ctrl.text);
    final nothing = detected.rules.isEmpty;
    final rules = state.settings.rules;
    // A route is worth picking once there is one kept for chosen services
    // (a bought proxy) or more than one route at all.
    final candidates = state.status?.allRoutes ?? const <RouteInfo>[];
    final groups = state.settings.routeGroups;
    final pickable = (state.status?.serviceRoutes.isNotEmpty ?? false) || candidates.length > 1 || groups.isNotEmpty;
    String? via(LocalRule r) {
      if (r.route.isNotEmpty) return candidates.where((c) => c.id == r.route).firstOrNull?.label;
      if (r.group.isEmpty || r.action != RuleAction.proxy) return null;
      final g = groups.where((g) => g.id == r.group).firstOrNull;
      return g == null ? null : groupName(g);
    }

    return ListView(
      padding: pagePadding(context),
      children: [
        PageHeader(title: l.navExceptions, subtitle: l.exceptionsSubtitle),
        const SizedBox(height: Pa.headerGap),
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
                  decoration: InputDecoration(
                    hintText: l.smartFieldHint,
                    helperText: l.smartFieldBulkHint,
                    helperMaxLines: 3,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    _detectedText(l, detected),
                    style: TextStyle(
                      color: (nothing || detected.skipped > 0) && _ctrl.text.trim().isNotEmpty ? Pa.critical : Pa.text2,
                      fontSize: 14,
                    ),
                  ),
                  FitWidth(
                    child: SegmentedButton<RuleAction>(
                      showSelectedIcon: false,
                      style: SegmentedButton.styleFrom(
                        backgroundColor: Pa.well,
                        foregroundColor: Pa.text2,
                        selectedBackgroundColor: actionStyle(l, _action).bg,
                        selectedForegroundColor: actionStyle(l, _action).fg,
                        side: BorderSide(color: Pa.lineStrong),
                      ),
                      segments: [
                        for (final a in RuleAction.values)
                          ButtonSegment(value: a, label: Text(actionStyle(l, a).label)),
                      ],
                      selected: {_action},
                      onSelectionChanged: (s) => setState(() => _action = s.first),
                    ),
                  ),
                  if (_action == RuleAction.proxy && pickable)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 240),
                      child: RoutePicker(
                        routes: candidates,
                        value: candidates.any((r) => r.id == _route) ? _route : '',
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
                  FilledButton(onPressed: nothing || state.busy ? null : () => _add(detected), child: Text(l.add)),
                ],
              ),
              if (_feedback != null) ...[
                const SizedBox(height: 10),
                Text(_feedback!, style: TextStyle(color: _failed ? Pa.critical : Pa.success, fontSize: 14)),
              ],
            ],
          ),
        ),
        if (Platform.isAndroid) ...[const SizedBox(height: Pa.gap), _AppBypassCard(state: state)],
        const SizedBox(height: Pa.gap),
        RuleSetsSection(state: state),
        const SizedBox(height: Pa.gap),
        PaCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(l.yourRules),
              const SizedBox(height: 8),
              if (rules.isEmpty) Text(l.noRules, style: TextStyle(color: Pa.muted)),
              for (final r in rules)
                _RuleRow(rule: r, via: via(r), onRemove: state.busy ? null : () => state.removeRule(r)),
            ],
          ),
        ),
      ],
    );
  }
}

/// One of the user's rules: a table row when there is room; on a phone the
/// value keeps the whole width and its kind and action go under it.
class _RuleRow extends StatelessWidget {
  const _RuleRow({required this.rule, required this.onRemove, this.via});
  final LocalRule rule;
  final VoidCallback? onRemove;

  /// The name of the route the rule goes through, when it names one.
  final String? via;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final style = actionStyle(l, rule.action);
    final kind = Text(switch (rule.kind) {
      RuleKind.domain => l.kindSite,
      RuleKind.ip => l.kindIp,
      RuleKind.app => l.kindApp,
    }, style: TextStyle(color: Pa.muted, fontSize: 12));
    final value = Text(rule.value, style: const TextStyle(fontWeight: FontWeight.w500));
    final pill = Pill(via == null ? style.label : l.ruleVia(via!), fg: style.fg, bg: style.bg);
    final remove = IconButton(
      tooltip: l.removeRule(rule.value),
      visualDensity: VisualDensity.compact,
      icon: Icon(Icons.close_rounded, size: 18, color: Pa.muted),
      onPressed: onRemove,
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Pa.line)),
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
                          children: [pill, kind],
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
              pill,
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
              onPressed: () => showPaDialog<void>(
                context: context,
                builder: (_) => _AppPicker(state: state),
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

/// Installed apps with a switch each: on means "outside the VPN" (a direct
/// app rule).
class _AppPicker extends StatefulWidget {
  const _AppPicker({required this.state});
  final AppState state;

  @override
  State<_AppPicker> createState() => _AppPickerState();
}

class _AppPickerState extends State<_AppPicker> {
  List<({String package, String label})>? _apps;
  String _query = '';

  @override
  void initState() {
    super.initState();
    AndroidBridge.installedApps().then((apps) {
      if (mounted) setState(() => _apps = apps);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = widget.state;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final direct = {
          for (final r in state.settings.rules)
            if (r.kind == RuleKind.app && r.action == RuleAction.direct) r.value,
        };
        final q = _query.trim().toLowerCase();
        final apps = (_apps ?? const [])
            .where((a) => q.isEmpty || a.label.toLowerCase().contains(q) || a.package.toLowerCase().contains(q))
            .toList();
        return AlertDialog(
          backgroundColor: Pa.card,
          title: Text(l.appBypassPick),
          contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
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
                  child: _apps == null
                      ? const Center(child: CircularProgressIndicator())
                      : ListView.builder(
                          itemCount: apps.length,
                          itemBuilder: (context, i) {
                            final a = apps[i];
                            final on = direct.contains(a.package);
                            final rule = LocalRule(kind: RuleKind.app, value: a.package, action: RuleAction.direct);
                            return SwitchListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(a.label, overflow: TextOverflow.ellipsis),
                              subtitle: Text(
                                a.package,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: Pa.muted, fontSize: 12),
                              ),
                              value: on,
                              onChanged: state.busy ? null : (v) => v ? state.addRule(rule) : state.removeRule(rule),
                            );
                          },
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

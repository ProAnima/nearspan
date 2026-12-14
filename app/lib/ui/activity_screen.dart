import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../core/rule_text.dart';
import '../l10n/app_localizations.dart';
import '../theme/theme.dart' show fontMono, fontMonoFallback;
import '../theme/tokens.dart';
import 'common.dart';
import 'home_screen.dart' show eventColor, eventText;

enum _Filter { all, vpn, direct, mesh }

/// The name of the route or the group of routes a rule sends traffic to.
String _routeName(AppState state, String tag) {
  for (final g in state.settings.routeGroups) {
    if ('group-${g.id}' == tag) return groupName(g);
  }
  return state.status?.labelFor(tag) ?? tag;
}

/// The rule that sent [rec] its way, in words ("Exception: bank.example.com
/// → direct"); null when the core's text is not a shape the app knows, and
/// the log shows it as it is.
String? ruleInWords(AppLocalizations l, AppState state, TrafficRecord rec) {
  final s = summarizeRule(rec.rule, path: rec.path);
  if (s == null) return null;
  if (s.privateRange) return s.outbound == 'direct' ? l.ruleExplainLocal : null;
  if (s.outbound == 'mesh' && !s.ruleSet) return l.ruleExplainMesh;
  final way = s.block
      ? l.ruleWayBlock
      : switch (s.outbound) {
          'direct' => l.ruleWayDirect,
          'proxy' => l.ruleWayVpn,
          'mesh' => l.statMesh,
          final tag => l.ruleWayRoute(_routeName(state, tag)),
        };
  final what = s.values.join(', ') + (s.truncated ? ' …' : '');
  return s.ruleSet ? l.ruleExplainSet(what, way) : l.ruleExplain(what, way);
}

/// A connection between devices of the private network (CGNAT 100.64/10
/// or Tailscale's IPv6 range): no rule can send it elsewhere.
bool _betweenDevices(TrafficRecord r) {
  if (r.path == 'mesh') return true;
  final a = InternetAddress.tryParse(r.dest);
  if (a == null) return false;
  final b = a.rawAddress;
  if (a.type == InternetAddressType.IPv4) return b[0] == 100 && (b[1] & 0xC0) == 64;
  return b.length == 16 && b[0] == 0xfd && b[1] == 0x7a && b[2] == 0x11 && b[3] == 0x5c && b[4] == 0xa1 && b[5] == 0xe0;
}

/// Apple tells a packet tunnel nothing about the app behind a connection:
/// an app rule would match nothing there (core configgen).
bool get _appRulesWork => !Platform.isIOS && !Platform.isMacOS;

class ActivityScreen extends StatefulWidget {
  const ActivityScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

class _ActivityScreenState extends State<ActivityScreen> {
  _Filter _filter = _Filter.all;
  bool _byApp = false;
  int? _open;

  /// Why the last quick rule failed; shown in the open row.
  String? _failure;

  bool _matches(TrafficRecord r) => switch (_filter) {
    _Filter.all => true,
    _Filter.direct => r.path == 'direct',
    _Filter.mesh => r.path == 'mesh',
    _Filter.vpn => r.path != 'direct' && r.path != 'mesh',
  };

  /// A quick rule from an open row. Done: the row closes and a short note
  /// says what changed. Failed: the row stays open with the reason in it.
  Future<void> _rule(LocalRule rule, String message) async {
    setState(() => _failure = null);
    await widget.state.addRule(rule);
    if (!mounted) return;
    final state = widget.state;
    final failed = state.actionError;
    if (failed != null) {
      setState(() => _failure = errorText(AppLocalizations.of(context), state.errorCode, failed));
      return;
    }
    setState(() => _open = null);
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 4)));
  }

  Widget _chip(String label, bool selected, VoidCallback onTap, {Key? key}) => ChoiceChip(
    key: key,
    label: Text(label),
    selected: selected,
    showCheckmark: false,
    backgroundColor: Pa.bg,
    selectedColor: Pa.selected,
    side: BorderSide(color: selected ? Pa.lineSelected : Pa.lineStrong),
    labelStyle: TextStyle(color: selected ? Pa.text : Pa.text2),
    onSelected: (_) => onTap(),
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = widget.state;
    final st = state.status;
    final records = state.connections.where(_matches).toList();

    // Interleave route events into the timeline (newest first).
    final timeline = <({DateTime at, TrafficRecord? rec, RouteEvent? ev})>[
      for (final r in records) (at: r.start, rec: r, ev: null),
      if (_filter == _Filter.all)
        for (final e in state.events) (at: e.at, rec: null, ev: e),
    ]..sort((a, b) => b.at.compareTo(a.at));

    // New entries come only while the VPN runs and the service answers.
    final down = state.error == 'core-not-running';
    final live = !down && st != null && st.connected;
    final liveText = live ? l.live : (down ? l.liveNoService : l.livePaused);

    final filters = [
      for (final (f, label) in [
        (_Filter.all, l.filterAll),
        (_Filter.vpn, l.statVpn),
        (_Filter.direct, l.statDirect),
        (_Filter.mesh, l.statMesh),
      ])
        _chip(
          label,
          _filter == f,
          () => setState(() {
            _filter = f;
            _open = null;
            _failure = null;
          }),
        ),
    ];

    return ListView(
      padding: pagePadding(context),
      children: [
        PageHeader(
          title: l.navActivity,
          subtitle: l.activitySubtitle,
          trailing: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip(l.viewConnections, !_byApp, () => setState(() => _byApp = false), key: const Key('activity-list')),
              _chip(l.viewApps, _byApp, () => setState(() => _byApp = true), key: const Key('activity-by-app')),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Dot(live ? Pa.success : Pa.muted),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                liveText,
                key: const Key('activity-live'),
                style: TextStyle(color: live ? Pa.success : Pa.muted, fontSize: 13),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // A phone: the filters in one row that scrolls sideways, so the
        // list starts high on the screen.
        if (layoutWidth(context) < 600)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (i, chip) in filters.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  chip,
                ],
              ],
            ),
          )
        else
          Wrap(spacing: 8, runSpacing: 8, children: filters),
        const SizedBox(height: 16),
        if (_byApp)
          _ByApp(records: records)
        else
          _Timeline(
            timeline: timeline,
            state: state,
            open: _open,
            failure: _failure,
            onToggle: (id) => setState(() {
              _open = _open == id ? null : id;
              _failure = null;
            }),
            onRule: _rule,
          ),
        const SizedBox(height: 14),
        Text(l.privacyNote, style: TextStyle(color: Pa.muted, fontSize: 13)),
      ],
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.timeline,
    required this.state,
    required this.open,
    required this.failure,
    required this.onToggle,
    required this.onRule,
  });
  final List<({DateTime at, TrafficRecord? rec, RouteEvent? ev})> timeline;
  final AppState state;
  final int? open;
  final String? failure;
  final void Function(int id) onToggle;
  final Future<void> Function(LocalRule rule, String message) onRule;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (timeline.isEmpty) {
      return PaCard(
        child: Text(l.noConnections, style: TextStyle(color: Pa.muted)),
      );
    }
    return PaCard(
      padding: EdgeInsets.zero,
      clip: true,
      child: Column(
        children: [
          for (final item in timeline.take(300))
            if (item.ev != null)
              _EventRow(event: item.ev!, status: state.status)
            else
              _ConnectionRow(
                rec: item.rec!,
                state: state,
                expanded: open == item.rec!.id,
                failure: open == item.rec!.id ? failure : null,
                onToggle: () => onToggle(item.rec!.id),
                onRule: onRule,
              ),
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, required this.status});
  final RouteEvent event;
  final CoreStatus? status;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final color = eventColor(status, event);
    final time = Text(formatTime(context, event.at), style: TextStyle(color: Pa.muted, fontSize: 13));
    final text = Text(
      eventText(l, status, event),
      style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 14),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: color == Pa.success
            ? Pa.successSurface
            : (color == Pa.critical ? Pa.criticalSurface : Pa.warningSurface),
        border: Border(bottom: BorderSide(color: Pa.line)),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          // Phones: the time at the end, where the connection rows have it.
          if (layoutWidth(context, c.maxWidth) < 900) {
            return Row(
              children: [
                Icon(Icons.alt_route_rounded, color: color, size: 18),
                const SizedBox(width: 10),
                Expanded(child: text),
                const SizedBox(width: 10),
                time,
              ],
            );
          }
          return Row(
            children: [
              SizedBox(width: 64 * textScaleOf(context), child: time),
              Icon(Icons.alt_route_rounded, color: color, size: 18),
              const SizedBox(width: 10),
              Expanded(child: text),
            ],
          );
        },
      ),
    );
  }
}

class _ConnectionRow extends StatelessWidget {
  const _ConnectionRow({
    required this.rec,
    required this.state,
    required this.expanded,
    required this.failure,
    required this.onToggle,
    required this.onRule,
  });
  final TrafficRecord rec;
  final AppState state;
  final bool expanded;
  final String? failure;
  final VoidCallback onToggle;
  final Future<void> Function(LocalRule rule, String message) onRule;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final status = state.status;
    final path = pathStyle(l, status, rec.path);
    final app = rec.app.isEmpty ? l.unknownApp : rec.app;
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Pa.line)),
      ),
      child: Column(
        // The details start under the row's text, not centred under it.
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            expanded: expanded,
            child: InkWell(
              key: ValueKey('activity-row-${rec.id}'),
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: LayoutBuilder(
                  builder: (context, c) {
                    final time = Text(
                      formatTime(context, rec.start),
                      style: TextStyle(color: Pa.muted, fontSize: 13),
                    );
                    final avatar = Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: Pa.raised, borderRadius: BorderRadius.circular(8)),
                      child: Text(
                        app.characters.first.toUpperCase(),
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: Pa.text2),
                      ),
                    );
                    final appName = Text(
                      app,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    );
                    final bytes = Text(
                      '↑ ${formatBytes(l, rec.up)} · ↓ ${formatBytes(l, rec.down)}',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.fade,
                      style: TextStyle(color: Pa.text2, fontSize: 13),
                    );
                    // The mark says in words what it shows.
                    final mark = Tooltip(
                      message: rec.end == null ? l.inProgress : l.activityClosed,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: rec.end == null
                            ? Dot(Pa.info)
                            : Icon(Icons.check_rounded, size: 16, color: Pa.success),
                      ),
                    );
                    // The row opens: the arrow turns when it is open.
                    final chevron = AnimatedRotation(
                      turns: expanded ? 0.5 : 0,
                      duration: Pa.motion,
                      curve: Curves.easeOutCubic,
                      child: Icon(Icons.expand_more_rounded, size: 20, color: Pa.muted),
                    );
                    final pill = Pill(path.label, fg: path.fg, bg: path.bg);

                    final scale = textScaleOf(context);
                    if (layoutWidth(context, c.maxWidth) < 900) {
                      // Phones and narrow windows: three short lines instead of columns.
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              avatar,
                              const SizedBox(width: 10),
                              Expanded(child: appName),
                              time,
                              const SizedBox(width: 4),
                              mark,
                              chevron,
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(rec.dest, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 10,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [pill, bytes],
                          ),
                        ],
                      );
                    }
                    // Columns that start at the same place on every row; the
                    // destination takes what the others leave, the path at
                    // most 230 px of it.
                    final bytesWidth = _bytesColumn(context, l, bytes.style!);
                    final fixed = 64 * scale + 26 + 10 + 150 * scale + 12 + bytesWidth + 28 + 24;
                    final pathWidth = math.min(230 * scale, math.max(0.0, (c.maxWidth - fixed) * 0.4));
                    return Row(
                      children: [
                        SizedBox(width: 64 * scale, child: time),
                        avatar,
                        const SizedBox(width: 10),
                        SizedBox(width: 150 * scale, child: appName),
                        Expanded(child: Text(rec.dest, overflow: TextOverflow.ellipsis)),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: pathWidth,
                          child: Align(alignment: AlignmentDirectional.centerStart, child: pill),
                        ),
                        SizedBox(
                          width: bytesWidth,
                          child: Align(alignment: AlignmentDirectional.centerEnd, child: bytes),
                        ),
                        SizedBox(width: 28, child: Center(child: mark)),
                        SizedBox(width: 24, child: Center(child: chevron)),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: Pa.motion,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !expanded ? const SizedBox(width: double.infinity) : _details(context, l),
          ),
        ],
      ),
    );
  }

  Widget _details(BuildContext context, AppLocalizations l) {
    final words = rec.rule.isEmpty ? l.whyDefault : ruleInWords(l, state, rec);
    // Only the opposite of the path it took is offered, for the site and
    // for the app; traffic between devices has no other way to go.
    final toDirect = rec.path != 'direct';
    final actions = <(String label, LocalRule rule, String done)>[
      if (!_betweenDevices(rec)) ...[
        if (rec.dest.isNotEmpty)
          (
            toDirect ? l.sendDirect(rec.dest) : l.sendVpn(rec.dest),
            LocalRule(
              kind: InternetAddress.tryParse(rec.dest) != null ? RuleKind.ip : RuleKind.domain,
              value: rec.dest,
              action: toDirect ? RuleAction.direct : RuleAction.proxy,
            ),
            toDirect ? l.ruleNowDirect(rec.dest) : l.ruleNowVpn(rec.dest),
          ),
        if (rec.app.isNotEmpty && _appRulesWork)
          (
            toDirect ? l.sendDirect(rec.app) : l.sendVpn(rec.app),
            LocalRule(kind: RuleKind.app, value: rec.app, action: toDirect ? RuleAction.direct : RuleAction.proxy),
            toDirect ? l.ruleNowDirect(rec.app) : l.ruleNowVpn(rec.app),
          ),
      ],
    ];
    final failure = this.failure;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (words != null)
          Text(words, key: const Key('activity-why'), style: TextStyle(color: Pa.text2, fontSize: 13))
        else ...[
          // Not a shape the app can put in words: the rule as the core
          // wrote it.
          Text(l.whyRuleRaw, style: TextStyle(color: Pa.text2, fontSize: 13)),
          const SizedBox(height: 2),
          Text(
            rec.rule,
            key: const Key('activity-why-raw'),
            style: TextStyle(color: Pa.muted, fontSize: 12, fontFamily: fontMono, fontFamilyFallback: fontMonoFallback),
          ),
        ],
        const SizedBox(height: 4),
        Text(
          '${rec.network.toUpperCase()} · ${rec.end == null ? l.inProgress : formatTime(context, rec.end!)}',
          style: TextStyle(color: Pa.muted, fontSize: 13),
        ),
        if (actions.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (label, rule, done) in actions)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: toDirect ? Pa.success : Pa.info,
                    side: BorderSide(color: toDirect ? Pa.successBorder : Pa.infoBorder),
                  ),
                  onPressed: state.busy ? null : () => onRule(rule, done),
                  child: Text(label),
                ),
            ],
          ),
        ],
        if (failure != null) ...[
          const SizedBox(height: 10),
          Container(
            key: const Key('activity-rule-failed'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Pa.criticalSurface,
              borderRadius: BorderRadius.circular(Pa.radiusControl),
              border: Border.all(color: Pa.critical.withValues(alpha: 0.4)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.error_outline_rounded, size: 18, color: Pa.critical),
                const SizedBox(width: 10),
                Expanded(child: Text(failure, style: TextStyle(color: Pa.critical, fontSize: 13))),
              ],
            ),
          ),
        ],
      ],
    );
    // Under the destination on the columns of a wide row, under the app's
    // name on a phone's three lines.
    return LayoutBuilder(
      builder: (context, c) => Padding(
        padding: EdgeInsetsDirectional.fromSTEB(layoutWidth(context, c.maxWidth) < 900 ? 18 : 92, 0, 18, 16),
        child: body,
      ),
    );
  }
}

/// The width of the traffic column: what a large entry needs in this
/// language and font size (the units are long in some languages), at least
/// 160 px at 100 %. The same on every row, so the columns line up.
double _bytesColumn(BuildContext context, AppLocalizations l, TextStyle style) {
  final scaler = MediaQuery.textScalerOf(context);
  final key = '${l.localeName}|${scaler.scale(100)}';
  return _bytesWidths[key] ??= () {
    final big = formatBytes(l, 999 * 1024 * 1024);
    final painter = TextPainter(
      text: TextSpan(text: '↑ $big · ↓ $big', style: DefaultTextStyle.of(context).style.merge(style)),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return math.max(160 * textScaleOf(context), width + 8);
  }();
}

final _bytesWidths = <String, double>{};

class _ByApp extends StatelessWidget {
  const _ByApp({required this.records});
  final List<TrafficRecord> records;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final totals = <String, ({int vpn, int direct, int mesh})>{};
    for (final r in records) {
      final key = r.app.isEmpty ? l.unknownApp : r.app;
      final t = totals[key] ?? (vpn: 0, direct: 0, mesh: 0);
      final b = r.up + r.down;
      totals[key] = switch (r.path) {
        'direct' => (vpn: t.vpn, direct: t.direct + b, mesh: t.mesh),
        'mesh' => (vpn: t.vpn, direct: t.direct, mesh: t.mesh + b),
        _ => (vpn: t.vpn + b, direct: t.direct, mesh: t.mesh),
      };
    }
    final rows = totals.entries.toList()
      ..sort(
        (a, b) => (b.value.vpn + b.value.direct + b.value.mesh).compareTo(a.value.vpn + a.value.direct + a.value.mesh),
      );
    if (rows.isEmpty) {
      return PaCard(
        child: Text(l.noConnections, style: TextStyle(color: Pa.muted)),
      );
    }
    final narrow = !isWideLayout(context);
    // A phone: the name and the total share a line, the bar goes under
    // them, so a long name or a large font cannot push the total out.
    final stacked = layoutWidth(context) < 480;
    final scale = textScaleOf(context);
    return PaCard(
      child: Column(
        children: [
          for (final e in rows.take(50))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Builder(
                builder: (context) {
                  final name = Text(
                    e.key,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  );
                  final total = Text(
                    formatBytes(l, e.value.vpn + e.value.direct + e.value.mesh),
                    textAlign: TextAlign.end,
                    style: TextStyle(color: Pa.text2, fontSize: 13),
                  );
                  final bar = ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 10,
                      child: Row(
                        children: [
                          if (e.value.vpn > 0)
                            Expanded(
                              flex: e.value.vpn,
                              child: Container(color: Pa.info),
                            ),
                          if (e.value.direct > 0)
                            Expanded(
                              flex: e.value.direct,
                              child: Container(color: Pa.success),
                            ),
                          if (e.value.mesh > 0)
                            Expanded(
                              flex: e.value.mesh,
                              child: Container(color: Pa.mesh),
                            ),
                          if (e.value.vpn + e.value.direct + e.value.mesh == 0)
                            Expanded(child: Container(color: Pa.well)),
                        ],
                      ),
                    ),
                  );
                  if (stacked) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(child: name),
                            const SizedBox(width: 12),
                            total,
                          ],
                        ),
                        const SizedBox(height: 6),
                        bar,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      SizedBox(width: (narrow ? 110 : 170) * scale, child: name),
                      Expanded(child: bar),
                      SizedBox(width: (narrow ? 84 : 110) * scale, child: total),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

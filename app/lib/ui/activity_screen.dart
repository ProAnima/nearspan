import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'home_screen.dart' show eventColor, eventText;

enum _Filter { all, vpn, direct, mesh }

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
  String? _toast;

  bool _matches(TrafficRecord r) => switch (_filter) {
    _Filter.all => true,
    _Filter.direct => r.path == 'direct',
    _Filter.mesh => r.path == 'mesh',
    _Filter.vpn => r.path != 'direct' && r.path != 'mesh',
  };

  Future<void> _rule(LocalRule rule, String message) async {
    await widget.state.addRule(rule);
    if (!mounted) return;
    final state = widget.state;
    final failed = state.actionError;
    setState(() => _toast = failed != null ? errorText(AppLocalizations.of(context), state.errorCode, failed) : message);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final st = widget.state.status;
    final records = widget.state.connections.where(_matches).toList();

    // Interleave route events into the timeline (newest first).
    final timeline = <({DateTime at, TrafficRecord? rec, RouteEvent? ev})>[
      for (final r in records) (at: r.start, rec: r, ev: null),
      if (_filter == _Filter.all)
        for (final e in widget.state.events) (at: e.at, rec: null, ev: e),
    ]..sort((a, b) => b.at.compareTo(a.at));

    return ListView(
      padding: pagePadding(context),
      children: [
        PageHeader(
          title: l.navActivity,
          subtitle: l.activitySubtitle,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Dot(Pa.success),
              const SizedBox(width: 8),
              // Wraps rather than overflows on a narrow phone with large text.
              Flexible(child: Text(l.live, style: TextStyle(color: Pa.success, fontSize: 13))),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final (f, label) in [
              (_Filter.all, l.filterAll),
              (_Filter.vpn, l.statVpn),
              (_Filter.direct, l.statDirect),
              (_Filter.mesh, l.statMesh),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _filter == f,
                showCheckmark: false,
                backgroundColor: Pa.bg,
                selectedColor: Pa.selected,
                side: BorderSide(color: _filter == f ? Pa.lineSelected : Pa.lineStrong),
                labelStyle: TextStyle(color: _filter == f ? Pa.text : Pa.text2),
                onSelected: (_) => setState(() {
                  _filter = f;
                  _open = null;
                }),
              ),
            const SizedBox(width: 16),
            FitWidth(
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  backgroundColor: Pa.well,
                  foregroundColor: Pa.text2,
                  selectedBackgroundColor: Pa.selected,
                  selectedForegroundColor: Pa.text,
                  side: BorderSide(color: Pa.lineStrong),
                ),
                segments: [
                  ButtonSegment(value: false, label: Text(l.viewConnections)),
                  ButtonSegment(value: true, label: Text(l.viewApps)),
                ],
                selected: {_byApp},
                onSelectionChanged: (s) => setState(() => _byApp = s.first),
              ),
            ),
          ],
        ),
        if (_toast != null) ...[
          const SizedBox(height: 14),
          PaCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: Pa.successSurface,
            borderColor: Pa.successBorder,
            child: Text(_toast!, style: TextStyle(color: Pa.success)),
          ),
        ],
        const SizedBox(height: 16),
        if (_byApp)
          _ByApp(records: records)
        else
          _Timeline(
            timeline: timeline,
            status: st,
            open: _open,
            onToggle: (id) => setState(() => _open = _open == id ? null : id),
            onDirect: (r) => _rule(
              LocalRule(kind: RuleKind.domain, value: r.dest, action: RuleAction.direct),
              l.ruleAdded(r.dest, l.actionDirect.toLowerCase()),
            ),
            onVpn: (r) => _rule(
              r.app.isNotEmpty
                  ? LocalRule(kind: RuleKind.app, value: r.app, action: RuleAction.proxy)
                  : LocalRule(kind: RuleKind.domain, value: r.dest, action: RuleAction.proxy),
              l.ruleAdded(r.app.isNotEmpty ? r.app : r.dest, l.actionProxy.toLowerCase()),
            ),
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
    required this.status,
    required this.open,
    required this.onToggle,
    required this.onDirect,
    required this.onVpn,
  });
  final List<({DateTime at, TrafficRecord? rec, RouteEvent? ev})> timeline;
  final CoreStatus? status;
  final int? open;
  final void Function(int id) onToggle;
  final void Function(TrafficRecord r) onDirect;
  final void Function(TrafficRecord r) onVpn;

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
              _EventRow(event: item.ev!, status: status)
            else
              _ConnectionRow(
                rec: item.rec!,
                status: status,
                expanded: open == item.rec!.id,
                onToggle: () => onToggle(item.rec!.id),
                onDirect: () => onDirect(item.rec!),
                onVpn: () => onVpn(item.rec!),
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: color == Pa.success
            ? Pa.successSurface
            : (color == Pa.critical ? Pa.criticalSurface : Pa.warningSurface),
        border: Border(bottom: BorderSide(color: Pa.line)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 64 * textScaleOf(context),
            child: Text(formatTime(context, event.at), style: TextStyle(color: Pa.muted, fontSize: 13)),
          ),
          Icon(Icons.alt_route_rounded, color: color, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              eventText(l, status, event),
              style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectionRow extends StatelessWidget {
  const _ConnectionRow({
    required this.rec,
    required this.status,
    required this.expanded,
    required this.onToggle,
    required this.onDirect,
    required this.onVpn,
  });
  final TrafficRecord rec;
  final CoreStatus? status;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback onDirect;
  final VoidCallback onVpn;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final path = pathStyle(l, status, rec.path);
    final app = rec.app.isEmpty ? l.unknownApp : rec.app;
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Pa.line)),
      ),
      child: Column(
        children: [
          InkWell(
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
                    style: TextStyle(color: Pa.text2, fontSize: 13),
                  );
                  final state = rec.end == null
                      ? Dot(Pa.info)
                      : Icon(Icons.check_rounded, size: 16, color: Pa.success);
                  final pill = Pill(path.label, fg: path.fg, bg: path.bg);

                  final scale = textScaleOf(context);
                  if (layoutWidth(context, c.maxWidth) < 720) {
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
                            const SizedBox(width: 8),
                            state,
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
                  return Row(
                    children: [
                      SizedBox(width: 64 * scale, child: time),
                      avatar,
                      const SizedBox(width: 10),
                      SizedBox(width: 150 * scale, child: appName),
                      Expanded(child: Text(rec.dest, overflow: TextOverflow.ellipsis)),
                      const SizedBox(width: 12),
                      // Fixed columns: pills start and traffic ends at the same place on every row.
                      SizedBox(
                        width: 230 * scale,
                        child: Align(alignment: AlignmentDirectional.centerStart, child: pill),
                      ),
                      SizedBox(
                        width: 160 * scale,
                        child: Align(alignment: AlignmentDirectional.centerEnd, child: bytes),
                      ),
                      SizedBox(width: 28, child: Center(child: state)),
                    ],
                  );
                },
              ),
            ),
          ),
          AnimatedSize(
            duration: Pa.motion,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !expanded
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: EdgeInsetsDirectional.fromSTEB(isWideLayout(context) ? 92 : 18, 0, 18, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rec.rule.isEmpty ? l.whyDefault : l.whyRule(rec.rule),
                          style: TextStyle(color: Pa.text2, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${rec.network.toUpperCase()} · ${rec.end == null ? l.inProgress : formatTime(context, rec.end!)}',
                          style: TextStyle(color: Pa.muted, fontSize: 13),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Pa.success,
                                side: BorderSide(color: Pa.successBorder),
                              ),
                              onPressed: onDirect,
                              child: Text(l.sendDirect(rec.dest)),
                            ),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Pa.info,
                                side: BorderSide(color: Pa.infoBorder),
                              ),
                              onPressed: onVpn,
                              child: Text(l.sendVpn(rec.app.isNotEmpty ? rec.app : rec.dest)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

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

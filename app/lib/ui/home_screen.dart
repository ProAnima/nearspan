import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/locale_controller.dart';
import '../core/models.dart';
import '../core/rule_input.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'onboarding_screen.dart';
import 'tour.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.state,
    required this.locale,
    required this.openActivity,
    required this.openSettings,
    this.anchors,
  });
  final AppState state;
  final LocaleController locale;
  final VoidCallback openActivity;

  /// Settings: where own servers and the relay are added.
  final VoidCallback openSettings;

  /// Where the introduction tour finds the connect button.
  final TourAnchors? anchors;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final st = state.status;
    return ListView(
      padding: pagePadding(context),
      children: [
        PageHeader(
          title: l.navHome,
          trailing: st == null || st.deviceName.isEmpty
              ? null
              : Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Pa.card,
                    border: Border.all(color: Pa.lineStrong),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Dot(st.connected ? Pa.success : (st.meshOnly ? Pa.mesh : Pa.off)),
                      const SizedBox(width: 8),
                      Text(st.deviceName, style: const TextStyle(color: Pa.text2, fontSize: 13)),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: Pa.headerGap),
        if (state.error == 'core-not-running') ...[const CoreUnavailable(), const SizedBox(height: 20)],
        if (state.update.ready) ...[_UpdateBanner(state: state), const SizedBox(height: Pa.gap)],
        if (state.enrollment.revoked) ...[
          PaCard(
            color: Pa.criticalSurface,
            borderColor: Pa.critical.withValues(alpha: 0.4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.block_rounded, color: Pa.critical),
                    const SizedBox(width: 12),
                    Expanded(child: Text(l.errRevoked, style: const TextStyle(color: Pa.text2))),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => Scaffold(body: OnboardingScreen(state: state, locale: locale, startAtCode: true)),
                        ),
                      ),
                      child: Text(l.enterNewCode),
                    ),
                    TextButton(
                      onPressed: state.busy ? null : () => confirmLeaveRelay(context, state),
                      child: Text(l.workWithoutRelay),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
        _wrap([
          _StatusCard(state: state, openSettings: openSettings, anchors: anchors),
          _RoutesCard(state: state, openSettings: openSettings),
        ], minWidth: 340),
        const SizedBox(height: Pa.gap),
        _Stats(state: state),
        const SizedBox(height: Pa.gap),
        _wrap([_QuickAdd(state: state), _RecentEvents(state: state, openActivity: openActivity)], minWidth: 340),
      ],
    );
  }
}

/// Lays children out in columns that wrap on narrow windows.
/// Cards in one row share the height of the tallest, so the grid stays even
/// whatever each card holds.
Widget _wrap(List<Widget> children, {required double minWidth}) => LayoutBuilder(
  builder: (context, c) {
    // A column is as wide as its text needs: fewer of them with a larger font.
    final perRow = (c.maxWidth / (minWidth * textScaleOf(context))).floor().clamp(1, children.length);
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += perRow) {
      final row = children.sublist(i, (i + perRow).clamp(0, children.length));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var j = 0; j < perRow; j++) ...[
                if (j > 0) const SizedBox(width: Pa.gap),
                Expanded(child: j < row.length ? row[j] : const SizedBox.shrink()),
              ],
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (k, r) in rows.indexed) ...[if (k > 0) const SizedBox(height: Pa.gap), r],
      ],
    );
  },
);

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.state, required this.openSettings, required this.anchors});
  final AppState state;
  final VoidCallback openSettings;
  final TourAnchors? anchors;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final look = describeState(l, state.status, DateTime.now(), connectPending: state.connectPending);
    // A connect being asked for already counts: the button reads
    // "disconnect" from the first moment, and pressing it calls the start off.
    final connected = state.status?.active == true || state.connectPending;
    return PaCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // The button and the line that says its state are one place for
          // the introduction tour.
          TourAnchor(
            anchors: anchors,
            id: 'connect',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ConnectButton(
                  look: look,
                  label: connected ? l.disconnect : l.connect,
                  busy: state.toggling,
                  // Off with nothing to go through (only a private network so far);
                  // on, it can always be turned off - also while its own connect
                  // is still being answered.
                  enabled:
                      (state.status?.canConnect == true || connected) &&
                      state.error != 'core-not-running' &&
                      (!state.toggling || state.connectPending),
                  onPressed: state.toggleConnection,
                ),
                const SizedBox(height: 14),
                Semantics(
                  liveRegion: true,
                  child: AnimatedSwitcher(
                    duration: Pa.motion,
                    child: Column(
                      key: ValueKey('${look.title}|${look.subtitle}'),
                      children: [
                        Text(
                          look.title,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: look.accent),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          look.subtitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Pa.text2, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (state.status != null && !state.status!.canConnect && !connected) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: openSettings,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l.addServer),
            ),
          ],
          if ((state.status?.lastError ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              state.status!.lastError,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Pa.critical, fontSize: 13),
            ),
          ],
          if ((state.status?.killSwitchError ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context).killSwitchFailed(state.status!.killSwitchError),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Pa.critical, fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }
}

class _ConnectButton extends StatefulWidget {
  const _ConnectButton({
    required this.look,
    required this.label,
    required this.busy,
    required this.enabled,
    required this.onPressed,
  });
  final StateLook look;
  final String label;
  final bool busy;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  State<_ConnectButton> createState() => _ConnectButtonState();
}

class _ConnectButtonState extends State<_ConnectButton> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didUpdateWidget(covariant _ConnectButton old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void initState() {
    super.initState();
    _sync();
  }

  void _sync() {
    if (widget.look.pulsing && !_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    } else if (!widget.look.pulsing && _pulse.isAnimating) {
      _pulse.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.look.accent;
    // A larger font gets a somewhat larger button, and whatever still does
    // not fit the circle shrinks into it instead of spilling out.
    final size = 148.0 * textScaleOf(context).clamp(1.0, 1.25);
    return Semantics(
      button: true,
      label: widget.label,
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) => AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Pa.well,
            border: Border.all(color: accent, width: 3),
            boxShadow: [BoxShadow(color: widget.look.glow, blurRadius: 60, spreadRadius: 4 + 14 * _pulse.value)],
          ),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: widget.enabled ? widget.onPressed : null,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // The same box for the shield and the spinner: the label
                      // under them does not move when one replaces the other.
                      SizedBox(
                        width: 56,
                        height: 56,
                        child: AnimatedSwitcher(
                          duration: Pa.motion,
                          child: widget.busy
                              ? Padding(
                                  key: const ValueKey('busy'),
                                  padding: const EdgeInsets.all(4),
                                  child: CircularProgressIndicator(color: accent, strokeWidth: 2.5),
                                )
                              : Icon(Icons.shield_outlined, key: const ValueKey('idle'), size: 56, color: accent),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        widget.label,
                        maxLines: 1,
                        style: const TextStyle(color: Pa.text2, fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoutesCard extends StatelessWidget {
  const _RoutesCard({required this.state, required this.openSettings});
  final AppState state;
  final VoidCallback openSettings;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final st = state.status;
    final pinned = st?.failover.mode == Mode.pinned;
    final statuses = {for (final r in st?.failover.routes ?? const <RouteStatus>[]) r.id: r};
    return PaCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            l.routesTitle,
            trailing: Text(
              pinned ? l.routesPinnedHint : l.routesAuto,
              style: const TextStyle(color: Pa.muted, fontSize: 12),
            ),
          ),
          const SizedBox(height: 10),
          if ((st?.routes ?? const []).isEmpty)
            // No relay and no own server yet.
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.routesEmpty, style: const TextStyle(color: Pa.text2, fontSize: 14, height: 1.35)),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: openSettings,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(l.addServer),
                  ),
                ],
              ),
            )
          else
            ..._rows(context, l, st, statuses, pinned),
        ],
      ),
    );
  }

  /// Working routes first, in the user's priority (drag the number to move
  /// one); routes that do not answer sink below, keeping their place in the
  /// priority for when they come back.
  List<Widget> _rows(
    BuildContext context,
    AppLocalizations l,
    CoreStatus? st,
    Map<String, RouteStatus> statuses,
    bool pinned,
  ) {
    final routes = st?.routes ?? const <RouteInfo>[];
    final index = {for (final (i, r) in routes.indexed) r.id: i + 1};
    bool down(RouteInfo r) => st?.connected == true && statuses[r.id]?.health == Health.down;
    final up = [for (final r in routes) if (!down(r)) r];
    final sunk = [for (final r in routes) if (down(r)) r];
    Widget row(RouteInfo r, {bool draggable = false}) => _RouteRow(
      index: index[r.id] ?? 0,
      label: r.label,
      custom: r.custom,
      protocol: r.protocol,
      error: r.error,
      status: statuses[r.id],
      connected: st?.connected == true,
      reconnecting: st?.failover.mode == Mode.reconnecting,
      onPin: () => state.pin(r.id),
      onUnpin: pinned ? () => state.pin(null) : null,
      dragId: draggable ? r.id : null,
      dragHint: l.routesDragHint,
    );
    // Drop a route's number on another route: it takes that route's place.
    // (No ReorderableListView: the home cards size by their content, which
    // a scrollable list cannot report.)
    void drop(String id, RouteInfo target) {
      final from = up.indexWhere((r) => r.id == id);
      final to = up.indexOf(target);
      if (from < 0 || to < 0 || from == to) return;
      final moved = [...up];
      moved.insert(to, moved.removeAt(from));
      state.setRouteOrder(_mergeOrder(routes, sunk, moved));
    }

    // Rows sit 6 px apart with nothing after the last one, and the drop
    // highlight takes no space: the card must fit a 1366x768 laptop without
    // a scrollbar (test/fit_test.dart).
    return [
      for (final (i, r) in up.indexed) ...[
        if (i > 0) const SizedBox(height: 6),
        DragTarget<String>(
          key: ValueKey(r.id),
          onWillAcceptWithDetails: (d) => d.data != r.id,
          onAcceptWithDetails: (d) => drop(d.data, r),
          builder: (context, candidates, _) => AnimatedContainer(
            duration: Pa.motion,
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: candidates.isEmpty ? Colors.transparent : Pa.accent, width: 1.5),
            ),
            child: row(r, draggable: up.length > 1),
          ),
        ),
      ],
      if (sunk.isNotEmpty) ...[
        Padding(
          padding: EdgeInsets.fromLTRB(4, up.isEmpty ? 0 : 6, 4, 4),
          child: Text(
            l.routesDownGroup(sunk.length),
            style: const TextStyle(color: Pa.muted, fontSize: 12, height: 1.2),
          ),
        ),
        for (final (i, r) in sunk.indexed) ...[
          if (i > 0) const SizedBox(height: 6),
          Opacity(opacity: 0.6, child: row(r)),
        ],
      ],
    ];
  }
}

/// The new full order: the working routes in their new order, filling the
/// places working routes had; routes that are down keep their places.
List<String> _mergeOrder(List<RouteInfo> routes, List<RouteInfo> down, List<RouteInfo> newUp) {
  final downIds = {for (final r in down) r.id};
  final next = newUp.iterator;
  return [
    for (final r in routes)
      if (downIds.contains(r.id)) r.id else if (next.moveNext()) next.current.id,
  ];
}

class _RouteRow extends StatelessWidget {
  const _RouteRow({
    required this.index,
    required this.label,
    this.custom = false,
    this.protocol = '',
    this.error = '',
    this.dragId,
    this.dragHint = '',
    required this.status,
    required this.connected,
    required this.reconnecting,
    required this.onPin,
    required this.onUnpin,
  });
  final int index;
  final String label;
  final bool custom;
  final String protocol;

  /// Why the core left this own route out (it cannot build it); empty for a
  /// route in use.
  final String error;

  /// Set when the route can be dragged by its number (the route's id).
  final String? dragId;
  final String dragHint;
  final RouteStatus? status;
  final bool connected;
  final bool reconnecting;
  final VoidCallback onPin;
  final VoidCallback? onUnpin;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = status;
    final (String word, Color color) = error.isNotEmpty
        ? (l.routeBroken, Pa.critical)
        : !connected
        ? (l.routeIdle, Pa.muted)
        : s == null || (reconnecting && s.health != Health.up)
        ? (l.routeChecking, Pa.info)
        : s.active
        ? (l.routeActive, Pa.success)
        : s.health == Health.down
        ? (l.routeDown, Pa.critical)
        : s.health == Health.up
        ? (l.routeReady, Pa.text2)
        : (l.routeChecking, Pa.info);
    final detail = connected && s != null && s.health == Health.up && s.latencyMs > 0 ? l.latencyMs(s.latencyMs) : '';
    final active = s?.active == true && connected;
    // Phones: the status joins the second line, so the route name keeps the
    // whole width instead of being cut to "VLESS · N…".
    final compact = layoutWidth(context) < 600;
    return AnimatedContainer(
      duration: Pa.motion,
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.fromLTRB(12, 4, 2, 4),
      decoration: BoxDecoration(
        color: active ? Pa.successSurface : Pa.well,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: active ? Pa.successBorder : Pa.line),
      ),
      child: Row(
        children: [
          _DragNumber(index: index, dragId: dragId, label: label, hint: dragHint),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  // A phone gives the name a second line before cutting it.
                  maxLines: compact ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                if (compact || custom || detail.isNotEmpty)
                  Text.rich(
                    TextSpan(
                      children: [
                        if (compact) ...[
                          TextSpan(
                            text: '● ',
                            style: TextStyle(color: color, fontSize: 10),
                          ),
                          TextSpan(
                            text: word,
                            style: TextStyle(color: color),
                          ),
                          if (custom || detail.isNotEmpty) const TextSpan(text: ' · '),
                        ],
                        if (custom)
                          TextSpan(
                            text: protocol.isEmpty ? l.routeCustomBadge : '${l.routeCustomBadge} · ${protocolName(protocol)}',
                            style: const TextStyle(color: Pa.text2),
                          ),
                        if (custom && detail.isNotEmpty) const TextSpan(text: ' · '),
                        if (detail.isNotEmpty) TextSpan(text: detail),
                      ],
                    ),
                    style: const TextStyle(color: Pa.muted, fontSize: 12),
                  ),
              ],
            ),
          ),
          if (!compact) ...[
            Dot(color),
            const SizedBox(width: 7),
            // The reason is the core's own words: for support, on hover.
            Tooltip(
              message: error,
              child: Text(word, style: TextStyle(color: color, fontSize: 13)),
            ),
          ],
          PopupMenuButton<String>(
            tooltip: label,
            color: Pa.popover,
            padding: EdgeInsets.zero,
            style: IconButton.styleFrom(
              minimumSize: const Size(34, 34),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(Icons.more_vert_rounded, color: Pa.muted, size: 20),
            onSelected: (v) => v == 'pin' ? onPin() : onUnpin?.call(),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'pin', enabled: connected && error.isEmpty, child: Text(l.routePin)),
              if (onUnpin != null) PopupMenuItem(value: 'unpin', child: Text(l.routeUnpin)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final since = DateTime.now().subtract(const Duration(hours: 24));
    var vpn = 0, direct = 0, mesh = 0;
    for (final c in state.connections) {
      if (c.start.isBefore(since)) continue;
      final total = c.up + c.down;
      switch (c.path) {
        case 'direct':
          direct += total;
        case 'mesh':
          mesh += total;
        default:
          vpn += total;
      }
    }
    Widget tile(String label, int bytes, Color color) => PaCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Pa.muted, fontSize: 13)),
          const SizedBox(height: 2),
          Text(
            formatBytes(l, bytes),
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: color),
          ),
          Text(l.statWindow, style: const TextStyle(color: Pa.muted, fontSize: 12)),
        ],
      ),
    );
    return _wrap([
      tile(l.statVpn, vpn, Pa.info),
      tile(l.statDirect, direct, Pa.success),
      tile(l.statMesh, mesh, Pa.mesh),
    ], minWidth: 200);
  }
}

class _QuickAdd extends StatefulWidget {
  const _QuickAdd({required this.state});
  final AppState state;

  @override
  State<_QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends State<_QuickAdd> {
  final _ctrl = TextEditingController();
  String? _done;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final l = AppLocalizations.of(context);
    final detected = detectRule(_ctrl.text);
    if (detected == null) return;
    await widget.state.addRule(LocalRule(kind: detected.kind, value: detected.value, action: RuleAction.direct));
    if (!mounted) return;
    setState(() {
      _done = widget.state.error ?? l.ruleAdded(detected.value, l.actionDirect.toLowerCase());
      if (widget.state.error == null) _ctrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.quickAddTitle),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    onSubmitted: (_) => _add(),
                    decoration: InputDecoration(hintText: l.quickAddHint),
                  ),
                ),
                const SizedBox(width: 10),
                FilledButton(onPressed: widget.state.busy ? null : _add, child: Text(l.add)),
              ],
            ),
          ),
          if (_done != null) ...[
            const SizedBox(height: 10),
            Text(_done!, style: const TextStyle(color: Pa.success, fontSize: 13)),
          ],
        ],
      ),
    );
  }
}

class _RecentEvents extends StatelessWidget {
  const _RecentEvents({required this.state, required this.openActivity});
  final AppState state;
  final VoidCallback openActivity;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final events = state.events.take(3).toList();
    return PaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            l.recentEvents,
            trailing: TextButton(
              onPressed: openActivity,
              child: Text(l.openActivity, style: const TextStyle(color: Pa.text2, fontSize: 13)),
            ),
          ),
          const SizedBox(height: 6),
          if (events.isEmpty) Text(l.noEvents, style: const TextStyle(color: Pa.muted)),
          for (final e in events)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 52 * textScaleOf(context),
                    child: Text(formatTime(context, e.at), style: const TextStyle(color: Pa.muted, fontSize: 13)),
                  ),
                  Padding(padding: const EdgeInsets.only(top: 6, right: 8), child: Dot(eventColor(state.status, e))),
                  Expanded(child: Text(eventText(l, state.status, e), style: const TextStyle(fontSize: 14))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A switch back to the first rung is good news (success); to any other rung
/// it means running on a reserve (warning).
Color eventColor(CoreStatus? st, RouteEvent e) => switch (e.kind) {
  'switched' => st != null && st.routes.isNotEmpty && e.to == st.routes.first.id ? Pa.success : Pa.warning,
  'all_down' => Pa.critical,
  _ => Pa.info,
};

String eventText(AppLocalizations l, CoreStatus? st, RouteEvent e) => switch (e.kind) {
  'switched' => l.eventSwitched(e.from.isEmpty ? '—' : (st?.labelFor(e.from) ?? e.from), st?.labelFor(e.to) ?? e.to),
  'all_down' => l.eventAllDown,
  'config_refresh' => l.eventRefresh,
  'network_changed' => l.eventNetwork,
  _ => e.reason,
};

/// A new version is downloaded and verified: one tap installs it.
class _UpdateBanner extends StatelessWidget {
  const _UpdateBanner({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = Row(
      children: [
        const Icon(Icons.system_update_alt_rounded, color: Pa.info, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Text(l.updateReady(state.update.latest), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        ),
      ],
    );
    final button = FilledButton(
      onPressed: state.busy ? null : () => state.installUpdate(),
      child: Text(l.updateInstall),
    );
    return PaCard(
      padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
      child: LayoutBuilder(
        builder: (context, c) {
          // A narrow phone or a large font: the button goes under the text.
          if (layoutWidth(context, c.maxWidth) < 300) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [text, const SizedBox(height: 10), button],
            );
          }
          return Row(
            children: [
              Expanded(child: text),
              const SizedBox(width: 12),
              button,
            ],
          );
        },
      ),
    );
  }
}

/// The route's priority number; with a [dragId] it is also what you drag
/// (on a phone after a long press, so the page still scrolls).
class _DragNumber extends StatelessWidget {
  const _DragNumber({required this.index, this.dragId, this.label = '', this.hint = ''});
  final int index;
  final String? dragId;
  final String label;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final tile = Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Pa.raised, borderRadius: BorderRadius.circular(9)),
      child: Text(
        '$index',
        style: const TextStyle(color: Pa.text2, fontWeight: FontWeight.w600, fontSize: 13),
      ),
    );
    final id = dragId;
    if (id == null) return tile;
    final feedback = Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Pa.raised,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Pa.accent),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 18, offset: Offset(0, 8))],
        ),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      ),
    );
    final dimmed = Opacity(opacity: 0.35, child: tile);
    final draggable = Platform.isAndroid
        ? LongPressDraggable<String>(data: id, feedback: feedback, childWhenDragging: dimmed, child: tile)
        : Draggable<String>(data: id, feedback: feedback, childWhenDragging: dimmed, child: tile);
    // A tooltip opens on a long press too: on a phone it would fight the drag.
    if (Platform.isAndroid) return draggable;
    return Tooltip(
      message: hint,
      child: MouseRegion(cursor: SystemMouseCursors.grab, child: draggable),
    );
  }
}

/// The name a protocol goes by.
String protocolName(String p) => switch (p) {
  'vless' => 'VLESS',
  'vmess' => 'VMess',
  'trojan' => 'Trojan',
  'hysteria2' => 'Hysteria2',
  'hysteria' => 'Hysteria',
  'tuic' => 'TUIC',
  'anytls' => 'AnyTLS',
  'shadowsocks' => 'Shadowsocks',
  'socks' => 'SOCKS5',
  'http' => 'HTTP',
  'amneziawg' => 'WireGuard / AmneziaWG',
  _ => p,
};

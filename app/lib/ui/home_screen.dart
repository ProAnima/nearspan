import 'dart:io';

import 'package:flutter/foundation.dart' show mergeSort;
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/link_offer.dart';
import '../core/locale_controller.dart';
import '../core/models.dart';
import '../core/rule_input.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'feedback.dart' show openFeedback;
import 'motion.dart';
import 'onboarding_screen.dart';
import 'qr_scan.dart' show openConnectStep;
import 'route_groups.dart';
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
                      Text(st.deviceName, style: TextStyle(color: Pa.text2, fontSize: 13)),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: Pa.headerGap),
        if (state.error == 'core-not-running') ...[
          CoreUnavailable(onReport: () => openFeedback(context, state, screen: 'home')),
          const SizedBox(height: 20),
        ],
        if (state.update.ready) ...[_UpdateBanner(state: state), const SizedBox(height: Pa.gap)],
        if (state.clipboardOffer != null) ...[
          _ClipboardBanner(state: state, locale: locale),
          const SizedBox(height: Pa.gap),
        ],
        if (state.enrollment.revoked) ...[
          PaCard(
            color: Pa.criticalSurface,
            borderColor: Pa.critical.withValues(alpha: 0.4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.block_rounded, color: Pa.critical),
                    const SizedBox(width: 12),
                    Expanded(child: Text(l.errRevoked, style: TextStyle(color: Pa.text2))),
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
        // The rows rise in one after another when the screen opens; keys keep
        // them from rising again when a banner above comes or goes.
        Reveal(
          key: const ValueKey('home-main'),
          child: _wrap([
            _StatusCard(state: state, openSettings: openSettings, anchors: anchors),
            TourAnchor(
              anchors: anchors,
              id: 'routes',
              child: _RoutesCard(state: state, openSettings: openSettings),
            ),
          ], minWidth: 340),
        ),
        const SizedBox(height: Pa.gap),
        Reveal(key: const ValueKey('home-stats'), order: 2, child: _Stats(state: state)),
        const SizedBox(height: Pa.gap),
        Reveal(
          key: const ValueKey('home-more'),
          order: 4,
          child: _wrap([
            _QuickAdd(state: state),
            _RecentEvents(state: state, openActivity: openActivity),
          ], minWidth: 340),
        ),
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
                  on: connected,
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
                          style: TextStyle(color: Pa.text2, fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (state.status?.canConnect == true) ...[
            const SizedBox(height: 10),
            _QuickMode(state: state),
          ],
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
              style: TextStyle(color: Pa.critical, fontSize: 13),
            ),
          ],
          // What came of the last press of the button or on a route, when it
          // failed (no VPN permission, no route, a refused pin): the refresh
          // every two seconds does not wipe it.
          if (state.homeError != null && state.error != 'core-not-running') ...[
            const SizedBox(height: 12),
            Text(
              errorText(l, state.homeErrorCode, state.homeError),
              key: const ValueKey('home-error'),
              textAlign: TextAlign.center,
              style: TextStyle(color: Pa.critical, fontSize: 13),
            ),
          ],
          if ((state.status?.killSwitchError ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              AppLocalizations.of(context).killSwitchFailed(state.status!.killSwitchError),
              textAlign: TextAlign.center,
              style: TextStyle(color: Pa.critical, fontSize: 13),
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
    required this.on,
    required this.label,
    required this.busy,
    required this.enabled,
    required this.onPressed,
  });
  final StateLook look;

  /// The VPN is on or being turned on: the disc fills with the state colour.
  final bool on;
  final String label;
  final bool busy;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  State<_ConnectButton> createState() => _ConnectButtonState();
}

/// The big button: a ring in the state's colour around a disc. Off, the ring
/// is a thin neutral track and the disc holds the power mark; on, the ring is
/// whole and glows, the disc takes a tint of the colour and the shield; while
/// it connects, an arc runs round the track and the glow breathes. Hovered it
/// lifts a little, pressed it gives.
class _ConnectButtonState extends State<_ConnectButton> with TickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: Pa.tourPulse);
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  bool _hover = false;
  bool _down = false;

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

  bool get _working => widget.look.pulsing || widget.busy;

  void _sync() {
    // Reduced motion: the state still shows in colour and words.
    final still = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    if (_working && !still) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
      if (!_spin.isAnimating) _spin.repeat();
    } else {
      if (_pulse.isAnimating) _pulse.stop();
      if (_spin.isAnimating) _spin.stop();
      _pulse.value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.look.accent;
    final on = widget.on;
    // A larger font gets a somewhat larger button, and whatever still does
    // not fit the disc shrinks into it instead of spilling out.
    final size = 172.0 * textScaleOf(context).clamp(1.0, 1.2);
    final scale = !widget.enabled ? 1.0 : (_down ? 0.97 : (_hover ? 1.03 : 1.0));
    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = _down = false),
        child: GestureDetector(
          onTapDown: widget.enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: widget.enabled ? widget.onPressed : null,
          child: AnimatedScale(
            scale: scale,
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            child: AnimatedBuilder(
              animation: Listenable.merge([_pulse, _spin]),
              builder: (context, _) => SizedBox(
                width: size,
                height: size,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // The glow behind, only when there is a state to show.
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      width: size - 24,
                      height: size - 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: widget.look.glow,
                            blurRadius: 44 + 16 * _pulse.value,
                            spreadRadius: 2 + 8 * _pulse.value,
                          ),
                        ],
                      ),
                    ),
                    CustomPaint(
                      size: Size.square(size),
                      painter: _RingPainter(
                        colour: accent,
                        track: Pa.line,
                        whole: on && !_working,
                        arc: _working ? _spin.value : null,
                        width: on ? 4 : 2.5,
                      ),
                    ),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      width: size - 30,
                      height: size - 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            Color.alphaBlend(accent.withValues(alpha: on ? 0.22 : 0.06), Pa.card),
                            Color.alphaBlend(accent.withValues(alpha: on ? 0.08 : 0.0), Pa.well),
                          ],
                        ),
                        border: Border.all(color: _hover && widget.enabled ? Pa.lineStrong : Pa.line),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 52,
                                height: 52,
                                // Its own press under way: a spinner in the
                                // same box, so the label does not move.
                                child: AnimatedSwitcher(
                                  duration: Pa.motion,
                                  child: widget.busy
                                      ? Padding(
                                          key: const ValueKey('connect-busy'),
                                          padding: const EdgeInsets.all(6),
                                          child: CircularProgressIndicator(color: accent, strokeWidth: 2.5),
                                        )
                                      : Icon(
                                          // A shield with a check: protected,
                                          // not an empty shape.
                                          on ? Icons.verified_user_rounded : Icons.power_settings_new_rounded,
                                          key: ValueKey(on),
                                          size: 52,
                                          color: on ? accent : (widget.enabled ? Pa.text : Pa.off),
                                        ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                widget.label,
                                maxLines: 1,
                                style: TextStyle(
                                  color: on ? Pa.text2 : Pa.text,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The connect button's ring: a track, the whole ring in the state colour,
/// or a running arc (connecting).
class _RingPainter extends CustomPainter {
  _RingPainter({required this.colour, required this.track, required this.whole, required this.arc, required this.width});
  final Color colour;
  final Color track;
  final bool whole;
  final double? arc;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = rect.deflate(width / 2 + 3);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = whole ? colour : track;
    canvas.drawOval(r, base);
    if (arc != null) {
      final sweep = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width + 1
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          colors: [colour.withValues(alpha: 0), colour],
          transform: GradientRotation(arc! * 2 * 3.141592653589793),
        ).createShader(r);
      canvas.drawArc(r, arc! * 2 * 3.141592653589793, 4.2, false, sweep);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.colour != colour || old.track != track || old.whole != whole || old.arc != arc || old.width != width;
}

class _RoutesCard extends StatefulWidget {
  const _RoutesCard({required this.state, required this.openSettings});
  final AppState state;
  final VoidCallback openSettings;

  @override
  State<_RoutesCard> createState() => _RoutesCardState();
}

class _RoutesCardState extends State<_RoutesCard> {
  AppState get state => widget.state;
  VoidCallback get openSettings => widget.openSettings;

  /// Working routes shown before "show all": the card stays as tall as the
  /// status card next to it, so the home screen fits its window.
  static const _shown = 4;
  bool _all = false;
  bool _downOpen = false;

  /// Groups the person opened or closed; the others are open when the VPN
  /// is on one of their routes or keeps to them.
  final Map<String, bool> _groupOpen = {};

  /// Groups whose routes are all shown, past the first four.
  final Set<String> _groupAll = {};

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final st = state.status;
    final pinned = st?.failover.mode == Mode.pinned;
    final statuses = {for (final r in st?.failover.routes ?? const <RouteStatus>[]) r.id: r};
    final selected = state.settings.routeGroups.where((g) => g.id == st?.selectedGroup).firstOrNull;
    return PaCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            l.routesTitle,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Wraps on a narrow phone with a large font, beside the button.
                Flexible(
                  child: Text(
                    pinned
                        ? l.routesPinnedHint
                        : selected != null
                        ? l.routesGroupHint(groupName(selected))
                        : l.routesAuto,
                    style: TextStyle(color: Pa.muted, fontSize: 12),
                  ),
                ),
                if ((st?.routes ?? const []).isNotEmpty) ...[
                  const SizedBox(width: 4),
                  _SpeedButton(state: state),
                  IconButton(
                    key: const Key('groups-edit'),
                    tooltip: l.groupsEdit,
                    onPressed: () => showRouteGroupsEditor(context, state),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(30, 30),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    padding: const EdgeInsets.all(4),
                    icon: Icon(Icons.folder_copy_outlined, size: 18, color: Pa.muted),
                  ),
                ],
              ],
            ),
          ),
          if (state.speeds.isNotEmpty || state.speedError != null) _speedBar(context, l, st),
          const SizedBox(height: 10),
          if ((st?.routes ?? const []).isEmpty)
            // No relay and no own server yet.
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.routesEmpty, style: TextStyle(color: Pa.text2, fontSize: 14, height: 1.35)),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: openSettings,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(l.addServer),
                  ),
                ],
              ),
            )
          else if (_hasGroups(st!) && !(state.sortBySpeed && state.speeds.isNotEmpty))
            ..._groupedRows(context, l, st, statuses, pinned)
          else
            ..._rows(context, l, st, statuses, pinned),
        ],
      ),
    );
  }

  /// Some group holds a route there is now.
  bool _hasGroups(CoreStatus st) {
    final ids = {for (final r in st.routes) r.id};
    return state.settings.routeGroups.any((g) => g.routes.any(ids.contains));
  }

  /// The routes by group, in the groups' order, then the routes in no group.
  /// A press on a group's name has the VPN keep to that group; a press on a
  /// route pins it, as without groups. Only the group the VPN is on (or
  /// keeps to) is open unless the person opens another: the card must still
  /// fit a laptop's screen.
  List<Widget> _groupedRows(
    BuildContext context,
    AppLocalizations l,
    CoreStatus st,
    Map<String, RouteStatus> statuses,
    bool pinned,
  ) {
    final byId = {for (final r in st.routes) r.id: r};
    final groups = state.settings.routeGroups;
    final placed = <String>{};
    final sections = <(RouteGroup?, List<RouteInfo>)>[];
    for (final g in groups) {
      final members = <RouteInfo>[];
      for (final id in g.routes) {
        final r = byId[id];
        if (r != null && placed.add(id)) members.add(r);
      }
      if (members.isNotEmpty) sections.add((g, members));
    }
    final rest = [for (final r in st.routes) if (!placed.contains(r.id)) r];
    if (rest.isNotEmpty) sections.add((null, rest));

    final connected = st.connected;
    final activeId = connected ? st.failover.active : '';
    final reconnecting = st.failover.mode == Mode.reconnecting;
    bool down(RouteInfo r) => connected && statuses[r.id]?.health == Health.down;

    Widget row(RouteInfo r, int index, String? dragId) => _RouteRow(
      index: index,
      label: r.label,
      custom: r.custom,
      protocol: r.protocol,
      error: r.error,
      status: statuses[r.id],
      speed: state.speeds[r.id],
      connected: connected,
      reconnecting: reconnecting,
      onPin: () => state.pin(r.id),
      onUnpin: pinned ? () => state.pin(null) : null,
      dragId: dragId,
      dragHint: l.routesDragHint,
    );

    // A route's number dropped on another route of the same section takes
    // that route's place: in its group, or among the routes in no group.
    void drop(RouteGroup? g, List<RouteInfo> members, String id, RouteInfo target) {
      final from = members.indexWhere((r) => r.id == id);
      final to = members.indexOf(target);
      if (from < 0 || to < 0 || from == to) return;
      final moved = [for (final r in members) r.id];
      moved.insert(to, moved.removeAt(from));
      if (g == null) {
        state.setRouteOrder([...placed, ...moved]);
        return;
      }
      // Routes of the group that are gone for now keep their places at the end.
      final gone = [for (final id in g.routes) if (!moved.contains(id)) id];
      state.setRouteGroups([
        for (final other in groups) other.id == g.id ? g.copyWith(routes: [...moved, ...gone]) : other,
      ]);
    }

    final out = <Widget>[];
    for (final (i, (g, members)) in sections.indexed) {
      final key = g?.id ?? '';
      final hasActive = members.any((r) => r.id == activeId);
      final isSelected = g != null && st.selectedGroup == g.id;
      final open = _groupOpen[key] ?? (hasActive || isSelected || sections.length == 1);
      final allDown = connected && members.every(down);
      String note = '';
      if (isSelected && allDown) {
        final activeRoute = byId[activeId];
        note = g.whenDown == WhenDown.wait || activeRoute == null
            ? l.groupDownWaiting
            : l.groupDownElsewhere(activeRoute.label);
      }
      if (i > 0) out.add(const SizedBox(height: 6));
      out.add(
        _GroupHeader(
          key: ValueKey('group-$key'),
          name: g == null ? l.groupsUngrouped : groupName(g),
          count: members.length,
          selected: isSelected,
          hasActive: hasActive,
          allDown: allDown,
          note: note,
          open: open,
          onToggle: () => setState(() => _groupOpen[key] = !open),
          // The group the VPN keeps to: a press opens or closes it.
          onSelect: g == null || isSelected ? null : () => state.selectGroup(g.id),
          onAuto: isSelected ? () => state.selectGroup('') : null,
          onEdit: () => showRouteGroupsEditor(context, state),
        ),
      );
      if (!open) continue;
      final all = _groupAll.contains(key) || members.length <= _shown + 1;
      final visible = all ? members : members.take(_shown).toList();
      final draggable = members.length > 1;
      for (final (j, r) in visible.indexed) {
        out.add(const SizedBox(height: 6));
        out.add(
          DragTarget<String>(
            key: ValueKey(r.id),
            onWillAcceptWithDetails: (d) => d.data != r.id && members.any((m) => m.id == d.data),
            onAcceptWithDetails: (d) => drop(g, members, d.data, r),
            builder: (context, candidates, _) => AnimatedContainer(
              duration: Pa.motion,
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: candidates.isEmpty ? Colors.transparent : Pa.accent, width: 1.5),
              ),
              child: Opacity(
                opacity: down(r) ? 0.6 : 1,
                child: row(r, j + 1, draggable ? r.id : null),
              ),
            ),
          ),
        );
      }
      if (members.length > _shown + 1) {
        final shownAll = _groupAll.contains(key);
        out.add(
          InkWell(
            key: ValueKey('group-more-$key'),
            onTap: () => setState(() => shownAll ? _groupAll.remove(key) : _groupAll.add(key)),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 2),
              child: Text(
                shownAll ? l.routesShowFewer : l.routesShowAll(members.length),
                style: TextStyle(color: Pa.muted, fontSize: 12.5, height: 1.2),
              ),
            ),
          ),
        );
      }
    }
    return out;
  }

  /// What the last speed test came to: its failure, or the order to list
  /// the routes in and "use the fastest" (it pins that route, as a tap on
  /// it does).
  Widget _speedBar(BuildContext context, AppLocalizations l, CoreStatus? st) {
    final error = state.speedError;
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
          l.speedFailed(errorText(l, state.speedErrorCode, error)),
          style: TextStyle(color: Pa.critical, fontSize: 12.5),
        ),
      );
    }
    final fastest = state.fastestRoute;
    final name = (st?.routes ?? const <RouteInfo>[]).where((r) => r.id == fastest).firstOrNull?.label ?? '';
    final pinnedTo = st?.failover.mode == Mode.pinned ? st?.failover.active : state.settings.pinnedRoute;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        spacing: 4,
        runSpacing: 0,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          TextButton.icon(
            key: const Key('speed-sort'),
            onPressed: () => state.setSortBySpeed(!state.sortBySpeed),
            icon: Icon(state.sortBySpeed ? Icons.format_list_numbered_rounded : Icons.sort_rounded, size: 17),
            label: Text(state.sortBySpeed ? l.speedSortByOrder : l.speedSortBySpeed),
          ),
          if (fastest != null && fastest != pinnedTo)
            TextButton.icon(
              key: const Key('speed-use-fastest'),
              onPressed: state.busy
                  ? null
                  : () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await state.useFastest();
                      if (state.homeError == null) {
                        messenger.showSnackBar(SnackBar(content: Text(l.speedPinned(name))));
                      }
                    },
              icon: const Icon(Icons.bolt_rounded, size: 17),
              label: Text(l.speedUseFastest(name), overflow: TextOverflow.ellipsis),
            ),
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
    // By the last speed test, fastest first, those without an answer last;
    // the priority is not touched, and the numbers are not dragged then.
    final bySpeed = state.sortBySpeed && state.speeds.isNotEmpty;
    if (bySpeed) {
      int rank(RouteInfo r) {
        final speed = state.speeds[r.id];
        return speed != null && speed.ok ? speed.latencyMs : 1 << 30;
      }

      mergeSort(up, compare: (a, b) => rank(a).compareTo(rank(b)));
    }
    Widget row(RouteInfo r, {bool draggable = false}) => _RouteRow(
      index: index[r.id] ?? 0,
      label: r.label,
      custom: r.custom,
      protocol: r.protocol,
      error: r.error,
      status: statuses[r.id],
      speed: state.speeds[r.id],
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
    // a scrollbar (test/fit_test.dart). Past four working routes the rest
    // wait behind "show all"; the routes that do not answer are folded.
    final visible = _all || up.length <= _shown + 1 ? up : up.take(_shown).toList();
    Widget fold({required String text, required bool open, required VoidCallback onTap, Key? key}) => InkWell(
      key: key,
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
        child: Row(
          children: [
            Expanded(
              child: Text(text, style: TextStyle(color: Pa.muted, fontSize: 12.5, height: 1.2)),
            ),
            AnimatedRotation(
              turns: open ? 0.5 : 0,
              duration: Pa.motion,
              child: Icon(Icons.expand_more_rounded, size: 18, color: Pa.muted),
            ),
          ],
        ),
      ),
    );
    return [
      for (final (i, r) in visible.indexed) ...[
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
            child: row(r, draggable: up.length > 1 && !bySpeed),
          ),
        ),
      ],
      if (visible.length < up.length || _all && up.length > _shown + 1)
        fold(
          key: const Key('routes-more'),
          text: _all ? l.routesShowFewer : l.routesShowAll(up.length),
          open: _all,
          onTap: () => setState(() => _all = !_all),
        ),
      if (sunk.isNotEmpty) ...[
        fold(
          key: const Key('routes-down'),
          text: l.routesDownGroup(sunk.length),
          open: _downOpen,
          onTap: () => setState(() => _downOpen = !_downOpen),
        ),
        if (_downOpen)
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

/// A group's line on the routes card: its name, how many routes it has and
/// how they are doing. A press has the VPN keep to the group ([onSelect]);
/// the arrow opens or closes it.
class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    super.key,
    required this.name,
    required this.count,
    required this.selected,
    required this.hasActive,
    required this.allDown,
    required this.note,
    required this.open,
    required this.onToggle,
    required this.onSelect,
    required this.onAuto,
    required this.onEdit,
  });
  final String name;
  final int count;

  /// The VPN keeps to this group.
  final bool selected;

  /// The VPN is on one of its routes.
  final bool hasActive;

  /// None of its routes answers.
  final bool allDown;

  /// Where the traffic went meanwhile, for the selected group that is down.
  final String note;
  final bool open;
  final VoidCallback onToggle;
  final VoidCallback? onSelect;
  final VoidCallback? onAuto;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final color = allDown ? Pa.critical : (hasActive ? Pa.success : Pa.off);
    final border = selected ? Pa.accent.withValues(alpha: 0.55) : Colors.transparent;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onSelect ?? onToggle,
          child: Semantics(
            hint: onSelect != null ? l.groupSelectHint : null,
            selected: selected,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 2, 0, 2),
              child: Row(
                children: [
                  Dot(color),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: name,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                              ),
                              TextSpan(
                                text: '  ${l.groupRouteCount(count)}',
                                style: TextStyle(color: Pa.muted, fontSize: 12),
                              ),
                              if (selected)
                                TextSpan(
                                  text: '  · ${l.groupSelected}',
                                  style: TextStyle(color: Pa.accent, fontSize: 12),
                                ),
                            ],
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (note.isNotEmpty)
                          Text(note, style: TextStyle(color: Pa.warning, fontSize: 12)),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: name,
                    color: Pa.popover,
                    padding: EdgeInsets.zero,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(32, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(Icons.more_vert_rounded, color: Pa.muted, size: 19),
                    onSelected: (v) => switch (v) {
                      'select' => onSelect?.call(),
                      'auto' => onAuto?.call(),
                      _ => onEdit(),
                    },
                    itemBuilder: (_) => [
                      if (onSelect != null) PopupMenuItem(value: 'select', child: Text(l.groupSelect)),
                      if (onAuto != null) PopupMenuItem(value: 'auto', child: Text(l.groupUseAll)),
                      PopupMenuItem(value: 'edit', child: Text(l.groupsEdit)),
                    ],
                  ),
                  IconButton(
                    key: ValueKey('group-toggle-$name'),
                    tooltip: open ? l.groupClose : l.groupOpen,
                    onPressed: onToggle,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(32, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: AnimatedRotation(
                      turns: open ? 0.5 : 0,
                      duration: Pa.motion,
                      child: Icon(Icons.expand_more_rounded, size: 19, color: Pa.muted),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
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
    this.speed,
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

  /// What the last speed test measured for this route.
  final RouteSpeed? speed;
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
    final measured = speed;
    final detail = measured != null
        ? (measured.ok
              ? l.latencyMs(measured.latencyMs)
              : measured.needsVpn
              ? l.speedNeedsVpn
              : l.speedNoAnswer)
        : connected && s != null && s.health == Health.up && s.latencyMs > 0
        ? l.latencyMs(s.latencyMs)
        : '';
    final active = s?.active == true && connected;
    // Phones: the status joins the second line, so the route name keeps the
    // whole width instead of being cut to "VLESS · N…".
    final compact = layoutWidth(context) < 600;
    // A press on the row switches to this route: it is pinned, as "Pin" in
    // its menu does. Nothing to do on the route already in use, nor while
    // the VPN is off, for a route measured as down or one the core cannot
    // build: a stray press must not take the connection somewhere that does
    // not work (its menu can still pin it).
    final canSwitch = connected && error.isEmpty && !active && s?.health != Health.down;
    return AnimatedContainer(
      duration: Pa.motion,
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: active ? Pa.successSurface : Pa.well,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: active ? Pa.successBorder : Pa.line),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('route-row-$index'),
          borderRadius: BorderRadius.circular(16),
          onTap: canSwitch ? onPin : null,
          child: Semantics(
            hint: canSwitch ? l.routeSwitchHint : null,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 2, 4),
              child: _row(context, l, word, color, detail, compact),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    AppLocalizations l,
    String word,
    Color color,
    String detail,
    bool compact,
  ) =>
      Row(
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
                            style: TextStyle(color: Pa.text2),
                          ),
                        if (custom && detail.isNotEmpty) const TextSpan(text: ' · '),
                        if (detail.isNotEmpty) TextSpan(text: detail),
                      ],
                    ),
                    style: TextStyle(color: Pa.muted, fontSize: 12),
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
            icon: Icon(Icons.more_vert_rounded, color: Pa.muted, size: 20),
            onSelected: (v) => v == 'pin' ? onPin() : onUnpin?.call(),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'pin', enabled: connected && error.isEmpty, child: Text(l.routePin)),
              if (onUnpin != null) PopupMenuItem(value: 'unpin', child: Text(l.routeUnpin)),
            ],
          ),
        ],
      );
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
          Text(label, style: TextStyle(color: Pa.muted, fontSize: 13)),
          const SizedBox(height: 2),
          RunningNumber(
            value: bytes,
            format: (v) => formatBytes(l, v),
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: color),
          ),
          Text(l.statWindow, style: TextStyle(color: Pa.muted, fontSize: 12)),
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
    final state = widget.state;
    setState(() {
      _done = state.actionError != null
          ? errorText(l, state.errorCode, state.actionError)
          : l.ruleAdded(detected.value, l.actionDirect.toLowerCase());
      if (state.actionError == null) _ctrl.clear();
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
            Text(_done!, style: TextStyle(color: Pa.success, fontSize: 13)),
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
              child: Text(l.openActivity, style: TextStyle(color: Pa.text2, fontSize: 13)),
            ),
          ),
          const SizedBox(height: 6),
          if (events.isEmpty) Text(l.noEvents, style: TextStyle(color: Pa.muted)),
          for (final e in events)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 52 * textScaleOf(context),
                    child: Text(formatTime(context, e.at), style: TextStyle(color: Pa.muted, fontSize: 13)),
                  ),
                  Padding(padding: const EdgeInsetsDirectional.only(top: 6, end: 8), child: Dot(eventColor(state.status, e))),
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
        Icon(Icons.system_update_alt_rounded, color: Pa.info, size: 22),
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
      padding: const EdgeInsetsDirectional.fromSTEB(18, 12, 12, 12),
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

/// The quick mode of this session: the rules (the default), everything
/// through the VPN, or everything direct but the private network. Turning
/// the VPN off brings the rules back.
class _QuickMode extends StatelessWidget {
  const _QuickMode({required this.state});
  final AppState state;

  static IconData _icon(String mode) => switch (mode) {
    'global' => Icons.vpn_lock_rounded,
    'direct' => Icons.public_rounded,
    _ => Icons.call_split_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final mode = state.status?.quickMode ?? 'rules';
    String title(String m) => switch (m) {
      'global' => l.modeGlobal,
      'direct' => l.modeDirect,
      _ => l.modeRules,
    };
    String body(String m) => switch (m) {
      'global' => l.modeGlobalBody,
      'direct' => l.modeDirectBody,
      _ => l.modeRulesBody,
    };
    return PopupMenuButton<String>(
      key: const Key('quick-mode'),
      tooltip: l.modeTitle,
      color: Pa.popover,
      enabled: !state.busy,
      initialValue: mode,
      onSelected: (m) {
        if (m != mode) state.setQuickMode(m);
      },
      itemBuilder: (_) => [
        for (final m in const ['rules', 'global', 'direct'])
          PopupMenuItem(
            key: Key('quick-mode-$m'),
            value: m,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(_icon(m), size: 18, color: m == mode ? Pa.accent : Pa.muted),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(title(m), style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(body(m), style: TextStyle(color: Pa.muted, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: mode == 'rules' ? Pa.well : Pa.accentSurface,
          border: Border.all(color: mode == 'rules' ? Pa.line : Pa.accent),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_icon(mode), size: 16, color: mode == 'rules' ? Pa.muted : Pa.accent),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                l.modeShown(title(mode)),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Pa.text2, fontSize: 13),
              ),
            ),
            Icon(Icons.expand_more_rounded, size: 16, color: Pa.muted),
          ],
        ),
      ),
    );
  }
}

/// Tests every route's speed (also with the VPN off); spins while it runs.
class _SpeedButton extends StatelessWidget {
  const _SpeedButton({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return IconButton(
      key: const Key('speed-test'),
      tooltip: l.speedTest,
      onPressed: state.speedTesting ? null : state.runSpeedTest,
      style: IconButton.styleFrom(minimumSize: const Size(30, 30), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      padding: const EdgeInsets.all(4),
      icon: state.speedTesting
          ? SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Pa.accent))
          : Icon(Icons.speed_rounded, size: 18, color: Pa.muted),
    );
  }
}

/// "Add from clipboard?": a link the app found on the clipboard when it came
/// to the front. Nothing is added until the person taps Add; a relay's link
/// opens the connect step instead.
class _ClipboardBanner extends StatelessWidget {
  const _ClipboardBanner({required this.state, required this.locale});
  final AppState state;
  final LocaleController locale;

  Future<void> _accept(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final offer = state.clipboardOffer;
    if (offer == null) return;
    if (offer.kind == OfferKind.enroll) {
      state.dismissClipboardOffer();
      await openConnectStep(context, state, locale, offer);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final added = await state.acceptClipboardOffer();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          added == null
              ? errorText(l, state.errorCode, state.actionError)
              : state.lastAddedServices > 0
              ? l.proxyAddedForServices
              : l.customRoutesAdded(added),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final offer = state.clipboardOffer!;
    final body = switch (offer.kind) {
      OfferKind.routes => l.clipboardOfferRoutes(offer.host),
      OfferKind.subscription => l.clipboardOfferSubscription(offer.host),
      OfferKind.enroll => l.clipboardOfferEnroll(offer.host),
    };
    return PaCard(
      key: const Key('clipboard-offer'),
      padding: const EdgeInsetsDirectional.fromSTEB(18, 14, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.content_paste_rounded, color: Pa.info, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.clipboardOfferTitle, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(body, style: TextStyle(color: Pa.text2, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 6,
            children: [
              TextButton(onPressed: state.dismissClipboardOffer, child: Text(l.clipboardOfferDismiss)),
              FilledButton(
                key: const Key('clipboard-offer-add'),
                onPressed: state.busy ? null : () => _accept(context),
                child: Text(offer.kind == OfferKind.enroll ? l.clipboardOfferOpen : l.add),
              ),
            ],
          ),
        ],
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
        style: TextStyle(color: Pa.text2, fontWeight: FontWeight.w600, fontSize: 13),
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

import 'dart:io';

import 'package:flutter/foundation.dart' show mergeSort;
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart' show appReleasesUrl;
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
import 'network_setup.dart' show openInBrowser;
import 'onboarding_screen.dart';
import 'qr_scan.dart' show openConnectStep;
import 'restart_card.dart';
import 'route_groups.dart';
import 'tour.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.state,
    required this.locale,
    required this.openActivity,
    required this.openSettings,
    this.openDevices,
    this.anchors,
  });
  final AppState state;
  final LocaleController locale;
  final VoidCallback openActivity;

  /// Settings: where own servers and the relay are added.
  final VoidCallback openSettings;

  /// Devices: what someone with only a private network came for.
  final VoidCallback? openDevices;

  /// Where the introduction tour finds the connect button.
  final TourAnchors? anchors;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final st = state.status;
    final coreDown = state.coreDown;
    final killSwitchError = coreDown ? '' : (st?.killSwitchError ?? '');
    return ListView(
      padding: pagePadding(context),
      children: [
        PageHeader(
          title: l.navHome,
          // A phone has no row to spare for the device's name: Devices has it.
          trailing: st == null || st.deviceName.isEmpty || layoutWidth(context) < 600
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
                      // With the service gone the state is not known.
                      Dot(coreDown ? Pa.off : (st.connected ? Pa.success : (st.meshOnly ? Pa.mesh : Pa.off))),
                      const SizedBox(width: 8),
                      Text(st.deviceName, style: TextStyle(color: Pa.text2, fontSize: 13)),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: Pa.headerGap),
        if (RestartCard.shownFor(state)) ...[
          RestartCard(key: const Key('restart-card'), state: state),
          const SizedBox(height: Pa.gap),
        ] else if (coreDown) ...[
          CoreUnavailable(
            notAnswering: state.coreNotAnswering,
            onReport: () => openFeedback(context, state, screen: 'home'),
          ),
          const SizedBox(height: Pa.gap),
        ],
        // The core found a saved file it could not read and started
        // without it: the person may have to set something up again.
        if (!coreDown && (st?.stateReset.isNotEmpty ?? false)) ...[
          PaCard(
            key: const Key('state-reset'),
            color: Pa.warningSurface,
            borderColor: Pa.warning.withValues(alpha: 0.4),
            child: NoticeRow(
              icon: Icons.restore_page_outlined,
              color: Pa.warning,
              text: l.stateResetNotice,
              action: OutlinedButton.icon(
                onPressed: () => openFeedback(context, state, screen: 'home'),
                icon: const Icon(Icons.feedback_outlined, size: 18),
                label: Text(l.reportProblem),
              ),
            ),
          ),
          const SizedBox(height: Pa.gap),
        ],
        // The kill switch could not be set: the VPN works, but a drop would
        // let traffic out. Said at the top, not as a line under the button.
        if (killSwitchError.isNotEmpty) ...[
          PaCard(
            key: const Key('kill-switch-failed'),
            color: Pa.criticalSurface,
            borderColor: Pa.critical.withValues(alpha: 0.4),
            child: Tooltip(
              // The system's own words: for support.
              message: killSwitchError,
              child: NoticeRow(
                icon: Icons.gpp_maybe_rounded,
                color: Pa.critical,
                text: l.killSwitchNotOn,
                action: OutlinedButton.icon(
                  onPressed: () => openFeedback(context, state, screen: 'home'),
                  icon: const Icon(Icons.feedback_outlined, size: 18),
                  label: Text(l.reportProblem),
                ),
              ),
            ),
          ),
          const SizedBox(height: Pa.gap),
        ],
        if (state.update.ready) ...[_UpdateBanner(state: state), const SizedBox(height: Pa.gap)],
        if (state.clipboardOffer != null) ...[
          _ClipboardBanner(key: ValueKey(state.clipboardOffer), state: state, locale: locale),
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
          const SizedBox(height: Pa.gap),
        ],
        // The rows rise in one after another when the screen opens; keys keep
        // them from rising again when a banner above comes or goes.
        Reveal(
          key: const ValueKey('home-main'),
          child: _wrap([
            _StatusCard(state: state, openSettings: openSettings, openDevices: openDevices, anchors: anchors),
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

/// How wide the card's column is, for what is inside it: the cards size by
/// their content's height, so nothing in them can ask with a LayoutBuilder.
class _ColumnWidth extends InheritedWidget {
  const _ColumnWidth({required this.width, required super.child});
  final double width;

  /// The width measured in text (see [layoutWidth]).
  static double of(BuildContext context) =>
      layoutWidth(context, context.dependOnInheritedWidgetOfExactType<_ColumnWidth>()?.width);

  @override
  bool updateShouldNotify(_ColumnWidth old) => old.width != width;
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
    return _ColumnWidth(
      width: (c.maxWidth - Pa.gap * (perRow - 1)) / perRow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (k, r) in rows.indexed) ...[if (k > 0) const SizedBox(height: Pa.gap), r],
        ],
      ),
    );
  },
);

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.state, required this.openSettings, this.openDevices, required this.anchors});
  final AppState state;
  final VoidCallback openSettings;
  final VoidCallback? openDevices;
  final TourAnchors? anchors;

  Widget _connectButton(AppLocalizations l, StateLook look, bool connected, bool coreDown) => _ConnectButton(
    look: look,
    // The service gone: what the state was is old news, so the disc does
    // not light up for it.
    on: connected && !coreDown,
    label: connected ? l.disconnect : l.connect,
    busy: state.toggling,
    // On, it can always be turned off - also while its own connect is
    // still being answered.
    enabled: (state.status?.canConnect == true || connected) && !coreDown && (!state.toggling || state.connectPending),
    onPressed: state.toggleConnection,
  );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final coreDown = state.coreDown;
    final look = describeState(
      l,
      state.status,
      DateTime.now(),
      connectPending: state.connectPending,
      coreDown: coreDown,
    );
    // A connect being asked for already counts: the button reads
    // "disconnect" from the first moment, and pressing it calls the start off.
    final connected = state.status?.active == true || state.connectPending;
    // Nothing to connect through (no server yet): no button that cannot be
    // pressed, only what can be done instead.
    final nothing = state.status != null && !state.status!.canConnect && !connected;
    final meshOnly = nothing && state.status!.meshOnly && openDevices != null;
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
                if (!nothing) ...[
                  _connectButton(l, look, connected, coreDown),
                  const SizedBox(height: 14),
                ],
                // Only the state itself is read out as it changes, as a
                // place of its own: the line under it counts seconds, and
                // would be read every time.
                Semantics(
                  container: true,
                  liveRegion: true,
                  label: look.title,
                  child: ExcludeSemantics(
                    child: AnimatedSwitcher(
                      duration: Pa.motion,
                      child: Text(
                        look.title,
                        key: ValueKey(look.title),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: look.accent),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                AnimatedSwitcher(
                  duration: Pa.motion,
                  child: Text(
                    look.subtitle,
                    key: ValueKey(look.subtitle),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Pa.text2, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
          // The mode of this session matters only while the VPN is on.
          if (state.status?.canConnect == true && state.status?.active == true && !coreDown) ...[
            const SizedBox(height: 10),
            _QuickMode(state: state),
          ],
          // Pinned to a route that does not answer: nothing changes by itself.
          if (state.status?.connected == true && state.status!.failover.pinnedDown && !coreDown) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('home-unpin'),
              onPressed: state.busy ? null : () => state.pin(null),
              icon: const Icon(Icons.autorenew_rounded, size: 18),
              label: Text(l.routeUnpin),
            ),
          ],
          if (nothing) ...[
            const SizedBox(height: 14),
            // Only a private network: the devices are what it is for; a
            // server for the VPN is the second thing to offer.
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                if (meshOnly)
                  FilledButton.icon(
                    key: const Key('homeOpenDevices'),
                    onPressed: openDevices,
                    icon: const Icon(Icons.desktop_windows_outlined, size: 18),
                    label: Text(l.homeOpenDevices),
                  ),
                OutlinedButton.icon(
                  key: const Key('home-add-server'),
                  onPressed: openSettings,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(l.addServer),
                ),
              ],
            ),
          ],
          if ((state.status?.lastError ?? '').isNotEmpty && !coreDown && !state.status!.adapterStuck) ...[
            const SizedBox(height: 8),
            _StartError(state.status!.lastError),
          ],
          // What came of the last press of the button or on a route, when it
          // failed (no VPN permission, no route, a refused pin): the refresh
          // every two seconds does not wipe it, its close button does (or the
          // next such action that works).
          if (state.homeError != null && !coreDown) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                // As wide as the close button, so the text stays centred.
                const SizedBox(width: 48),
                Expanded(
                  child: Text(
                    errorText(l, state.homeErrorCode, state.homeError),
                    key: const ValueKey('home-error'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Pa.critical, fontSize: 13),
                  ),
                ),
                IconButton(
                  key: const Key('home-error-close'),
                  tooltip: l.close,
                  onPressed: state.dismissHomeError,
                  icon: Icon(Icons.close_rounded, size: 18, color: Pa.muted),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// The VPN did not start: said in plain words, with the core's own words
/// (English, for support) one press away.
class _StartError extends StatefulWidget {
  const _StartError(this.error);
  final String error;

  @override
  State<_StartError> createState() => _StartErrorState();
}

class _StartErrorState extends State<_StartError> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      children: [
        Text(
          l.vpnStartFailed,
          textAlign: TextAlign.center,
          style: TextStyle(color: Pa.critical, fontSize: 13),
        ),
        TextButton.icon(
          key: const Key('home-start-error'),
          onPressed: () => setState(() => _open = !_open),
          icon: Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18),
          label: Text(_open ? l.detailsHide : l.detailsShow),
        ),
        if (_open)
          SelectableText(
            widget.error,
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            style: TextStyle(color: Pa.muted, fontSize: 12.5),
          ),
      ],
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
/// whole and glows, the disc takes a tint of the colour and the state's mark
/// (the shield only where traffic is protected); while it connects, an arc
/// runs round the track and the glow breathes. Hovered its edge brightens
/// (nothing moves, as the brand has it); pressed it gives a little.
class _ConnectButtonState extends State<_ConnectButton> with TickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: Pa.tourPulse);
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  bool _hover = false;
  bool _down = false;

  /// Reached with the keyboard: the disc's edge is lit.
  bool _focus = false;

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
    final scale = widget.enabled && _down ? 0.98 : 1.0;
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.label,
      onTap: widget.enabled ? widget.onPressed : null,
      // The word on the disc is the label already.
      excludeSemantics: true,
      child: FocusableActionDetector(
        enabled: widget.enabled,
        mouseCursor: widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onShowHoverHighlight: (v) => setState(() {
          _hover = v;
          if (!v) _down = false;
        }),
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onPressed();
              return null;
            },
          ),
        },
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
                        border: _focus
                            ? Border.all(color: Pa.text, width: 2)
                            : Border.all(color: _hover && widget.enabled ? Pa.lineStrong : Pa.line),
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
                                          // On: the state's own mark (a shield
                                          // with a check only when protected).
                                          on ? widget.look.icon : Icons.power_settings_new_rounded,
                                          key: ValueKey(on ? widget.look.icon : null),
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
                                  color: !widget.enabled ? Pa.off : (on ? Pa.text2 : Pa.text),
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
        // The colour is spent where the arc ends: the round cap at its start
        // reaches back past the seam and would be a bright dot there.
        ..shader = SweepGradient(
          colors: [colour.withValues(alpha: 0), colour, colour.withValues(alpha: 0), colour.withValues(alpha: 0)],
          stops: const [0, 0.69, 0.71, 1],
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
    final hasRoutes = (st?.routes ?? const []).isNotEmpty;
    final phone = layoutWidth(context) < 600;
    // The status card asks for a server already (nothing to connect
    // through): the routes card does not ask a second time.
    final askedAbove = st != null && !st.canConnect && !st.active;
    final hint = !hasRoutes
        ? null
        : pinned
        ? null
        : selected != null
        ? l.routesGroupHint(groupName(selected, l))
        : l.routesAuto;
    return PaCard(
      padding: hasRoutes ? titleActionPadding(context) : const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            l.routesTitle,
            trailing: !hasRoutes
                ? null
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Wraps on a narrow phone with a large font, beside the buttons.
                      if (hint != null)
                        Flexible(
                          child: Text(hint, style: TextStyle(color: Pa.muted, fontSize: 12)),
                        ),
                      // Pinned by hand: one press brings the automatic switching back.
                      if (pinned) Flexible(child: _UnpinHint(state: state)),
                      const SizedBox(width: 4),
                      if (phone)
                        _RoutesMenu(state: state)
                      else ...[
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
          SizedBox(height: touchTargets(context) && hasRoutes ? 2 : 10),
          if (!hasRoutes)
            // No relay and no own server yet.
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.routesEmpty, style: TextStyle(color: Pa.text2, fontSize: 14, height: 1.35)),
                  if (!askedAbove) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: openSettings,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(l.addServer),
                    ),
                  ],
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

  /// The service does not answer: the routes' states are old news.
  bool get _stale => state.coreDown;

  /// Pins a route (a press on it, its menu, "pin the quickest") and says
  /// that automatic switching is now off, with the way back.
  Future<void> _pin(BuildContext context, AppLocalizations l, String id, String label) async {
    final messenger = ScaffoldMessenger.of(context);
    await state.pin(id);
    if (state.homeError != null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l.speedPinned(label)),
          // With an action a bar stays until pressed, and every later message
          // would wait behind it unseen.
          persist: false,
          duration: const Duration(seconds: 6),
          action: SnackBarAction(label: l.routeUnpin, onPressed: () => state.pin(null)),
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
    // The route in use is never dimmed: it is where the traffic is.
    bool dimmed(RouteInfo r) => down(r) && r.id != activeId && !_stale;

    // A route's number dropped on another route of the same section takes
    // that route's place: in its group, or among the routes in no group. The
    // order is taken when its turn comes: the move before may have changed it.
    void move(RouteGroup? g, String id, {String? target, int step = 0}) {
      if (id == target) return;
      reported(context, state, () async {
        final known = {for (final r in state.status?.routes ?? const <RouteInfo>[]) r.id};
        final groups = state.settings.routeGroups;
        if (g == null) {
          final placed = {for (final g in groups) ...g.routes.where(known.contains)};
          final rest = [for (final id in known) if (!placed.contains(id)) id];
          await state.setRouteOrder([...placed, ..._moved(rest, id, target: target, step: step)]);
          return;
        }
        await state.setRouteGroups([
          for (final other in groups)
            other.id != g.id
                ? other
                // Routes of the group that are gone for now keep their places at the end.
                : other.copyWith(
                    routes: [
                      ..._moved([...other.routes.where(known.contains)], id, target: target, step: step),
                      ...other.routes.where((id) => !known.contains(id)),
                    ],
                  ),
        ]);
      });
    }

    Widget row(RouteGroup? g, List<RouteInfo> members, RouteInfo r, int index, String? dragId) {
      final at = members.indexOf(r);
      void moveBy(int step) => move(g, r.id, step: step);
      return _RouteRow(
        index: index,
        label: r.label,
        custom: r.custom,
        protocol: r.protocol,
        error: r.error,
        status: statuses[r.id],
        speed: state.speeds[r.id],
        connected: connected,
        reconnecting: reconnecting,
        stale: _stale,
        onPin: () => _pin(context, l, r.id, r.label),
        onUnpin: pinned ? () => state.pin(null) : null,
        // The same moves as a drag, for those who cannot drag (a screen
        // reader, a phone that scrolls instead).
        onMoveUp: dragId == null || at <= 0 ? null : () => moveBy(-1),
        onMoveDown: dragId == null || at >= members.length - 1 ? null : () => moveBy(1),
        dragId: dragId,
        dragHint: l.routesDragHint,
      );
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
          id: key,
          name: g == null ? l.groupsUngrouped : groupLabel(g, l.localeName),
          country: g?.country ?? '',
          count: members.length,
          selected: isSelected,
          hasActive: hasActive,
          allDown: allDown && !_stale,
          note: _stale ? '' : note,
          open: open,
          // A press on the line only opens or closes it: choosing a group
          // may move the tunnel to another country, so it has its own button.
          onToggle: () => setState(() => _groupOpen[key] = !open),
          onSelect: g == null || isSelected || _stale
              ? null
              : () => reported(context, state, () => state.selectGroup(g.id)),
          onAuto: isSelected ? () => reported(context, state, () => state.selectGroup('')) : null,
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
            onAcceptWithDetails: (d) => move(g, d.data, target: r.id),
            builder: (context, candidates, _) => AnimatedContainer(
              duration: Pa.motion,
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: candidates.isEmpty ? Colors.transparent : Pa.accent, width: 1.5),
              ),
              child: Opacity(
                opacity: dimmed(r) ? 0.6 : 1,
                child: row(g, members, r, j + 1, draggable ? r.id : null),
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
            child: Container(
              constraints: BoxConstraints(minHeight: touchTargets(context) ? 44 : 0),
              alignment: AlignmentDirectional.centerStart,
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

  /// What the last latency test came to: its failure, or how long ago it ran,
  /// the order to list the routes in and "pin the quickest" (it pins that
  /// route, as a press on it does).
  Widget _speedBar(BuildContext context, AppLocalizations l, CoreStatus? st) {
    final error = state.speedError;
    if (error != null) {
      // A reason the app knows is said; anything else once, in plain words,
      // with the service's own text on hover for support.
      final known = errorText(l, state.speedErrorCode, error);
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Tooltip(
          message: error,
          child: Text(
            known == l.errGeneric(error) ? l.speedFailedGeneric : l.speedFailed(known),
            key: const Key('speed-error'),
            style: TextStyle(color: Pa.critical, fontSize: 12.5),
          ),
        ),
      );
    }
    final fastest = state.fastestRoute;
    final name = (st?.routes ?? const <RouteInfo>[]).where((r) => r.id == fastest).firstOrNull?.label ?? '';
    final pinnedTo = st?.failover.mode == Mode.pinned ? st?.failover.active : state.settings.pinnedRoute;
    final at = state.speedsAt;
    final muted = TextStyle(color: Pa.muted, fontSize: 12);
    Widget choice(String label, bool on, bool latency) => ChoiceChip(
      key: Key(latency ? 'routes-order-latency' : 'routes-order-priority'),
      label: Text(label),
      selected: on,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      backgroundColor: Pa.well,
      selectedColor: Pa.accentSurface,
      side: BorderSide(color: on ? Pa.accent : Pa.line),
      labelStyle: TextStyle(color: on ? Pa.accent : Pa.text2, fontSize: 12.5),
      onSelected: (_) {
        if (state.sortBySpeed != latency) state.setSortBySpeed(latency);
      },
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(l.routesOrder, style: TextStyle(color: Pa.text2, fontSize: 12.5)),
          choice(l.speedSortByOrder, !state.sortBySpeed, false),
          choice(l.speedSortBySpeed, state.sortBySpeed, true),
          // Sorted by the test, the priority cannot be dragged: say so
          // instead of a drag hint that does nothing.
          if (state.sortBySpeed) Text(l.routesDragOff, style: muted),
          if (at != null) Text(l.speedTestedAgo(DateTime.now().difference(at).inMinutes), style: muted),
          if (fastest != null && fastest != pinnedTo && !_stale)
            TextButton.icon(
              key: const Key('speed-use-fastest'),
              onPressed: state.busy ? null : () => _pin(context, l, fastest, name),
              icon: const Icon(Icons.bolt_rounded, size: 17),
              label: Text(l.speedUseFastest(name), maxLines: 1, overflow: TextOverflow.ellipsis),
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
    // With the service gone nothing is known to be down: nothing sinks.
    // The route in use stays in its place, whatever its state: a pinned one
    // that is down must not hide in the fold under the others.
    bool down(RouteInfo r) =>
        st?.connected == true && !_stale && r.id != st!.failover.active && statuses[r.id]?.health == Health.down;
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
    // Drop a route's number on another route: it takes that route's place.
    // (No ReorderableListView: the home cards size by their content, which
    // a scrollable list cannot report.)
    // The order is taken when its turn comes: the move before may have
    // changed it.
    void move(String id, {String? target, int step = 0}) {
      if (id == target) return;
      final down = {for (final r in sunk) r.id};
      reported(context, state, () {
        final now = [for (final r in state.status?.routes ?? const <RouteInfo>[]) r.id];
        final up = [for (final id in now) if (!down.contains(id)) id];
        return state.setRouteOrder(_mergeOrder(now, down, _moved(up, id, target: target, step: step)));
      });
    }

    Widget row(RouteInfo r, {bool draggable = false}) {
      final at = up.indexOf(r);
      return _RouteRow(
        index: index[r.id] ?? 0,
        label: r.label,
        custom: r.custom,
        protocol: r.protocol,
        error: r.error,
        status: statuses[r.id],
        speed: state.speeds[r.id],
        connected: st?.connected == true,
        reconnecting: st?.failover.mode == Mode.reconnecting,
        stale: _stale,
        onPin: () => _pin(context, l, r.id, r.label),
        onUnpin: pinned ? () => state.pin(null) : null,
        // The same moves as a drag, for those who cannot drag.
        onMoveUp: !draggable || at <= 0 ? null : () => move(r.id, step: -1),
        onMoveDown: !draggable || at < 0 || at >= up.length - 1 ? null : () => move(r.id, step: 1),
        dragId: draggable ? r.id : null,
        dragHint: l.routesDragHint,
      );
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
      child: Container(
        constraints: BoxConstraints(minHeight: touchTargets(context) ? 44 : 0),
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
          onAcceptWithDetails: (d) => move(d.data, target: r.id),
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
List<String> _mergeOrder(List<String> routes, Set<String> down, List<String> newUp) {
  final next = newUp.iterator;
  return [
    for (final id in routes)
      if (down.contains(id)) id else if (next.moveNext()) next.current,
  ];
}

/// [ids] with [id] in the place of [target], or [step] places further.
List<String> _moved(List<String> ids, String id, {String? target, int step = 0}) {
  final from = ids.indexOf(id);
  final to = target == null ? from + step : ids.indexOf(target);
  if (from < 0 || to < 0 || to >= ids.length) return ids;
  return [...ids]
    ..removeAt(from)
    ..insert(to, id);
}

/// A group's line on the routes card: its name, how many routes it has and
/// how they are doing. A press opens or closes it; "Use" ([onSelect]) has
/// the VPN keep to the group.
class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    super.key,
    required this.id,
    required this.name,
    required this.country,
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

  /// The group's id ('' for the routes in no group): the keys of its buttons.
  final String id;
  final String name;

  /// The ISO code of the group's country, or ''.
  final String country;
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
    // A phone gets whole tap targets; a desktop keeps the line compact.
    final target = touchTargets(context) ? const Size(48, 48) : const Size(32, 32);
    // In a narrow column the count goes to the second line, with what is
    // wrong: beside the name it would be cut in two ("2" and "routes").
    final narrow = _ColumnWidth.of(context) < 440;
    // Narrower still, or with a large font, the line has no room for the
    // name beside "Use" and the mark: "Use" is in the menu, the mark goes
    // under the name.
    final tight = _ColumnWidth.of(context) < 280 * textScaleOf(context);
    final mark = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: Pa.accentSurface, borderRadius: BorderRadius.circular(999)),
      child: Text(
        l.groupSelected,
        maxLines: 1,
        softWrap: false,
        style: TextStyle(color: Pa.accent, fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
    final (String, Color)? status = note.isNotEmpty
        ? (note, Pa.warning)
        : allDown
        ? (l.groupNotAnswering, Pa.critical)
        : null;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('group-toggle-$id'),
          borderRadius: BorderRadius.circular(12),
          onTap: onToggle,
          child: Semantics(
            button: true,
            hint: open ? l.groupClose : l.groupOpen,
            selected: selected,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 2, 0, 2),
              child: Row(
                children: [
                  Dot(color),
                  const SizedBox(width: 10),
                  if (country.isNotEmpty) ...[CountryTag(country), const SizedBox(width: 8)],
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
                              if (!narrow)
                                TextSpan(
                                  text: '  ${l.groupRouteCount(count)}',
                                  style: TextStyle(color: Pa.muted, fontSize: 12),
                                ),
                            ],
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (narrow || status != null)
                          Text.rich(
                            TextSpan(
                              children: [
                                if (narrow) TextSpan(text: l.groupRouteCount(count)),
                                if (narrow && status != null) const TextSpan(text: ' · '),
                                if (status != null)
                                  TextSpan(
                                    text: status.$1,
                                    style: TextStyle(color: status.$2),
                                  ),
                              ],
                            ),
                            style: TextStyle(color: Pa.muted, fontSize: 12),
                          ),
                        if (selected && tight) Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: mark),
                      ],
                    ),
                  ),
                  // Chosen: a mark that is never cut, whatever the font size.
                  if (selected && !tight) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: mark),
                  if (onSelect != null && !tight)
                    Tooltip(
                      message: l.groupSelectHint,
                      child: TextButton(
                        key: ValueKey('group-use-$id'),
                        onPressed: onSelect,
                        style: TextButton.styleFrom(
                          minimumSize: target,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        child: Text(l.groupUse),
                      ),
                    ),
                  PopupMenuButton<String>(
                    tooltip: name,
                    color: Pa.popover,
                    padding: EdgeInsets.zero,
                    style: IconButton.styleFrom(minimumSize: target, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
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
                  // The whole line opens and closes; the arrow says which.
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: AnimatedRotation(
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
    this.stale = false,
    required this.onPin,
    required this.onUnpin,
    this.onMoveUp,
    this.onMoveDown,
  });
  final int index;
  final String label;
  final bool custom;
  final String protocol;

  /// The service does not answer: the route's state is not known now.
  final bool stale;

  /// Raise or lower the route's priority by one place; null when it cannot
  /// move that way (or is not ordered by priority now).
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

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
    final s = stale ? null : status;
    final (String word, Color color) = stale
        ? ('—', Pa.off)
        : error.isNotEmpty
        ? (l.routeBroken, Pa.critical)
        : !connected
        ? (l.routeIdle, Pa.muted)
        : s == null || (reconnecting && s.health != Health.up)
        ? (l.routeChecking, Pa.info)
        : s.health == Health.down
        ? (l.routeDown, Pa.critical)
        : s.active
        ? (l.routeActive, Pa.success)
        : s.health == Health.up
        ? (l.routeReady, Pa.text2)
        : (l.routeChecking, Pa.info);
    final measured = stale ? null : speed;
    // A test's result says so ("test: 212 ms"): it is not the live latency.
    final detail = measured != null
        ? (measured.ok
              ? l.latencyTested(measured.latencyMs)
              : measured.needsVpn
              ? l.speedNeedsVpn
              : l.speedNoAnswer)
        : connected && s != null && s.health == Health.up && s.latencyMs > 0
        ? l.latencyMs(s.latencyMs)
        : '';
    final active = s?.active == true && connected && s?.health != Health.down;
    // Phones, and two narrow columns side by side: the status joins the
    // second line, so the route name keeps the whole width instead of being
    // cut to "VLESS · N…".
    final compact = _ColumnWidth.of(context) < 440;
    // A press on the row switches to this route: it is pinned, as "Pin" in
    // its menu does. Nothing to do on the route already in use, nor while
    // the VPN is off, for a route measured as down or one the core cannot
    // build: a stray press must not take the connection somewhere that does
    // not work (its menu can still pin it).
    final canSwitch = connected && !stale && error.isEmpty && !active && s?.health != Health.down;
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
          _DragNumber(index: index, dragId: stale ? null : dragId, label: label, hint: dragHint),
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
            key: ValueKey('route-menu-$index'),
            tooltip: label,
            color: Pa.popover,
            padding: EdgeInsets.zero,
            style: IconButton.styleFrom(
              minimumSize: touchTargets(context) ? const Size(48, 48) : const Size(34, 34),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: Icon(Icons.more_vert_rounded, color: Pa.muted, size: 20),
            onSelected: (v) => switch (v) {
              'pin' => onPin(),
              'up' => onMoveUp?.call(),
              'down' => onMoveDown?.call(),
              _ => onUnpin?.call(),
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'pin', enabled: connected && !stale && error.isEmpty, child: Text(l.routePin)),
              if (onUnpin != null) PopupMenuItem(value: 'unpin', child: Text(l.routeUnpin)),
              if (!stale && (onMoveUp != null || onMoveDown != null)) ...[
                const PopupMenuDivider(),
                PopupMenuItem(value: 'up', enabled: onMoveUp != null, child: Text(l.routeMoveUp)),
                PopupMenuItem(value: 'down', enabled: onMoveDown != null, child: Text(l.routeMoveDown)),
              ],
            ],
          ),
        ],
      );
}

/// The traffic of the last 24 hours in one card: through the VPN, direct
/// and between devices side by side, the period said once in its title.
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
    // The service gone: the counters stand still, as of its last answer.
    final at = state.statusAt;
    final asOf = state.coreDown && at != null ? l.statAsOf(formatTime(context, at)) : null;
    final items = [(l.statVpn, vpn, Pa.info), (l.statDirect, direct, Pa.success), (l.statMesh, mesh, Pa.mesh)];
    Widget number(int bytes, Color color) => RunningNumber(
      value: bytes,
      format: (v) => formatBytes(l, v),
      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: color),
    );
    final label = TextStyle(color: Pa.muted, fontSize: 13);
    return PaCard(
      key: const Key('home-stats-card'),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: LayoutBuilder(
        builder: (context, c) {
          final width = layoutWidth(context, c.maxWidth);
          // A small title: the card stays as low as the three tiles it replaced.
          final title = Wrap(
            spacing: 10,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(l.statTitle, style: TextStyle(color: Pa.text2, fontSize: 13, fontWeight: FontWeight.w600)),
              if (asOf != null) Text(asOf, style: TextStyle(color: Pa.muted, fontSize: 12)),
            ],
          );
          // Too narrow for three columns (a small phone, a large font):
          // one line each, the figure at the end.
          if (width < 330) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                title,
                const SizedBox(height: 6),
                for (final (text, bytes, color) in items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      children: [
                        Expanded(child: Text(text, style: label)),
                        const SizedBox(width: 12),
                        number(bytes, color),
                      ],
                    ),
                  ),
              ],
            );
          }
          final columns = [
            for (final (i, (text, bytes, color)) in items.indexed) ...[
              if (i > 0) const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(text, style: label),
                    const SizedBox(height: 2),
                    number(bytes, color),
                  ],
                ),
              ),
            ],
          ];
          // A wide card (the desktop window): the title is a column of its
          // own, so the card is no taller than one row of figures.
          if (width >= 640) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: title),
                const SizedBox(width: 16),
                ...columns,
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              title,
              const SizedBox(height: 6),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: columns),
            ],
          );
        },
      ),
    );
  }
}

class _QuickAdd extends StatefulWidget {
  const _QuickAdd({required this.state});
  final AppState state;

  @override
  State<_QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends State<_QuickAdd> {
  late final _ctrl = DraftController(widget.state, 'quick-add');

  /// What came of the last Add: its words and whether it worked. Typing
  /// again puts the live reading of the field in its place.
  (String, bool)? _result;
  late String _text = _ctrl.text;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_changed);
  }

  void _changed() {
    if (_ctrl.text == _text) return;
    setState(() {
      _text = _ctrl.text;
      _result = null;
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final typed = _ctrl.text;
    if (typed.trim().isEmpty) return;
    final detected = detectRule(typed, apps: appRulesWork);
    if (detected == null) {
      // Not silently: the line under the field says it in red.
      setState(() => _result = (_nothing(l), false));
      return;
    }
    final state = widget.state;
    await state.addRule(LocalRule(kind: detected.kind, value: detected.value, action: RuleAction.direct));
    final failed = state.actionError == null ? null : errorText(l, state.errorCode, state.actionError);
    if (failed == null) _ctrl.done(typed);
    if (!mounted) {
      if (failed != null) showNote(messenger, failed, failed: true);
      return;
    }
    setState(() => _result = failed != null ? (failed, false) : (l.ruleNowDirect(isolate(detected.value)), true));
  }

  String _nothing(AppLocalizations l) => appRulesWork ? l.detectedNothing : l.detectedNothingNoApps;

  /// The line under the field: the result of the last Add, what the typed
  /// text was read as, or what can be typed.
  (String, Color) _line(AppLocalizations l) {
    final result = _result;
    if (result != null) return (result.$1, result.$2 ? Pa.success : Pa.critical);
    if (_text.trim().isEmpty) {
      // Only Windows has an .exe to send direct.
      return (Platform.isWindows ? l.quickAddHint : l.quickAddHintPhone, Pa.muted);
    }
    final d = detectRule(_text, apps: appRulesWork);
    if (d == null) return (_nothing(l), Pa.critical);
    return (
      switch (d.kind) {
        RuleKind.domain => l.detectedSite(isolate(d.value)),
        RuleKind.ip => l.detectedIp(isolate(d.value)),
        RuleKind.app => l.detectedApp(isolate(d.value)),
      },
      Pa.text2,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final (line, color) = _line(l);
    final field = TextField(
      key: const Key('quick-add-field'),
      controller: _ctrl,
      onSubmitted: (_) => _add(),
      decoration: const InputDecoration(hintText: 'example.com'),
    );
    final button = FilledButton(
      key: const Key('quick-add-button'),
      onPressed: widget.state.busy ? null : _add,
      child: Text(l.add),
    );
    // A phone or a large font: the field keeps the whole width and the
    // button goes under it, instead of squeezing the field to nothing.
    final stacked = layoutWidth(context) < 600 || textScaleOf(context) > 1.2;
    return PaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(Platform.isWindows ? l.quickAddTitle : l.quickAddTitleNoApps),
          const SizedBox(height: 10),
          if (stacked) ...[
            field,
            const SizedBox(height: 8),
            button,
          ] else
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: field),
                  const SizedBox(width: 10),
                  button,
                ],
              ),
            ),
          const SizedBox(height: 8),
          Semantics(
            liveRegion: _result != null,
            child: Text(line, key: const Key('quick-add-line'), style: TextStyle(color: color, fontSize: 13)),
          ),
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
      padding: titleActionPadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(
            l.recentEvents,
            trailing: Flush(
              end: true,
              child: TextButton(
                onPressed: openActivity,
                child: Text(l.openActivity, style: TextStyle(color: Pa.text2, fontSize: 13)),
              ),
            ),
          ),
          SizedBox(height: touchTargets(context) ? 0 : 6),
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

/// [s] as a run of its own direction (FSI ... PDI): a route's Latin name in
/// an Arabic sentence keeps its place instead of turning the arrow around.
String isolate(String s) => '\u2068$s\u2069';

String eventText(AppLocalizations l, CoreStatus? st, RouteEvent e) => switch (e.kind) {
  'switched' => l.eventSwitched(
    isolate(e.from.isEmpty ? '—' : (st?.labelFor(e.from) ?? e.from)),
    isolate(st?.labelFor(e.to) ?? e.to),
  ),
  'all_down' => l.eventAllDown,
  'config_refresh' => l.eventRefresh,
  'network_changed' => l.eventNetwork,
  _ => e.reason,
};

/// A new version is downloaded and verified: what is new in it, that the VPN
/// stops for a moment while it installs, and one press to install it (not
/// while the service that installs it is gone).
class _UpdateBanner extends StatelessWidget {
  const _UpdateBanner({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final coreDown = state.coreDown;
    final text = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.system_update_alt_rounded, color: Pa.info, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            l.updateBanner(state.update.latest),
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, height: 1.3),
          ),
        ),
      ],
    );
    final buttons = Wrap(
      alignment: WrapAlignment.end,
      spacing: 8,
      runSpacing: 6,
      children: [
        TextButton.icon(
          key: const Key('update-notes'),
          onPressed: () => openInBrowser(appReleasesUrl),
          icon: const Icon(Icons.open_in_new_rounded, size: 17),
          label: Text(l.aboutWhatsNew),
        ),
        FilledButton(
          key: const Key('update-install'),
          onPressed: state.busy || coreDown ? null : () => reported(context, state, state.installUpdate),
          child: Text(l.updateInstallButton),
        ),
      ],
    );
    return PaCard(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [text, const SizedBox(height: 8), buttons],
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
        // The mode lasts until the VPN goes off: said above the choices.
        PopupMenuItem<String>(
          enabled: false,
          height: 32,
          child: Text(l.modeTitle, style: TextStyle(color: Pa.muted, fontSize: 12, fontWeight: FontWeight.w600)),
        ),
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

/// The routes card's actions on a phone, behind one menu with whole tap
/// targets and words: test the routes' latency, edit the groups.
class _RoutesMenu extends StatelessWidget {
  const _RoutesMenu({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PopupMenuButton<String>(
      key: const Key('routes-actions'),
      tooltip: l.routesActions,
      color: Pa.popover,
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
      icon: state.speedTesting
          ? SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Pa.accent))
          : Icon(Icons.more_vert_rounded, color: Pa.muted, size: 22),
      onSelected: (v) => v == 'speed' ? state.runSpeedTest() : showRouteGroupsEditor(context, state),
      itemBuilder: (_) => [
        PopupMenuItem(
          key: const Key('speed-test'),
          value: 'speed',
          enabled: !state.speedTesting,
          child: Row(
            children: [
              Icon(Icons.speed_rounded, size: 20, color: Pa.muted),
              const SizedBox(width: 12),
              Flexible(child: Text(l.speedTest)),
            ],
          ),
        ),
        PopupMenuItem(
          key: const Key('groups-edit'),
          value: 'groups',
          child: Row(
            children: [
              Icon(Icons.folder_copy_outlined, size: 20, color: Pa.muted),
              const SizedBox(width: 12),
              Flexible(child: Text(l.groupsEdit)),
            ],
          ),
        ),
      ],
    );
  }
}

/// "Pinned manually" in the routes card's header, as a button that brings
/// the automatic switching back.
class _UnpinHint extends StatelessWidget {
  const _UnpinHint({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Tooltip(
      message: l.routeUnpin,
      child: TextButton.icon(
        key: const Key('routes-unpin'),
        onPressed: state.busy ? null : () => state.pin(null),
        style: TextButton.styleFrom(
          foregroundColor: Pa.text2,
          minimumSize: layoutWidth(context) < 600 ? const Size(48, 48) : const Size(32, 32),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        icon: const Icon(Icons.push_pin_outlined, size: 15),
        // The size on the text, not in the button's `textStyle`: that one
        // replaces the theme's style together with its font.
        label: Text('${l.routesPinnedHint} · ${l.routeUnpin}', style: const TextStyle(fontSize: 12)),
      ),
    );
  }
}

/// Tests every route's latency (also with the VPN off); spins while it runs.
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
class _ClipboardBanner extends StatefulWidget {
  const _ClipboardBanner({super.key, required this.state, required this.locale});
  final AppState state;
  final LocaleController locale;

  @override
  State<_ClipboardBanner> createState() => _ClipboardBannerState();
}

class _ClipboardBannerState extends State<_ClipboardBanner> {
  AppState get state => widget.state;

  /// Why the last press of Add failed: the card stays, to try again.
  String? _error;

  Future<void> _accept(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final offer = state.clipboardOffer;
    if (offer == null) return;
    if (offer.kind == OfferKind.enroll) {
      state.dismissClipboardOffer();
      await openConnectStep(context, state, widget.locale, offer);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _error = null);
    final added = await state.acceptClipboardOffer();
    if (added == null) {
      if (mounted) setState(() => _error = errorText(l, state.errorCode, state.actionError));
      return;
    }
    messenger.showSnackBar(
      SnackBar(content: Text(state.lastAddedServices > 0 ? l.proxyAddedForServices : l.customRoutesAdded(added))),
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
                    if (_error != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _error!,
                        key: const Key('clipboard-offer-error'),
                        style: TextStyle(color: Pa.critical, fontSize: 13),
                      ),
                    ],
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
    // A phone drags after a long press, so a swipe over the number still
    // scrolls the page; the route's menu moves it too.
    final touch = Platform.isAndroid || Platform.isIOS;
    final draggable = touch
        ? LongPressDraggable<String>(data: id, feedback: feedback, childWhenDragging: dimmed, child: tile)
        : Draggable<String>(data: id, feedback: feedback, childWhenDragging: dimmed, child: tile);
    // A tooltip opens on a long press too: on a phone it would fight the drag.
    if (touch) return draggable;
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

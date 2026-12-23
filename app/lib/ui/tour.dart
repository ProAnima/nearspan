import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';

/// Where the tour points. A widget marks its place with [TourAnchor] and the
/// tour asks for it by name. Not a GlobalKey: while two sections cross-fade
/// the same place is in the tree twice.
class TourAnchors {
  final _marks = <String, List<BuildContext>>{};

  void _add(String id, BuildContext context) => (_marks[id] ??= []).add(context);
  void _remove(String id, BuildContext context) => _marks[id]?.remove(context);

  /// The place of [id] on the screen; null while it is not laid out. Of two
  /// places with one name the newer answers.
  Rect? rect(String id) {
    for (final context in (_marks[id] ?? const <BuildContext>[]).reversed) {
      if (!context.mounted) continue;
      final box = context.findRenderObject();
      if (box is RenderBox && box.attached && box.hasSize) return box.localToGlobal(Offset.zero) & box.size;
    }
    return null;
  }

  /// Scrolls the place of [id] into view, when it is inside a scrolled page
  /// (a phone with a large font, a banner above the button); [alignment] 0
  /// brings it to the top, leaving the room under it to the card.
  void reveal(String id, {double alignment = 0.3}) {
    for (final context in (_marks[id] ?? const <BuildContext>[]).reversed) {
      if (!context.mounted) continue;
      Scrollable.ensureVisible(context, alignment: alignment);
      return;
    }
  }
}

/// Marks [child] as the place named [id]. Without [anchors] it does nothing.
class TourAnchor extends StatefulWidget {
  const TourAnchor({super.key, required this.anchors, required this.id, required this.child});
  final TourAnchors? anchors;
  final String id;
  final Widget child;

  @override
  State<TourAnchor> createState() => _TourAnchorState();
}

class _TourAnchorState extends State<TourAnchor> {
  @override
  void initState() {
    super.initState();
    widget.anchors?._add(widget.id, context);
  }

  @override
  void didUpdateWidget(TourAnchor old) {
    super.didUpdateWidget(old);
    if (old.anchors != widget.anchors || old.id != widget.id) {
      old.anchors?._remove(old.id, context);
      widget.anchors?._add(widget.id, context);
    }
  }

  @override
  void dispose() {
    widget.anchors?._remove(widget.id, context);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The side of its target a card would rather stand on.
enum TourSide { below, above, end }

/// What a card shows above its title.
enum TourHero { none, mark, done }

/// One card of the tour.
class TourStep {
  const TourStep({
    required this.title,
    required this.body,
    this.target,
    this.reveal,
    this.side = TourSide.below,
    this.radius = Pa.radiusControl,
    this.pad = 6,
    this.hero = TourHero.none,
    this.points = const [],
  });
  final String title;
  final String body;

  /// Short lines under the body: what can be done in the place.
  final List<String> points;

  /// The place to light, in screen coordinates. Without it, or while it
  /// answers null, the card stands in the middle of the window.
  final Rect? Function()? target;

  /// Brings the place on screen before the light turns to it.
  final VoidCallback? reveal;
  final TourSide side;

  /// The corners of the light.
  final double radius;

  /// Air between the place and the edge of its light; less where a
  /// neighbour stands close (the entries of the sidebar).
  final double pad;
  final TourHero hero;
}

/// The introduction: the window dims, a light with a breathing ring shows
/// one place at a time, and a card beside it says what the place is for.
/// Between steps the light and the card glide to the next place.
///
/// Enter and → go on, ← goes back, Esc skips. The app under the tour gets no
/// taps and no keys. With animations switched off in the system nothing
/// glides or breathes.
class TourOverlay extends StatefulWidget {
  const TourOverlay({super.key, required this.steps, required this.onClose});
  final List<TourStep> steps;

  /// The tour is over: finished or skipped.
  final VoidCallback onClose;

  @override
  State<TourOverlay> createState() => _TourOverlayState();
}

class _TourOverlayState extends State<TourOverlay> with TickerProviderStateMixin, WidgetsBindingObserver {
  int _index = 0;

  // The light moves from one place to another. Null is "nowhere": the light
  // closes into the middle of the window.
  Rect? _from;
  Rect? _to;
  double _fromRadius = Pa.radiusControl;
  double _toRadius = Pa.radiusControl;

  // The card starts a move from where it stood, whatever its size was.
  Offset? _cardFrom;
  final _spot = _CardSpot();

  bool _still = false;
  Timer? _watch;

  late final _enter = AnimationController(vsync: this, duration: Pa.motion);
  late final _move = AnimationController(vsync: this, duration: Pa.tourMove, value: 1);
  late final _pulse = AnimationController(vsync: this, duration: Pa.tourPulse);
  late final _fade = CurvedAnimation(parent: _enter, curve: Curves.easeOutCubic);
  late final _glide = CurvedAnimation(parent: _move, curve: Pa.easeMove);
  final _scope = FocusScopeNode(debugLabel: 'tour');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _enter.forward();
    // The window under the tour still lives (a banner, a resize, a section
    // that is fading in): the light follows its target.
    _watch = Timer.periodic(const Duration(milliseconds: 400), (_) => _aim());
    WidgetsBinding.instance.addPostFrameCallback((_) => _aim(jump: true));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _enter.value = 1;
      _move.value = 1;
      _pulse
        ..stop()
        ..value = 0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  @override
  void didChangeMetrics() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _aim());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _watch?.cancel();
    _fade.dispose();
    _glide.dispose();
    _enter.dispose();
    _move.dispose();
    _pulse.dispose();
    _scope.dispose();
    super.dispose();
  }

  TourStep get _step => widget.steps[_index.clamp(0, widget.steps.length - 1)];

  /// The lit place of [step] in this overlay; null when there is nothing to
  /// point at.
  Rect? _holeOf(TourStep step, RenderBox box) {
    final place = step.target?.call();
    if (place == null) return null;
    final lit = (box.globalToLocal(place.topLeft) & place.size).inflate(step.pad);
    final seen = lit.intersect((Offset.zero & box.size).deflate(4));
    // Scrolled away or outside the window.
    if (seen.width < lit.width / 2 || seen.height < lit.height / 2) return null;
    return seen;
  }

  /// Turns the light to the current step's place: at once with [jump],
  /// otherwise gliding from wherever it is now.
  void _aim({bool jump = false}) {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final step = _step;
    final hole = _holeOf(step, box);
    if (!jump && hole == _to) return;
    final radius = step.radius;
    final at = _glide.value;
    setState(() {
      if (jump || _still) {
        _from = hole;
        _fromRadius = radius;
        _cardFrom = null;
      } else {
        _from = Rect.lerp(_resolve(_from, box.size), _resolve(_to, box.size), at);
        _fromRadius = lerpDouble(_fromRadius, _toRadius, at)!;
        _cardFrom = _spot.at;
      }
      _to = hole;
      _toRadius = radius;
    });
    if (jump || _still) {
      _move.value = 1;
    } else {
      _move.forward(from: 0);
    }
  }

  void _go(int by) {
    final next = _index + by;
    if (next < 0) return;
    if (next >= widget.steps.length) {
      widget.onClose();
      return;
    }
    setState(() => _index = next);
    widget.steps[next].reveal?.call();
    _aim();
    // Again after the frame, and once more after the next: a page that was
    // opened or scrolled for this step is laid out only then.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _aim();
      WidgetsBinding.instance.addPostFrameCallback((_) => _aim());
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  Duration _time(Duration time) => _still ? const Duration(milliseconds: 1) : time;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final step = _step;
    // Android's Back ends the tour instead of leaving the app.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onClose();
      },
      child: _layers(l, step),
    );
  }

  Widget _layers(AppLocalizations l, TourStep step) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return BlockSemantics(
      child: FadeTransition(
        opacity: _fade,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // The dimmed window. It takes every tap, so the app under it
            // stays as it is; a tap past the card returns the keys to it.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _scope.requestFocus(),
              // The ring breathes on a layer of its own: the card is not
              // repainted with it.
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _LightPainter(
                    from: _from,
                    to: _to,
                    fromRadius: _fromRadius,
                    toRadius: _toRadius,
                    glide: _glide,
                    pulse: _pulse,
                  ),
                ),
              ),
            ),
            CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
                // Forward is where the text goes: to the left in Arabic.
                const SingleActivator(LogicalKeyboardKey.arrowRight): () => _go(rtl ? -1 : 1),
                const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _go(rtl ? 1 : -1),
              },
              child: FocusScope(
                node: _scope,
                autofocus: true,
                child: CustomSingleChildLayout(
                  delegate: _CardLayout(
                    from: _cardFrom,
                    to: _to,
                    side: step.side,
                    glide: _glide,
                    spot: _spot,
                    margin: const EdgeInsets.all(16) + MediaQuery.paddingOf(context),
                    // A larger font gets a somewhat wider card.
                    maxWidth: 360 * textScaleOf(context).clamp(1.0, 1.3),
                    direction: Directionality.of(context),
                  ),
                  // The card's text grows with the system's up to 150 %: more
                  // would leave no room for the place it explains.
                  child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.5, child: _card(l, step)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(AppLocalizations l, TourStep step) {
    final total = widget.steps.length;
    final last = _index == total - 1;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: step.title,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Pa.radiusCard),
          boxShadow: [
            const BoxShadow(color: Color(0x80000000), blurRadius: 40, offset: Offset(0, 14)),
            BoxShadow(color: Pa.accent.withValues(alpha: 0.10), blurRadius: 44),
          ],
        ),
        child: Material(
          color: Pa.popover,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Pa.radiusCard),
            side: BorderSide(color: Pa.lineSelected),
          ),
          // The header and the buttons stay; only the text between them
          // scrolls when the card is taller than its room (a small phone
          // with a large font).
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(18, 10, 10, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Where the tour is: the steps passed are filled, the current
                // one is long; then "2 / 8" and Skip, always in sight.
                Row(
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        // The dots only where they fit: the count says it too.
                        builder: (context, c) => c.maxWidth < total * 12 + 14
                            ? const SizedBox.shrink()
                            : Row(
                                children: [
                                  for (var i = 0; i < total; i++)
                                    AnimatedContainer(
                                      duration: _time(Pa.motion),
                                      curve: Curves.easeOutCubic,
                                      margin: const EdgeInsetsDirectional.only(end: 6),
                                      width: i == _index ? 20 : 6,
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: i <= _index ? Pa.accent : Pa.trackOff,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                    ),
                                ],
                              ),
                      ),
                    ),
                    ExcludeSemantics(
                      child: Text('${_index + 1} / $total', style: TextStyle(color: Pa.muted, fontSize: 12)),
                    ),
                    if (!last) ...[
                      const SizedBox(width: 4),
                      TextButton(
                        key: const ValueKey('tour-skip'),
                        onPressed: widget.onClose,
                        style: TextButton.styleFrom(
                          foregroundColor: Pa.muted,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: const Size(0, 36),
                        ),
                        child: Text(l.tourSkip),
                      ),
                    ] else
                      // As tall as the Skip button, so the card does not jump.
                      const SizedBox(width: 8, height: 36),
                  ],
                ),
                const SizedBox(height: 6),
                Flexible(
                  child: SingleChildScrollView(
                    primary: false,
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: Semantics(
                      liveRegion: true,
                      child: StepSwitcher(
                        child: Column(
                          key: ValueKey(_index),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (step.hero == TourHero.mark) ...[
                              const Align(alignment: AlignmentDirectional.centerStart, child: BrandMark(size: 48)),
                              const SizedBox(height: 14),
                            ],
                            if (step.hero == TourHero.done) ...[
                              const Align(alignment: AlignmentDirectional.centerStart, child: _DoneBadge()),
                              const SizedBox(height: 14),
                            ],
                            Text(
                              step.title,
                              style: TextStyle(
                                color: Pa.text,
                                fontSize: step.hero == TourHero.none ? 17 : 20,
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(step.body, style: TextStyle(color: Pa.text2, fontSize: 14, height: 1.45)),
                            if (step.points.isNotEmpty) const SizedBox(height: 6),
                            for (final point in step.points)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      margin: const EdgeInsetsDirectional.only(top: 7, end: 10),
                                      width: 6,
                                      height: 6,
                                      decoration: BoxDecoration(color: Pa.accent, shape: BoxShape.circle),
                                    ),
                                    Expanded(
                                      child: Text(
                                        point,
                                        style: TextStyle(color: Pa.text, fontSize: 13.5, height: 1.4),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // The way on, at the end; they fold onto two lines only where
                // even two buttons do not fit.
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (_index > 0)
                        OutlinedButton(
                          key: const ValueKey('tour-back'),
                          onPressed: () => _go(-1),
                          child: Text(l.back),
                        ),
                      FilledButton(
                        key: const ValueKey('tour-next'),
                        autofocus: true,
                        onPressed: () => _go(1),
                        child: Text(_index == 0 ? l.tourStart : (last ? l.tourDone : l.next)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A closed light: a point in the middle of the window.
Rect _resolve(Rect? hole, Size size) => hole ?? Rect.fromCenter(center: size.center(Offset.zero), width: 0, height: 0);

/// The dimmed window with the lit place cut out of it, and the ring.
class _LightPainter extends CustomPainter {
  _LightPainter({
    required this.from,
    required this.to,
    required this.fromRadius,
    required this.toRadius,
    required this.glide,
    required this.pulse,
  }) : super(repaint: Listenable.merge([glide, pulse]));
  final Rect? from;
  final Rect? to;
  final double fromRadius;
  final double toRadius;
  final Animation<double> glide;
  final Animation<double> pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final hole = Rect.lerp(_resolve(from, size), _resolve(to, size), glide.value)!;
    final radius = math.min(lerpDouble(fromRadius, toRadius, glide.value)!, hole.shortestSide / 2);
    final shape = RRect.fromRectAndRadius(hole, Radius.circular(radius));
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(shape),
      Paint()..color = Pa.scrim,
    );
    // The ring comes with the light: a closed light has none.
    final shown = (hole.shortestSide / 24).clamp(0.0, 1.0);
    if (shown <= 0) return;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Pa.accent.withValues(alpha: shown);
    canvas.drawRRect(shape.inflate(3), line);
    // Its breath: a second ring that widens and fades.
    final breath = Curves.easeOut.transform(pulse.value);
    if (breath > 0) {
      line.color = Pa.accent.withValues(alpha: shown * 0.5 * (1 - breath));
      canvas.drawRRect(shape.inflate(3 + 14 * breath), line);
    }
  }

  @override
  bool shouldRepaint(_LightPainter old) =>
      old.from != from || old.to != to || old.fromRadius != fromRadius || old.toRadius != toRadius;
}

/// Where the card stood at its last layout.
class _CardSpot {
  Offset? at;
}

/// Stands the card beside the lit place: on the side asked for, or on the
/// first of the others that has room; in the middle when nothing is lit.
/// A card taller than any room beside the place gets the largest of them
/// and scrolls its text, so it never covers what it explains; only where
/// even that room is too small it stands over the place, at an edge.
/// [TourSide.end] is the side the text runs to: the left in Arabic, where
/// the sidebar stands on the right.
class _CardLayout extends SingleChildLayoutDelegate {
  _CardLayout({
    required this.from,
    required this.to,
    required this.side,
    required this.glide,
    required this.spot,
    required this.margin,
    required this.maxWidth,
    required this.direction,
  }) : super(relayout: glide);

  /// Where the card comes from; null: it is already in its place.
  final Offset? from;
  final Rect? to;
  final TourSide side;
  final Animation<double> glide;
  final _CardSpot spot;
  final EdgeInsets margin;
  final double maxWidth;
  final TextDirection direction;

  static const _gap = 14.0;

  /// Below this a card has no room to say anything: it may cover the place.
  static const _least = 180.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final width = math.max(0.0, math.min(maxWidth, constraints.maxWidth - margin.horizontal));
    final area = margin.deflateRect(Offset.zero & constraints.biggest);
    var height = math.max(0.0, area.height);
    final hole = to;
    if (hole != null) {
      // The room on each side of the place; beside it only where the whole
      // card's width fits.
      final rooms = [
        area.bottom - hole.bottom - _gap,
        hole.top - _gap - area.top,
        if (area.right - hole.right - _gap >= width || hole.left - _gap - area.left >= width) area.height,
      ];
      final best = rooms.reduce(math.max);
      if (best >= _least) height = math.min(height, best);
    }
    return BoxConstraints(maxWidth: width, maxHeight: height);
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final target = _place(size, childSize);
    final at = Offset.lerp(from ?? target, target, glide.value)!;
    spot.at = at;
    return at;
  }

  Offset _place(Size size, Size card) {
    final area = margin.deflateRect(Offset.zero & size);
    double fit(double value, double low, double high) => high < low ? low : value.clamp(low, high);
    final hole = to;
    if (hole == null) {
      return Offset(area.left + (area.width - card.width) / 2, area.top + (area.height - card.height) / 2);
    }
    final x = fit(hole.center.dx - card.width / 2, area.left, area.right - card.width);
    final y = fit(hole.center.dy - card.height / 2, area.top, area.bottom - card.height);
    final below = Offset(x, hole.bottom + _gap);
    final above = Offset(x, hole.top - _gap - card.height);
    final right = Offset(hole.right + _gap, y);
    final left = Offset(hole.left - _gap - card.width, y);
    final rtl = direction == TextDirection.rtl;
    final end = rtl ? left : right;
    final start = rtl ? right : left;
    bool fits(Offset at) =>
        at.dx >= area.left - 0.5 &&
        at.dy >= area.top - 0.5 &&
        at.dx + card.width <= area.right + 0.5 &&
        at.dy + card.height <= area.bottom + 0.5;
    final order = switch (side) {
      TourSide.below => [below, above, end, start],
      TourSide.above => [above, below, end, start],
      TourSide.end => [end, below, above, start],
    };
    for (final at in order) {
      if (fits(at)) return at;
    }
    // No room beside the place: the card stays whole, in the freer half.
    return Offset(x, hole.center.dy < size.height / 2 ? area.bottom - card.height : area.top);
  }

  @override
  bool shouldRelayout(_CardLayout old) =>
      old.from != from ||
      old.to != to ||
      old.side != side ||
      old.margin != margin ||
      old.maxWidth != maxWidth ||
      old.direction != direction;
}

/// "Done": the check in a mint ring, as on the last step of the first start.
class _DoneBadge extends StatelessWidget {
  const _DoneBadge();

  @override
  Widget build(BuildContext context) => Container(
    width: 52,
    height: 52,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: Pa.success, width: 2.5),
      // A short glow: the card's edge is close and would cut a wide one.
      boxShadow: [BoxShadow(color: Pa.success.withValues(alpha: 0.18), blurRadius: 14)],
    ),
    child: Icon(Icons.check_rounded, color: Pa.success, size: 28),
  );
}

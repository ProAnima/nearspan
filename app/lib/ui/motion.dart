import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/proanima_tokens.dart';
import '../theme/tokens.dart';

/// Motion of the ProAnima brand (ProAnimaMotion) in the widgets Nearspan
/// shares between screens. Everything here stands still when the system asks
/// for reduced motion: the end state shows at once.
bool reducedMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Fades [child] in with a short rise when it first appears, [order] steps
/// of the brand's stagger after the first. It changes neither size nor
/// layout: only how the child is painted.
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.order = 0, this.enabled = true});
  final Widget child;
  final int order;

  /// False shows the child as it is (a screen seen before).
  final bool enabled;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  // The wait before the rise is part of the same animation, so a frame
  // that comes late never leaves the child hidden.
  late final Duration _wait = ProAnimaMotion.stagger * widget.order;
  late final AnimationController _c = AnimationController(vsync: this, duration: _wait + ProAnimaMotion.slow);
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: Interval(_wait.inMicroseconds / _c.duration!.inMicroseconds, 1, curve: ProAnimaMotion.easeEnter),
  );

  @override
  void initState() {
    super.initState();
    if (!widget.enabled) {
      _c.value = 1;
      return;
    }
    _c.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reducedMotion(context)) _c.value = 1;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _t,
    child: widget.child,
    builder: (context, child) => Opacity(
      opacity: _t.value,
      child: Transform.translate(offset: Offset(0, 8 * (1 - _t.value)), child: child),
    ),
  );
}

/// A number that runs to its new value instead of jumping: the traffic
/// counters. [format] turns the running value into text.
class RunningNumber extends StatelessWidget {
  const RunningNumber({super.key, required this.value, required this.format, this.style});
  final int value;
  final String Function(int value) format;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: value.toDouble()),
    duration: reducedMotion(context) ? Duration.zero : ProAnimaMotion.draw,
    curve: ProAnimaMotion.easeStandard,
    builder: (context, v, _) => Text(format(v.round()), style: style),
  );
}

/// The living background of the first start and the questions before the
/// app: points of a network drift slowly, and the ones close to each other
/// are joined by a thin line in the accent colour, as Nearspan joins devices.
class NetworkBackdrop extends StatefulWidget {
  const NetworkBackdrop({super.key, required this.child});
  final Widget child;

  @override
  State<NetworkBackdrop> createState() => _NetworkBackdropState();
}

class _NetworkBackdropState extends State<NetworkBackdrop> with SingleTickerProviderStateMixin {
  // One slow cycle; the points move on closed curves, so the loop has no seam.
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 60));
  final _points = List.generate(26, (i) {
    final r = math.Random(7 + i * 31);
    return _Drift(
      r.nextDouble(),
      r.nextDouble(),
      0.02 + r.nextDouble() * 0.04,
      r.nextDouble() * math.pi * 2,
      1 + r.nextInt(2),
    );
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reducedMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      RepaintBoundary(
        child: CustomPaint(
          painter: _NetworkPainter(
            time: _c,
            points: _points,
            accent: Pa.accent,
            dot: Pa.dark ? 0.55 : 0.45,
            line: Pa.dark ? 0.16 : 0.14,
            glow: Pa.accent.withValues(alpha: Pa.dark ? 0.10 : 0.07),
          ),
        ),
      ),
      widget.child,
    ],
  );
}

class _Drift {
  const _Drift(this.x, this.y, this.radius, this.phase, this.turns);
  final double x, y, radius, phase;
  final int turns;

  Offset at(double t, Size size) {
    final a = phase + t * math.pi * 2 * turns;
    return Offset((x + radius * math.cos(a)) * size.width, (y + radius * math.sin(a * 1.3)) * size.height);
  }
}

class _NetworkPainter extends CustomPainter {
  _NetworkPainter({
    required this.time,
    required this.points,
    required this.accent,
    required this.dot,
    required this.line,
    required this.glow,
  }) : super(repaint: time);
  final Animation<double> time;
  final List<_Drift> points;
  final Color accent;
  final double dot;
  final double line;
  final Color glow;

  @override
  void paint(Canvas canvas, Size size) {
    // A soft light behind the middle, where the card stands.
    final centre = size.center(Offset.zero);
    canvas.drawCircle(
      centre,
      size.shortestSide * 0.6,
      Paint()
        ..shader = RadialGradient(
          colors: [glow, glow.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: centre, radius: size.shortestSide * 0.6)),
    );
    final at = [for (final p in points) p.at(time.value, size)];
    final reach = size.shortestSide * 0.28;
    final stroke = Paint()..strokeWidth = 1;
    for (var i = 0; i < at.length; i++) {
      for (var j = i + 1; j < at.length; j++) {
        final d = (at[i] - at[j]).distance;
        if (d > reach) continue;
        stroke.color = accent.withValues(alpha: line * (1 - d / reach));
        canvas.drawLine(at[i], at[j], stroke);
      }
    }
    final fill = Paint()..color = accent.withValues(alpha: dot);
    for (final p in at) {
      canvas.drawCircle(p, 2, fill);
    }
  }

  @override
  bool shouldRepaint(_NetworkPainter old) =>
      old.accent != accent || old.dot != dot || old.line != line || old.glow != glow;
}

/// A check mark that draws itself inside a ring: the end of the first start.
class DrawnCheck extends StatefulWidget {
  const DrawnCheck({super.key, this.size = 76});
  final double size;

  @override
  State<DrawnCheck> createState() => _DrawnCheckState();
}

class _DrawnCheckState extends State<DrawnCheck> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: ProAnimaMotion.draw * 2);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reducedMotion(context)) {
      _c.value = 1;
    } else if (_c.value == 0) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    child: SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(painter: _CheckPainter(_c.value, Pa.success)),
      ),
    ),
  );
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.t, this.colour);
  final double t;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final ring = ProAnimaMotion.easeDraw.transform((t * 2).clamp(0.0, 1.0));
    final tick = ProAnimaMotion.easeDraw.transform(((t - 0.45) / 0.55).clamp(0.0, 1.0));
    final r = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = colour;
    canvas.drawCircle(r.center, size.width / 2 - 6, Paint()..color = colour.withValues(alpha: 0.10 * ring));
    canvas.drawArc(r.deflate(6), -math.pi / 2, math.pi * 2 * ring, false, paint);
    if (tick > 0) {
      final path = Path()
        ..moveTo(size.width * 0.31, size.height * 0.52)
        ..lineTo(size.width * 0.45, size.height * 0.65)
        ..lineTo(size.width * 0.70, size.height * 0.38);
      final metric = path.computeMetrics().first;
      canvas.drawPath(metric.extractPath(0, metric.length * tick), paint..strokeWidth = 3.5);
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t || old.colour != colour;
}

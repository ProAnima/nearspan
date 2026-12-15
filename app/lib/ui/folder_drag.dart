import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../theme/proanima_tokens.dart';
import '../theme/tokens.dart';

/// Devices move between the device's own folders by drag and drop. A mouse
/// drags a row at once; a finger holds it first, so the list still scrolls.
/// The folder menu of each row stays the keyboard and screen reader way.
/// Near the top or the bottom of the page the page scrolls, so a folder out
/// of sight can still be reached.
class DraggableDevice extends StatefulWidget {
  const DraggableDevice({
    super.key,
    required this.device,
    required this.enabled,
    required this.onDragging,
    required this.child,
  });
  final MeshDevice device;

  /// The list offers own folders to drop on; otherwise just [child].
  final bool enabled;

  /// The name of the device while it is dragged, null once it is let go.
  final ValueChanged<String?> onDragging;
  final Widget child;

  @override
  State<DraggableDevice> createState() => _DraggableDeviceState();
}

class _DraggableDeviceState extends State<DraggableDevice> {
  EdgeDraggingAutoScroller? _scroller;

  void _started() => widget.onDragging(widget.device.name);

  void _moved(DragUpdateDetails details) {
    final scrollable = Scrollable.maybeOf(context);
    if (scrollable == null) return;
    _scroller ??= EdgeDraggingAutoScroller(scrollable, velocityScalar: 30, onScrollViewScrolled: () {});
    _scroller!.startAutoScrollIfNecessary(Rect.fromCenter(center: details.globalPosition, width: 48, height: 48));
  }

  void _ended(DraggableDetails _) {
    _scroller?.stopAutoScroll();
    widget.onDragging(null);
  }

  @override
  void dispose() {
    _scroller?.stopAutoScroll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    if (!widget.enabled) return child;
    final feedback = _DragFeedback(device: widget.device);
    final dimmed = Opacity(opacity: 0.45, child: child);
    return MouseRegion(
      cursor: SystemMouseCursors.grab,
      child: _MouseDraggable<MeshDevice>(
        data: widget.device,
        feedback: feedback,
        childWhenDragging: dimmed,
        onDragStarted: _started,
        onDragUpdate: _moved,
        onDragEnd: _ended,
        child: _TouchDraggable<MeshDevice>(
          data: widget.device,
          feedback: feedback,
          childWhenDragging: dimmed,
          onDragStarted: _started,
          onDragUpdate: _moved,
          onDragEnd: _ended,
          child: child,
        ),
      ),
    );
  }
}

/// Starts at once, for a mouse or a trackpad only.
class _MouseDraggable<T extends Object> extends Draggable<T> {
  const _MouseDraggable({
    super.data,
    required super.feedback,
    super.childWhenDragging,
    super.onDragStarted,
    super.onDragUpdate,
    super.onDragEnd,
    required super.child,
  });

  @override
  MultiDragGestureRecognizer createRecognizer(GestureMultiDragStartCallback onStart) =>
      ImmediateMultiDragGestureRecognizer(
        supportedDevices: const {PointerDeviceKind.mouse, PointerDeviceKind.trackpad},
        allowedButtonsFilter: allowedButtonsFilter,
      )..onStart = onStart;
}

/// Starts after a long press, for a finger or a stylus only.
class _TouchDraggable<T extends Object> extends LongPressDraggable<T> {
  const _TouchDraggable({
    super.data,
    required super.feedback,
    super.childWhenDragging,
    super.onDragStarted,
    super.onDragUpdate,
    super.onDragEnd,
    required super.child,
  });

  @override
  DelayedMultiDragGestureRecognizer createRecognizer(GestureMultiDragStartCallback onStart) =>
      DelayedMultiDragGestureRecognizer(
          delay: delay,
          supportedDevices: const {
            PointerDeviceKind.touch,
            PointerDeviceKind.stylus,
            PointerDeviceKind.invertedStylus,
            PointerDeviceKind.unknown,
          },
          allowedButtonsFilter: allowedButtonsFilter,
        )
        ..onStart = (position) {
          final drag = onStart(position);
          if (drag != null) HapticFeedback.selectionClick();
          return drag;
        };
}

/// What follows the pointer: the device's name on a card.
class _DragFeedback extends StatelessWidget {
  const _DragFeedback({required this.device});
  final MeshDevice device;

  @override
  Widget build(BuildContext context) {
    final os = device.os.toLowerCase();
    final phone = os.contains('android') || os.contains('ios');
    return Material(
      color: Pa.popover,
      elevation: 6,
      borderRadius: BorderRadius.circular(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 260),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(phone ? Icons.smartphone_rounded : Icons.desktop_windows_outlined, color: Pa.text2, size: 18),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  device.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Pa.text, fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A folder that takes a dropped device. As the brand's drop zone: under a
/// device that may land here, a 3:5 hatch in the accent and an outline that
/// draws itself; it takes no room of its own.
class FolderDropZone extends StatelessWidget {
  const FolderDropZone({super.key, required this.accepts, required this.onDrop, required this.child});

  /// False for a device already in this folder.
  final bool Function(MeshDevice) accepts;
  final ValueChanged<MeshDevice> onDrop;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return DragTarget<MeshDevice>(
      onWillAcceptWithDetails: (details) => accepts(details.data),
      onAcceptWithDetails: (details) => onDrop(details.data),
      builder: (context, candidates, _) {
        final over = candidates.isNotEmpty;
        return TweenAnimationBuilder<double>(
          tween: Tween(end: over ? 1 : 0),
          duration: still ? Duration.zero : (over ? ProAnimaMotion.draw : ProAnimaMotion.fast),
          curve: over ? ProAnimaMotion.easeDraw : ProAnimaMotion.easeExit,
          builder: (context, t, child) => CustomPaint(
            painter: _HatchPainter(t: t, color: Pa.accent),
            foregroundPainter: _OutlinePainter(t: t, color: Pa.accent),
            child: child,
          ),
          child: Semantics(container: true, child: child),
        );
      },
    );
  }
}

/// The zone reaches a little past its content, so the outline does not
/// touch the rows.
RRect _zone(Size size) => RRect.fromRectAndRadius(
  Rect.fromLTWH(-6, -2, size.width + 12, size.height + 2),
  const Radius.circular(ProAnimaRadius.lg),
);

class _HatchPainter extends CustomPainter {
  const _HatchPainter({required this.t, required this.color});
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final zone = _zone(size);
    canvas.save();
    canvas.clipRRect(zone);
    canvas.drawRRect(zone, Paint()..color = color.withValues(alpha: 0.05 * t));
    // Stripes 3 wide with 5 between, at the brand's slant.
    final paint = Paint()
      ..color = color.withValues(alpha: 0.16 * t)
      ..strokeWidth = 3;
    final slant = ProAnimaMotion.slantDeg * math.pi / 180;
    final step = 8 / math.sin(slant);
    final rise = zone.height / math.tan(slant);
    for (var x = zone.left - rise; x < zone.right + rise; x += step) {
      canvas.drawLine(Offset(x, zone.bottom), Offset(x + rise, zone.top), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HatchPainter old) => old.t != t || old.color != color;
}

class _OutlinePainter extends CustomPainter {
  const _OutlinePainter({required this.t, required this.color});
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()..addRRect(_zone(size));
    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * t), paint);
    }
  }

  @override
  bool shouldRepaint(_OutlinePainter old) => old.t != t || old.color != color;
}

/// One ring in the accent from the avatar of a device that just landed in a
/// folder; nothing with reduced motion.
class LandingRing extends StatefulWidget {
  const LandingRing({super.key});

  @override
  State<LandingRing> createState() => _LandingRingState();
}

class _LandingRingState extends State<LandingRing> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: ProAnimaMotion.ring);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_c.isAnimating && _c.value == 0 && !MediaQuery.disableAnimationsOf(context)) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = ProAnimaMotion.easeEnter.transform(_c.value);
        if (_c.value == 0 || _c.isCompleted) return const SizedBox.shrink();
        return Center(
          child: Transform.scale(
            scale: 1 + 1.6 * t,
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Pa.accent.withValues(alpha: 0.7 * (1 - t)), width: 1.5),
              ),
            ),
          ),
        );
      },
    ),
  );
}

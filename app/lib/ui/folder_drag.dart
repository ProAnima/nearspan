import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../theme/proanima_tokens.dart';
import '../theme/tokens.dart';

/// One drag of a device onto a folder: which device, which folder is under
/// the pointer and where the device lands when it is let go.
///
/// The folder under the pointer is found by where the folders are on the
/// screen, not by a drag target: it is found again at every step of the
/// page's own scroll, so the folder that comes under a pointer standing at
/// the edge lights up, and a drop there during the scroll lands where the
/// pointer is, without one more move.
class FolderDrag extends ChangeNotifier {
  MeshDevice? _device;
  var _touch = false;
  Offset? _pointer;
  _FolderDropZoneState? _over;
  final _zones = <_FolderDropZoneState>{};

  /// The device being dragged; null when nothing is, or after Escape. The
  /// list may hand out a fresh copy of it meanwhile: compare by name.
  MeshDevice? get device => _device;

  void _start(MeshDevice device, {required bool touch}) {
    _device = device;
    _touch = touch;
    _pointer = null;
    _over = null;
    notifyListeners();
  }

  void _move(Offset pointer) {
    _pointer = pointer;
    _retarget();
  }

  /// The folders moved under a pointer that stood still.
  void _retarget() {
    final over = _zoneAt(_pointer);
    if (over == _over) return;
    _over = over;
    notifyListeners();
  }

  /// Escape: the device goes back, nothing lands.
  void _cancel() {
    if (_device == null) return;
    _device = null;
    _over = null;
    notifyListeners();
  }

  /// Let go: the device lands in the folder under the pointer, if one takes it.
  void _end(MeshDevice device) {
    if (_device?.name != device.name) return;
    final over = _zoneAt(_pointer);
    final touch = _touch;
    _device = null;
    _over = null;
    notifyListeners();
    if (over == null) return;
    if (touch) HapticFeedback.lightImpact();
    over.widget.onDrop(device);
  }

  _FolderDropZoneState? _zoneAt(Offset? pointer) {
    final device = _device;
    if (device == null || pointer == null) return null;
    for (final zone in _zones) {
      final box = zone.context.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      var rect = MatrixUtils.transformRect(box.getTransformTo(null), _zone(box.size).outerRect);
      // Only the part of the folder that the page shows.
      final page = Scrollable.maybeOf(zone.context)?.context.findRenderObject();
      if (page is RenderBox && page.attached && page.hasSize) {
        rect = rect.intersect(MatrixUtils.transformRect(page.getTransformTo(null), Offset.zero & page.size));
      }
      if (rect.contains(pointer)) return zone.widget.accepts(device) ? zone : null;
    }
    return null;
  }
}

/// Devices move between the device's own folders by drag and drop. A mouse
/// drags a row at once; a finger holds it first, so the list still scrolls.
/// "Move to folder" in each row's menu stays the keyboard and screen reader
/// way. Near the top or the bottom of the page the page scrolls, so a folder
/// out of sight can still be reached. Escape puts the device back.
class DraggableDevice extends StatefulWidget {
  const DraggableDevice({
    super.key,
    required this.device,
    required this.drag,
    required this.child,
    this.title,
    this.others = 0,
    this.onHold,
  });
  final MeshDevice device;

  /// The name the card shows (the user's own); the device's by default.
  final String? title;

  /// How many other selected devices go along: the card says "+N".
  final int others;

  /// A finger held the row and the drag began: the list selects the row,
  /// so a hold that is let go where it was leaves the device selected.
  final VoidCallback? onHold;

  /// The list's drag, or null when it offers no own folders to drop on:
  /// then just [child].
  final FolderDrag? drag;
  final Widget child;

  @override
  State<DraggableDevice> createState() => _DraggableDeviceState();
}

class _DraggableDeviceState extends State<DraggableDevice> with SingleTickerProviderStateMixin {
  /// Scrolls the page while the pointer stays near its top or bottom edge,
  /// moving or not; faster the closer to the edge, or past it.
  late final _scroll = createTicker(_tick);
  var _lastTick = Duration.zero;
  Offset? _pointer;
  var _dragging = false;

  /// How near the edge the page starts to scroll, and how fast it goes
  /// with the pointer right on the edge.
  static const _edge = 56.0;
  static const _speed = 900.0;

  void _started({required bool touch}) {
    _dragging = true;
    HardwareKeyboard.instance.addHandler(_key);
    widget.drag?._start(widget.device, touch: touch);
    if (touch) widget.onHold?.call();
  }

  void _moved(DragUpdateDetails details) {
    final drag = widget.drag;
    if (drag == null || drag.device?.name != widget.device.name) return;
    drag._move(details.globalPosition);
    _pointer = details.globalPosition;
    if (!_scroll.isActive && _velocity() != 0) {
      _lastTick = Duration.zero;
      _scroll.start();
    }
  }

  /// Pixels a second the page scrolls with the pointer where it is now.
  double _velocity() {
    final pointer = _pointer;
    final scrollable = Scrollable.maybeOf(context);
    final box = scrollable?.context.findRenderObject();
    if (pointer == null || scrollable == null || box is! RenderBox || !box.hasSize) return 0;
    if (scrollable.position.axis != Axis.vertical) return 0;
    final page = MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
    final up = page.top + _edge - pointer.dy;
    final down = pointer.dy - (page.bottom - _edge);
    final depth = up > 0 ? -up : (down > 0 ? down : 0.0);
    final sign = scrollable.position.axisDirection == AxisDirection.up ? -1 : 1;
    return sign * (depth / _edge).clamp(-1.5, 1.5) * _speed;
  }

  void _tick(Duration elapsed) {
    final drag = widget.drag;
    final position = Scrollable.maybeOf(context)?.position;
    final velocity = _velocity();
    if (drag == null || drag.device?.name != widget.device.name || position == null || velocity == 0) {
      _scroll.stop();
      return;
    }
    final seconds = (elapsed - _lastTick).inMicroseconds / Duration.microsecondsPerSecond;
    _lastTick = elapsed;
    final to = (position.pixels + velocity * seconds).clamp(position.minScrollExtent, position.maxScrollExtent);
    if (to == position.pixels) return;
    // A jump, not an animation: the folders stay where they are drawn, and
    // the one under a still pointer lights up as it comes.
    position.jumpTo(to);
    drag._retarget();
  }

  void _ended(DraggableDetails _) {
    _stop();
    widget.drag?._end(widget.device);
  }

  bool _key(KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.escape) return false;
    _scroll.stop();
    widget.drag?._cancel();
    return true;
  }

  void _stop() {
    if (!_dragging) return;
    _scroll.stop();
    _pointer = null;
    HardwareKeyboard.instance.removeHandler(_key);
    _dragging = false;
  }

  @override
  void didUpdateWidget(DraggableDevice old) {
    super.didUpdateWidget(old);
    // The list stopped offering folders during the drag: its Draggable is
    // gone and will not say when the drag ends.
    if (_dragging && widget.drag != old.drag) {
      if (old.drag?.device?.name == widget.device.name) old.drag?._cancel();
      _stop();
    }
  }

  @override
  void dispose() {
    // A row that leaves the list during its drag lands nowhere.
    if (_dragging && widget.drag?.device?.name == widget.device.name) widget.drag?._cancel();
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    final drag = widget.drag;
    if (drag == null) return child;
    // The card hangs from the pointer, just past it, wherever the wide row
    // was taken: on its trailing side it would land far away.
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final feedback = FractionalTranslation(
      translation: Offset(rtl ? -1 : 0, 0),
      child: _DragFeedback(
        device: widget.device,
        drag: drag,
        title: widget.title ?? widget.device.name,
        others: widget.others,
      ),
    );
    Offset anchor(Draggable<Object> _, BuildContext _, Offset _) => Offset(rtl ? -14 : 14, 14);
    // One device at a time: a second finger on another row drags nothing.
    final other = drag.device != null && drag.device!.name != widget.device.name;
    final most = other ? 0 : 1;
    final dimmed = Opacity(opacity: 0.45, child: child);
    return MouseRegion(
      cursor: SystemMouseCursors.grab,
      child: _MouseDraggable<MeshDevice>(
        data: widget.device,
        feedback: feedback,
        childWhenDragging: dimmed,
        dragAnchorStrategy: anchor,
        maxSimultaneousDrags: most,
        onDragStarted: () => _started(touch: false),
        onDragUpdate: _moved,
        onDragEnd: _ended,
        child: _TouchDraggable<MeshDevice>(
          data: widget.device,
          feedback: feedback,
          childWhenDragging: dimmed,
          dragAnchorStrategy: anchor,
          maxSimultaneousDrags: most,
          onDragStarted: () => _started(touch: true),
          onDragUpdate: _moved,
          onDragEnd: _ended,
          child: child,
        ),
      ),
    );
  }
}

/// Starts once a mouse or a trackpad has moved a few pixels with the button
/// down: a click on the row's buttons, with a hand that shakes a pixel,
/// stays a click.
class _MouseDraggable<T extends Object> extends Draggable<T> {
  const _MouseDraggable({
    super.data,
    required super.feedback,
    super.childWhenDragging,
    super.dragAnchorStrategy,
    super.maxSimultaneousDrags,
    super.onDragStarted,
    super.onDragUpdate,
    super.onDragEnd,
    required super.child,
  });

  @override
  MultiDragGestureRecognizer createRecognizer(GestureMultiDragStartCallback onStart) => _SlopDragRecognizer(
    supportedDevices: const {PointerDeviceKind.mouse, PointerDeviceKind.trackpad},
    allowedButtonsFilter: allowedButtonsFilter,
  )..onStart = onStart;
}

/// A drag that a mouse starts past [_mouseSlop]; the stock one starts after
/// one pixel and takes the click from a button under the pointer.
class _SlopDragRecognizer extends MultiDragGestureRecognizer {
  _SlopDragRecognizer({super.supportedDevices, super.allowedButtonsFilter}) : super(debugOwner: null);

  @override
  MultiDragPointerState createNewPointerState(PointerDownEvent event) =>
      _SlopPointerState(event.position, event.kind, gestureSettings);

  @override
  String get debugDescription => 'device drag';
}

const _mouseSlop = 6.0;

class _SlopPointerState extends MultiDragPointerState {
  _SlopPointerState(super.initialPosition, super.kind, super.deviceGestureSettings);

  @override
  void checkForResolutionAfterMove() {
    if (pendingDelta!.distance > _mouseSlop) resolve(GestureDisposition.accepted);
  }

  @override
  void accepted(GestureMultiDragStartCallback starter) => starter(initialPosition);
}

/// Starts after a long press, for a finger or a stylus only.
class _TouchDraggable<T extends Object> extends LongPressDraggable<T> {
  const _TouchDraggable({
    super.data,
    required super.feedback,
    super.childWhenDragging,
    super.dragAnchorStrategy,
    super.maxSimultaneousDrags,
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
  const _DragFeedback({required this.device, required this.drag, required this.title, required this.others});
  final MeshDevice device;
  final FolderDrag drag;
  final String title;
  final int others;

  @override
  Widget build(BuildContext context) {
    // After Escape the card is gone; the pointer only has to be let go.
    return ListenableBuilder(
      listenable: drag,
      builder: (context, child) => AnimatedOpacity(
        opacity: drag.device?.name == device.name ? 1 : 0,
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : ProAnimaMotion.fast,
        curve: ProAnimaMotion.easeExit,
        child: child,
      ),
      child: _card(context),
    );
  }

  Widget _card(BuildContext context) {
    final os = device.os.toLowerCase();
    final phone = os.contains('android') || os.contains('ios');
    return Material(
      color: Pa.popover,
      elevation: 6,
      borderRadius: BorderRadius.circular(ProAnimaRadius.lg),
      child: ConstrainedBox(
        // Room for the same name at a larger text size.
        constraints: BoxConstraints(maxWidth: MediaQuery.textScalerOf(context).scale(260)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(phone ? Icons.smartphone_rounded : Icons.desktop_windows_outlined, color: Pa.text2, size: 18),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Pa.text, fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
              if (others > 0) ...[
                const SizedBox(width: 8),
                Container(
                  key: const Key('drag-others'),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: Pa.accentSurface, borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    '+$others',
                    style: TextStyle(color: Pa.accent, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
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
class FolderDropZone extends StatefulWidget {
  const FolderDropZone({
    super.key,
    required this.drag,
    required this.accepts,
    required this.onDrop,
    required this.child,
  });
  final FolderDrag drag;

  /// False for a device already in this folder.
  final bool Function(MeshDevice) accepts;
  final ValueChanged<MeshDevice> onDrop;
  final Widget child;

  @override
  State<FolderDropZone> createState() => _FolderDropZoneState();
}

class _FolderDropZoneState extends State<FolderDropZone> {
  @override
  void initState() {
    super.initState();
    widget.drag._zones.add(this);
  }

  @override
  void didUpdateWidget(FolderDropZone old) {
    super.didUpdateWidget(old);
    if (old.drag == widget.drag) return;
    old.drag._zones.remove(this);
    widget.drag._zones.add(this);
  }

  @override
  void dispose() {
    widget.drag._zones.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return ListenableBuilder(
      listenable: widget.drag,
      builder: (context, child) {
        final over = widget.drag._over == this;
        return TweenAnimationBuilder<double>(
          tween: Tween(end: over ? 1 : 0),
          duration: still ? Duration.zero : (over ? ProAnimaMotion.draw : ProAnimaMotion.fast),
          curve: over ? ProAnimaMotion.easeDraw : ProAnimaMotion.easeExit,
          builder: (context, t, child) => CustomPaint(
            painter: _HatchPainter(t: t, color: Pa.accent),
            foregroundPainter: _OutlinePainter(t: t, color: Pa.accent),
            child: child,
          ),
          child: child,
        );
      },
      child: Semantics(container: true, child: widget.child),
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
  const LandingRing({super.key, this.onDone});

  /// The ring is over (at once with reduced motion): it should not play
  /// again when the row is built anew.
  final VoidCallback? onDone;

  @override
  State<LandingRing> createState() => _LandingRingState();
}

class _LandingRingState extends State<LandingRing> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: ProAnimaMotion.ring);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.isAnimating || _c.value != 0) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onDone?.call());
    } else {
      _c.forward().then((_) => widget.onDone?.call());
    }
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

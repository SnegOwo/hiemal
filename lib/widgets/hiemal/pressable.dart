import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/physics.dart';
import 'package:hiemal/theme/design_system.dart';

/// Scale-only press feedback that never competes for the gesture: use it
/// around Material buttons and ink surfaces that must keep their own taps.
class HiemalPressScale extends StatefulWidget {
  const HiemalPressScale({
    super.key,
    required this.child,
    this.scale = 0.97,
    this.tilt = false,
  });

  final Widget child;
  final double scale;

  /// Thumbprint tilt: rotate ±4° toward the touch point while pressed,
  /// following the same spring as the scale (release overshoot settles past
  /// flat). Visual only — this widget still never competes for the gesture.
  final bool tilt;

  @override
  State<HiemalPressScale> createState() => _HiemalPressScaleState();
}

class _HiemalPressScaleState extends State<HiemalPressScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController.unbounded(vsync: this, value: 1);
  Offset _touch = Offset.zero;
  Offset? _downPosition;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _springTo(double target) {
    _controller.animateWith(SpringSimulation(
      HiemalMotion.pressSpring,
      _controller.value,
      target,
      _controller.velocity / 1000,
    ));
  }

  void _down(PointerDownEvent event) {
    if (HiemalMotion.reduceMotion(context)) return;
    _downPosition = event.position;
    if (widget.tilt) {
      final box = context.findRenderObject() as RenderBox?;
      final size = box?.size ?? Size.zero;
      _touch = size.isEmpty
          ? Offset.zero
          : Offset(
              (2 * event.localPosition.dx / size.width - 1).clamp(-1.0, 1.0),
              (2 * event.localPosition.dy / size.height - 1).clamp(-1.0, 1.0),
            );
    }
    _springTo(widget.scale);
  }

  void _move(PointerMoveEvent event) {
    final start = _downPosition;
    if (start == null) return;
    // A card being scrolled is not a pressed card. Cancel the press once the
    // pointer passes the touch slop so the tilt/scale does not run through
    // the whole drag.
    if ((event.position - start).distance > kTouchSlop) {
      _downPosition = null;
      _release();
    }
  }

  void _release() {
    _downPosition = null;
    if (!_controller.isAnimating && (_controller.value - 1).abs() < 0.0001) {
      return;
    }
    _springTo(1);
  }

  Widget _tilt(BuildContext context, Widget? child) {
    final factor = widget.scale == 1
        ? 0.0
        : ((1 - _controller.value) / (1 - widget.scale)).clamp(-0.5, 1.5);
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0012)
        ..rotateY(_touch.dx * 0.07 * factor)
        ..rotateX(-_touch.dy * 0.07 * factor),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scaled = ScaleTransition(scale: _controller, child: widget.child);
    return Listener(
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: widget.tilt
          ? AnimatedBuilder(
              animation: _controller, builder: _tilt, child: scaled)
          : scaled,
    );
  }
}

/// Any tappable surface: scale 0.97 on press, springs back on release, drops
/// one depth level while held, and ticks the haptics (§5, §6 of DESIGN.md).
///
/// Pass [depth] when the surface has its own shadow so the press can visibly
/// reduce it; otherwise the scale alone carries the feedback.
class HiemalPressable extends StatefulWidget {
  const HiemalPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.depth,
    this.borderRadius = HiemalShape.pill,
    this.haptic = true,
    this.tilt = false,
    this.scale = 0.97,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Resting shadows for the surface, dropped to `base` while pressed.
  final List<BoxShadow>? depth;
  final BorderRadius borderRadius;
  final bool haptic;
  final bool tilt;
  final double scale;
  final String? semanticLabel;

  @override
  State<HiemalPressable> createState() => _HiemalPressableState();
}

class _HiemalPressableState extends State<HiemalPressable>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController.unbounded(vsync: this, value: 1);
  bool _pressed = false;
  Offset _touch = Offset.zero;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _springTo(double target) {
    _controller.animateWith(SpringSimulation(
      HiemalMotion.pressSpring,
      _controller.value,
      target,
      _controller.velocity / 1000,
    ));
  }

  void _down(TapDownDetails details) {
    if (widget.onTap == null && widget.onLongPress == null) return;
    setState(() => _pressed = true);
    if (HiemalMotion.reduceMotion(context)) return;
    if (widget.tilt) {
      final box = context.findRenderObject() as RenderBox;
      final size = box.size;
      final delta =
          details.globalPosition - box.localToGlobal(size.center(Offset.zero));
      _touch = size.isEmpty
          ? Offset.zero
          : Offset(
              (2 * delta.dx / size.width).clamp(-1.0, 1.0),
              (2 * delta.dy / size.height).clamp(-1.0, 1.0),
            );
    }
    _springTo(widget.scale);
  }

  Widget _tilt(BuildContext context, Widget? child) {
    final factor = widget.scale == 1
        ? 0.0
        : ((1 - _controller.value) / (1 - widget.scale)).clamp(-0.5, 1.5);
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0012)
        ..rotateY(_touch.dx * 0.07 * factor)
        ..rotateX(-_touch.dy * 0.07 * factor),
      child: child,
    );
  }

  void _up() {
    if (!_pressed) return;
    setState(() => _pressed = false);
    if (HiemalMotion.reduceMotion(context)) return;
    _springTo(1);
  }

  @override
  Widget build(BuildContext context) {
    final shadows = widget.depth ?? const <BoxShadow>[];
    final scaled = ScaleTransition(
      scale: _controller,
      child: AnimatedContainer(
        duration: HiemalMotion.micro,
        curve: HiemalMotion.air,
        decoration: BoxDecoration(
          borderRadius: widget.borderRadius,
          boxShadow: _pressed ? HiemalDepth.base : shadows,
        ),
        child: widget.child,
      ),
    );
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _down,
        onTapUp: (_) => _up(),
        onTapCancel: _up,
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.haptic) HiemalHaptics.tap();
                widget.onTap!();
              },
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                if (widget.haptic) HiemalHaptics.tap();
                widget.onLongPress!();
              },
        child: widget.tilt
            ? AnimatedBuilder(
                animation: _controller, builder: _tilt, child: scaled)
            : scaled,
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';

/// Entrance for list items and cards: fade in and drift 12dp from
/// right-and-up, 18ms per index, capped at eight (§5 of DESIGN.md).
///
/// The delay is part of the controller's own duration (an `Interval`), not a
/// `Future.delayed`: a pending timer would outlive widget tests and would keep
/// firing after the item is gone.
class HiemalStagger extends StatefulWidget {
  const HiemalStagger({
    super.key,
    required this.index,
    required this.child,
    this.beginScale = 1,
  });

  final int index;
  final Widget child;

  /// Optional entrance scale, e.g. 0.98. 1 keeps the plain fade-and-drift.
  final double beginScale;

  @override
  State<HiemalStagger> createState() => _HiemalStaggerState();
}

class _HiemalStaggerState extends State<HiemalStagger>
    with SingleTickerProviderStateMixin {
  // Rows pre-build cards outside the viewport. Animating those unseen cards
  // meant every scroll mount created controllers and opacity save-layers for
  // a fade nobody could see. The first visible group still staggers; later
  // items are already settled when they are scrolled into view.
  static const int _maxAnimatedItems = 4;

  AnimationController? _controller;
  CurvedAnimation? _animation;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant HiemalStagger oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) _syncAnimation();
  }

  void _syncAnimation() {
    if (widget.index >= _maxAnimatedItems ||
        HiemalMotion.reduceMotion(context)) {
      _animation?.dispose();
      _animation = null;
      _controller?.dispose();
      _controller = null;
      return;
    }
    if (_controller != null) return;
    final delay = HiemalMotion.staggerDelay(widget.index);
    final total = delay + HiemalMotion.standard;
    final controller = AnimationController(vsync: this, duration: total)
      ..forward();
    _controller = controller;
    _animation = CurvedAnimation(
      parent: controller,
      curve: Interval(
        delay.inMilliseconds / total.inMilliseconds,
        1,
        curve: HiemalMotion.enter,
      ),
    );
  }

  @override
  void dispose() {
    _animation?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The child gets its own layer once, so scrolling a list only moves the
    // cached row instead of repainting every card. The entrance still runs
    // on the composite above this boundary.
    final content = RepaintBoundary(child: widget.child);
    final animation = _animation;
    if (animation == null || HiemalMotion.reduceMotion(context)) {
      return content;
    }
    Widget child = FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: HiemalMotion.staggerDrift,
          end: Offset.zero,
        ).animate(animation),
        child: content,
      ),
    );
    if (widget.beginScale == 1) return child;
    return ScaleTransition(
      scale: Tween<double>(begin: widget.beginScale, end: 1).animate(animation),
      child: child,
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';

/// Layered tab-switch swish (320ms total, eased), wrapping the child
/// (usually an [IndexedStack]) without ever unmounting the live stack,
/// so each tab keeps its scroll/state:
///
/// - Phase A (~90ms), outgoing swish-out: the previous child (already
///   built) fades 1→0 while sliding 0→−24dp·direction on top; the
///   incoming child is mounted invisibly beneath it, so it initializes
///   at switch time and its element survives the phase swap.
/// - Phase B (to 310ms), incoming swish-in: the outgoing snapshot is
///   dropped and only the already-built incoming layer animates
///   (fade 0→1, +24dp·direction→0), so the expensive double-layer
///   repaint lasts ~90ms instead of the whole transition.
///
/// Per tick only the layer wrappers (opacity/transform) and the veil
/// change: the incoming child travels through the [AnimatedBuilder]
/// `child:` slot and the outgoing instance is cached at switch time,
/// so no page subtree rebuilds or lays out mid-flight. The scaffold
/// background sits behind both layers, and a frost-black veil
/// (sin curve, 15% alpha at mid-transition, gone at both ends) covers
/// the phase boundary — never a black flash.
///
/// `direction` is +1 when switching to a higher tab index (content
/// enters from the right, pans left), -1 for a lower index (from the
/// left, pans right), 0 for none. Reduce-motion collapses this to a
/// plain 120ms fade, no slide.
class TabSwitchTransition extends StatefulWidget {
  const TabSwitchTransition({
    Key? key,
    required this.tabIndex,
    required this.direction,
    required this.child,
  }) : super(key: key);

  final int tabIndex;
  final int direction;
  final Widget child;

  @override
  State<TabSwitchTransition> createState() => _TabSwitchTransitionState();
}

class _TabSwitchTransitionState extends State<TabSwitchTransition>
    with SingleTickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 320);
  static const _slide = 24.0;
  static const _outgoingMs = 90.0;
  static const _incomingEndMs = 310.0;
  static const _veilPeak = 0.15;
  static const _incomingKey = ValueKey('tabSwitchIncoming');
  static const _outgoingKey = ValueKey('tabSwitchOutgoing');
  static const _veilKey = ValueKey('tabSwitchVeil');

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _duration,
    value: 1.0,
  );

  int _direction = 0;

  /// Child as of the previous tab, cached at switch time and shown
  /// (on top) only during the outgoing phase.
  Widget? _outgoing;

  @override
  void didUpdateWidget(TabSwitchTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tabIndex != widget.tabIndex) {
      _direction = widget.direction != 0
          ? widget.direction
          : (widget.tabIndex > oldWidget.tabIndex ? 1 : -1);
      _outgoing = oldWidget.child;
      _controller.duration = HiemalMotion.reduceMotion(context)
          ? const Duration(milliseconds: 120)
          : _duration;
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _layer(Key key, double opacity, double dx, Widget child) => Opacity(
        key: key,
        opacity: opacity.clamp(0.0, 1.0),
        child:
            Transform.translate(offset: Offset(dx, 0), child: child),
      );

  @override
  Widget build(BuildContext context) {
    final reduce = HiemalMotion.reduceMotion(context);
    final background =
        ColoredBox(color: Theme.of(context).scaffoldBackgroundColor);
    // Cached-child pattern: the incoming subtree is built once by the
    // parent and passed through untouched; the builder only swaps the
    // cheap layer wrappers around it per tick.
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final v = _controller.value.clamp(0.0, 1.0);
        final veilAlpha =
            (v > 0 && v < 1) ? _veilPeak * math.sin(math.pi * v) : 0.0;
        final veil = veilAlpha > 0.001
            ? IgnorePointer(
                child: ColoredBox(
                  key: _veilKey,
                  color: Colors.black.withValues(alpha: veilAlpha),
                ),
              )
            : null;

        if (reduce) {
          return Stack(
            fit: StackFit.expand,
            children: [
              background,
              _layer(_incomingKey, HiemalMotion.enter.transform(v), 0, child!),
              if (veil != null) veil,
            ],
          );
        }

        final elapsedMs = v * _duration.inMilliseconds;
        if (_outgoing == null || elapsedMs >= _incomingEndMs) {
          return Stack(
            fit: StackFit.expand,
            children: [
              background,
              _layer(_incomingKey, 1, 0, child!),
              if (veil != null) veil,
            ],
          );
        }

        if (elapsedMs < _outgoingMs) {
          final t = Curves.easeInOut.transform(elapsedMs / _outgoingMs);
          return Stack(
            fit: StackFit.expand,
            children: [
              background,
              // Incoming already mounted (hidden) so its pages build
              // now and its element/state carries into phase B.
              _layer(_incomingKey, 0, _slide * _direction, child!),
              _layer(
                _outgoingKey,
                1 - t,
                -_slide * _direction * t,
                _outgoing!,
              ),
              if (veil != null) veil,
            ],
          );
        }

        final t = Curves.easeInOut.transform(
            (elapsedMs - _outgoingMs) / (_incomingEndMs - _outgoingMs));
        return Stack(
          fit: StackFit.expand,
          children: [
            background,
            _layer(
              _incomingKey,
              t,
              _slide * _direction * (1 - t),
              child!,
            ),
            if (veil != null) veil,
          ],
        );
      },
    );
  }
}

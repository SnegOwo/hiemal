import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:hiemal/theme/design_system.dart';

/// Iced-over glass on top of [child]. A finger wipes it clear, and the ice
/// creeps back slowly. One swipe plays by itself on arrival to
/// show that it can be wiped.
///
/// Taps and vertical scrolling pass through; only sideways strokes are kept.
/// Reduced motion and Potato Mode show the child with no ice at all.
class HiemalFrostPane extends StatefulWidget {
  const HiemalFrostPane({super.key, required this.child});

  final Widget child;

  @override
  State<HiemalFrostPane> createState() => _HiemalFrostPaneState();
}

class _Wipe {
  const _Wipe(this.at, this.born);
  final Offset at;
  final double born;
}

class _HiemalFrostPaneState extends State<HiemalFrostPane>
    with SingleTickerProviderStateMixin {
  static const _refreeze = 18.0;
  static const _intro = 1.5;
  static const _maxWipes = 220;

  late final Ticker _ticker = createTicker(_tick);
  final _repaint = ValueNotifier<int>(0);
  final _wipes = <_Wipe>[];
  Duration _lastTick = Duration.zero;
  double _clock = 0;
  double _introAt = 0;
  Offset? _finger;
  double _travelled = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_introAt < 1 && !HiemalMotion.reduceMotion(context)) _run();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  void _run() {
    if (_ticker.isActive) return;
    _lastTick = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    _clock += dt;
    if (_introAt < 1) {
      final size = context.size ?? Size.zero;
      final from = _introAt;
      _introAt = min(1, _introAt + dt / _intro);
      final count = max(1, ((_introAt - from) * 80).ceil());
      for (var i = 1; i <= count; i++) {
        // Across the tag, then back along the version number.
        final t = from + (_introAt - from) * i / count;
        final back = t > .5;
        final x = HiemalMotion.inOut.transform(back ? 2 - 2 * t : 2 * t);
        _add(Offset(
          size.width * (.04 + .9 * x),
          size.height * (back ? .76 : .5),
        ));
      }
    }
    _wipes.removeWhere((w) => _clock - w.born > _refreeze);
    _repaint.value++;
    if (_wipes.isEmpty && _introAt >= 1) _ticker.stop();
  }

  void _add(Offset at) {
    // Rubbing one spot renews it, and does not stack up strokes to paint.
    _wipes.removeWhere((w) => (w.at - at).distanceSquared < 36);
    if (_wipes.length >= _maxWipes) _wipes.removeAt(0);
    _wipes.add(_Wipe(at, _clock));
  }

  void _down(PointerDownEvent event) {
    if (HiemalMotion.reduceMotion(context)) return;
    _finger = event.localPosition;
    _add(event.localPosition);
    _run();
  }

  void _move(PointerMoveEvent event) {
    final last = _finger;
    if (last == null) return;
    final step = event.localPosition - last;
    final count = (step.distance / 10).ceil();
    if (count == 0) return;
    for (var i = 1; i <= count; i++) {
      _add(last + step * (i / count));
    }
    _finger = event.localPosition;
    _travelled += step.distance;
    if (_travelled > 56) {
      _travelled = 0;
      HiemalHaptics.select();
    }
    _run();
  }

  @override
  Widget build(BuildContext context) {
    if (HiemalMotion.reduceMotion(context)) return widget.child;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: (_) => _finger = null,
      onPointerCancel: (_) => _finger = null,
      child: GestureDetector(
        // Claims sideways strokes, so wiping does not also scroll the page.
        behavior: HitTestBehavior.translucent,
        excludeFromSemantics: true,
        onHorizontalDragUpdate: (_) {},
        child: RepaintBoundary(
          child: CustomPaint(
            foregroundPainter: _IcePainter(this, HiemalPalette.of(context)),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _IcePainter extends CustomPainter {
  _IcePainter(this.pane, this.palette) : super(repaint: pane._repaint);

  final _HiemalFrostPaneState pane;
  final HiemalPalette palette;
  ui.Picture? _ice;
  Size? _iceSize;

  /// The ice never changes, so it is recorded once per size.
  ui.Picture _iceFor(Size size) {
    if (_ice != null && _iceSize == size) return _ice!;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final random = Random(7);
    canvas.drawRect(Offset.zero & size,
        Paint()..color = palette.snowbank.withValues(alpha: .94));
    final line = Paint()..strokeCap = StrokeCap.round;

    void branch(Offset from, double angle, double length, int depth) {
      final to = from + Offset(cos(angle), sin(angle)) * length;
      line
        ..color = palette.glacier.withValues(alpha: .06 + .05 * depth)
        ..strokeWidth = .5 + .35 * depth;
      canvas.drawLine(from, to, line);
      if (depth == 0) return;
      for (final at in const [.35, .6, .85]) {
        final joint = Offset.lerp(from, to, at)!;
        for (final side in const [-1, 1]) {
          branch(
              joint,
              angle + side * pi / 3,
              length * (.5 - .3 * at) * (.7 + .5 * random.nextDouble()),
              depth - 1);
        }
      }
    }

    // Crystals root in the edges and reach inward.
    for (var i = 0; i < 16; i++) {
      final along = random.nextDouble();
      final (root, angle) = switch (i % 4) {
        0 => (Offset(size.width * along, 0), pi / 2),
        1 => (Offset(size.width, size.height * along), pi),
        2 => (Offset(size.width * along, size.height), -pi / 2),
        _ => (Offset(0, size.height * along), 0.0),
      };
      branch(root, angle + (random.nextDouble() - .5) * 1.1,
          size.shortestSide * (.35 + .4 * random.nextDouble()), 3);
    }
    _iceSize = size;
    return _ice = recorder.endRecording();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.drawPicture(_iceFor(size));
    final clear = Paint()
      ..blendMode = BlendMode.dstOut
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    for (final wipe in pane._wipes) {
      final age = (pane._clock - wipe.born) / _HiemalFrostPaneState._refreeze;
      // Clear at first, then the ice closes in from the rim.
      final left = 1 - Curves.easeInCubic.transform(age.clamp(0.0, 1.0));
      clear.color = Colors.black.withValues(alpha: left);
      canvas.drawCircle(wipe.at, 12 + 14 * left, clear);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_IcePainter oldDelegate) =>
      oldDelegate.palette != palette || oldDelegate.pane != pane;
}

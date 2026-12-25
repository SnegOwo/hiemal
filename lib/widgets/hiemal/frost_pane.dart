import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/route_settled.dart';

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

/// Ice crystals that root in the edges of [size] and reach inward. Thousands
/// of lines: draw them into an image once, not on every frame.
void paintHiemalFrost(Canvas canvas, Size size, HiemalPalette palette,
    {int roots = 16}) {
  final random = Random(7);
  // Twigs of one size share a brush, so each size is a single draw call.
  final twigs = List.generate(4, (_) => <Offset>[]);

  void branch(Offset from, double angle, double length, int depth) {
    final to = from + Offset(cos(angle), sin(angle)) * length;
    twigs[depth]
      ..add(from)
      ..add(to);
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
  for (var i = 0; i < roots; i++) {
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
  for (final (depth, lines) in twigs.indexed) {
    canvas.drawPoints(
        ui.PointMode.lines,
        lines,
        Paint()
          ..strokeCap = StrokeCap.round
          ..color = palette.glacier.withValues(alpha: .06 + .05 * depth)
          ..strokeWidth = .5 + .35 * depth);
  }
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
  double _paintedAt = 0;
  // Drawing the crystals costs thousands of lines, so they are drawn once.
  ui.Image? _ice;
  Size? _iceSize;
  HiemalPalette? _icePalette;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_introAt < 1 && !HiemalMotion.reduceMotion(context)) {
      whenRouteSettles(context, () {
        if (mounted) _run();
      });
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    _ice?.dispose();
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
    // Ice creeps back too slowly to need every frame.
    final busy = _finger != null || _introAt < 1 || _wipes.isEmpty;
    if (busy || _clock - _paintedAt > .08) {
      _paintedAt = _clock;
      _repaint.value++;
    }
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

  /// A soft round eraser, stamped once per wipe in a single draw call.
  static final ui.Image _stamp = () {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawCircle(
        const Offset(_stampSize / 2, _stampSize / 2),
        _stampRadius,
        Paint()
          ..color = const Color(0xFFFFFFFF)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
    return recorder
        .endRecording()
        .toImageSync(_stampSize.toInt(), _stampSize.toInt());
  }();
  static const _stampSize = 96.0;
  static const _stampRadius = 24.0;

  static const _density = 2.0;

  ui.Image _iceFor(Size size) {
    final ready = pane._ice;
    if (ready != null &&
        pane._iceSize == size &&
        identical(pane._icePalette, palette)) {
      return ready;
    }
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(_density);
    canvas.drawRect(Offset.zero & size,
        Paint()..color = palette.snowbank.withValues(alpha: .94));
    paintHiemalFrost(canvas, size, palette);
    final picture = recorder.endRecording();
    ready?.dispose();
    pane
      .._iceSize = size
      .._icePalette = palette
      .._ice = picture.toImageSync(
          (size.width * _density).ceil(), (size.height * _density).ceil());
    picture.dispose();
    return pane._ice!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final ice = _iceFor(size);
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.drawImageRect(
        ice,
        Offset.zero & Size(ice.width.toDouble(), ice.height.toDouble()),
        Offset.zero & size,
        Paint()..filterQuality = FilterQuality.medium);
    if (pane._wipes.isNotEmpty) {
      final places = <RSTransform>[];
      final tints = <Color>[];
      for (final wipe in pane._wipes) {
        final age = (pane._clock - wipe.born) / _HiemalFrostPaneState._refreeze;
        // Clear at first, then the ice closes in from the rim.
        final left = 1 - Curves.easeInCubic.transform(age.clamp(0.0, 1.0));
        places.add(RSTransform.fromComponents(
          rotation: 0,
          scale: (12 + 14 * left) / _stampRadius,
          anchorX: _stampSize / 2,
          anchorY: _stampSize / 2,
          translateX: wipe.at.dx,
          translateY: wipe.at.dy,
        ));
        tints.add(Colors.white.withValues(alpha: left));
      }
      canvas.drawAtlas(
          _stamp,
          places,
          List.filled(
              places.length, const Rect.fromLTWH(0, 0, _stampSize, _stampSize)),
          tints,
          BlendMode.modulate,
          null,
          Paint()..blendMode = BlendMode.dstOut);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_IcePainter oldDelegate) =>
      oldDelegate.palette != palette || oldDelegate.pane != pane;
}

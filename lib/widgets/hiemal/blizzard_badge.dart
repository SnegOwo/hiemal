import 'dart:math';

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/route_settled.dart';

/// The pixel "BLIZZARD" wordmark of 0.1.5, shown beside the version. A gust
/// crosses the letters, leans and lights them, and drives square snow along.
/// Reduced motion and Potato Mode keep the lettering still.
class BlizzardBadge extends StatefulWidget {
  const BlizzardBadge({super.key, this.size = 18});

  final double size;

  @override
  State<BlizzardBadge> createState() => _BlizzardBadgeState();
}

class _BlizzardBadgeState extends State<BlizzardBadge>
    with SingleTickerProviderStateMixin {
  static const _word = 'BLIZZARD';

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (HiemalMotion.reduceMotion(context)) {
      if (_controller.isAnimating) _controller.stop();
    } else if (!_controller.isAnimating) {
      whenRouteSettles(context, () {
        if (mounted && !_controller.isAnimating) _controller.repeat();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    final reduce = HiemalMotion.reduceMotion(context);

    Widget letters(double t) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < _word.length; i++)
              _letter(_word[i], reduce ? .5 : _gustAt(i, t), p),
          ],
        );

    return Semantics(
      label: _word,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: SizedBox(
            height: widget.size * 1.45,
            child: reduce
                ? letters(0)
                : AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) => CustomPaint(
                      foregroundPainter:
                          _SnowPainter(_controller.value, p.ice, widget.size),
                      child: letters(_controller.value),
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  /// 0 calm, 1 with the gust right on letter [i]. It enters and leaves well
  /// outside the word, so the loop has no seam.
  double _gustAt(int i, double t) {
    final distance = (t * 1.8 - .4) * _word.length - i;
    return exp(-distance * distance / 2.2);
  }

  Widget _letter(String letter, double gust, HiemalPalette p) => Transform(
        alignment: Alignment.bottomCenter,
        transform: Matrix4.skewX(-.28 * gust)
          ..multiply(Matrix4.translationValues(
              widget.size * .12 * gust, -widget.size * .1 * gust, 0)),
        child: Text(
          letter,
          style: TextStyle(
            fontFamily: 'PressStart2P',
            fontSize: widget.size,
            height: 1,
            color: Color.lerp(p.flurry, p.ice, gust),
          ),
        ),
      );
}

class _SnowPainter extends CustomPainter {
  const _SnowPainter(this.t, this.color, this.size);

  final double t;
  final Color color;
  final double size;

  @override
  void paint(Canvas canvas, Size box) {
    final random = Random(3);
    final paint = Paint();
    for (var i = 0; i < 18; i++) {
      // Whole laps per loop, so every flake meets its own start.
      final laps = 1 + random.nextInt(2);
      final x = (random.nextDouble() + t * laps) % 1;
      final y = random.nextDouble() + .1 * sin((t * laps + x) * pi * 2);
      final edge = random.nextBool() ? size / 9 : size / 6;
      paint.color = color.withValues(alpha: .75 * sin(x * pi));
      canvas.drawRect(
          Rect.fromLTWH(x * box.width, y * box.height, edge, edge), paint);
    }
  }

  @override
  bool shouldRepaint(_SnowPainter old) => old.t != t || old.color != color;
}

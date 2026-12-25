import 'dart:math';

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';

/// [child] frozen in a block of ice. Each tap cracks it further, and the third
/// one shatters it. Reduced motion and Potato Mode show the child thawed.
class HiemalIceBlock extends StatefulWidget {
  const HiemalIceBlock({
    super.key,
    required this.child,
    required this.height,
    this.onHit,
  });

  final Widget child;
  final double height;

  /// Called with the number of hits so far, up to [hits].
  final ValueChanged<int>? onHit;

  static const hits = 3;

  @override
  State<HiemalIceBlock> createState() => _HiemalIceBlockState();
}

class _HiemalIceBlockState extends State<HiemalIceBlock>
    with TickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 280), value: 1);
  late final AnimationController _shatter = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1000));
  // Knocks from inside until somebody helps.
  late final AnimationController _invite = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1900));
  int _count = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_count == 0 && !HiemalMotion.reduceMotion(context)) {
      if (!_invite.isAnimating) _invite.repeat();
    } else {
      _invite.stop();
    }
  }

  @override
  void dispose() {
    _invite.dispose();
    _shake.dispose();
    _shatter.dispose();
    super.dispose();
  }

  void _hit() {
    if (_count >= HiemalIceBlock.hits) return;
    _invite.stop();
    setState(() => _count++);
    if (_count == HiemalIceBlock.hits) {
      HiemalHaptics.big();
      _shatter.forward();
    } else {
      HiemalHaptics.change();
      _shake.forward(from: 0);
    }
    widget.onHit?.call(_count);
  }

  @override
  Widget build(BuildContext context) {
    if (HiemalMotion.reduceMotion(context)) {
      return SizedBox(height: widget.height, child: widget.child);
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: _hit,
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: AnimatedBuilder(
          animation: Listenable.merge([_invite, _shake, _shatter]),
          builder: (context, child) {
            final knock = _count == 0 ? (_invite.value / .22).clamp(0, 1) : 1;
            final jolt = sin(_shake.value * pi * 5) * 7 * (1 - _shake.value) +
                sin(knock * pi * 4) * 3 * (1 - knock);
            final freed = Curves.elasticOut.transform(_shatter.value);
            return Transform.translate(
              offset: Offset(jolt, 0),
              child: Stack(fit: StackFit.expand, children: [
                CustomPaint(
                  foregroundPainter: _IcePainter(
                    call: _count == 0 ? _invite.value : null,
                    hits: _count,
                    shatter: _shatter.value,
                    palette: HiemalPalette.of(context),
                  ),
                  child:
                      Transform.scale(scale: .86 + .14 * freed, child: child),
                ),
                if (_count < HiemalIceBlock.hits) _hint(context),
              ]),
            );
          },
          child: widget.child,
        ),
      ),
    );
  }

  /// Says what to do, on the thing to do it to.
  Widget _hint(BuildContext context) {
    final p = HiemalPalette.of(context);
    return Align(
      alignment: const Alignment(0, .84),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
        decoration:
            BoxDecoration(color: p.glacier, borderRadius: HiemalShape.pill),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.touch_app_rounded, size: 18, color: p.frost),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              switch (_count) {
                0 => 'tap to break the ice',
                1 => 'again!',
                _ => 'one more!',
              },
              style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: p.frost,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _IcePainter extends CustomPainter {
  const _IcePainter({
    required this.call,
    required this.hits,
    required this.shatter,
    required this.palette,
  });

  /// 0..1 while a ring marks where to tap, null once it has been.
  final double? call;
  final int hits;
  final double shatter;
  final HiemalPalette palette;

  static const _spokes = 11;
  static const _rings = [0.0, .3, .68, 1.0];

  @override
  void paint(Canvas canvas, Size size) {
    if (shatter >= 1) return;
    final random = Random(11);
    final center = Offset(size.width * .54, size.height * .46);
    final block = RRect.fromRectAndRadius(
        Offset.zero & size, const Radius.circular(HiemalShape.radiusTile));

    // One web of points: its lines are the cracks, its cells the shards.
    final reach = size.longestSide;
    final web = [
      for (final ring in _rings)
        [
          for (var i = 0; i < _spokes; i++)
            center +
                Offset.fromDirection(
                  (i + (random.nextDouble() - .5) * .6) * 2 * pi / _spokes,
                  reach *
                      ring *
                      (ring == 1 ? 1 : .75 + .5 * random.nextDouble()),
                ),
        ],
    ];

    final ice = Paint()
      ..color = palette.snowbank.withValues(alpha: .82 * (1 - shatter));
    final edge = Paint()
      ..color = palette.glacier.withValues(alpha: .5 * (1 - shatter))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeJoin = StrokeJoin.round;

    if (shatter == 0) {
      canvas.save();
      canvas.clipRRect(block);
      canvas.drawRRect(block, ice);
      final glint = Paint()
        ..color = palette.glacier.withValues(alpha: .07)
        ..strokeWidth = 26;
      canvas.drawLine(Offset(size.width * .1, size.height),
          Offset(size.width * .42, 0), glint);
      canvas.drawLine(Offset(size.width * .26, size.height),
          Offset(size.width * .58, 0), glint..strokeWidth = 8);
      for (var i = 0; i < _spokes; i++) {
        final next = (i + 1) % _spokes;
        for (var ring = 1; ring < _rings.length; ring++) {
          // The first hit cracks near the middle, the second runs outward.
          if (hits == 0 || (hits == 1 && (ring > 2 || i.isOdd))) continue;
          canvas.drawLine(web[ring - 1][i], web[ring][i], edge);
          if (ring < 3 && (hits > 1 || i % 4 == 0)) {
            canvas.drawLine(web[ring][i], web[ring][next], edge);
          }
        }
      }
      final ring = call;
      if (ring != null) {
        for (final late in const [.12, .3]) {
          final t = ((ring - late) / .6).clamp(0.0, 1.0);
          if (t <= 0 || t >= 1) continue;
          canvas.drawCircle(
              center,
              14 + 46 * Curves.easeOut.transform(t),
              Paint()
                ..color = palette.glacier.withValues(alpha: .8 * (1 - t))
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2.5);
        }
      }
      canvas.restore();
      canvas.drawRRect(
          block,
          Paint()
            ..color = palette.rimeStrong
            ..style = PaintingStyle.stroke);
      return;
    }

    final t = Curves.easeOut.transform(shatter);
    for (var ring = 1; ring < _rings.length; ring++) {
      for (var i = 0; i < _spokes; i++) {
        final next = (i + 1) % _spokes;
        final shard = Path()
          ..addPolygon([
            web[ring - 1][i],
            web[ring][i],
            web[ring][next],
            web[ring - 1][next],
          ], true);
        final cut = Path.combine(
            PathOperation.intersect, shard, Path()..addRRect(block));
        final middle = cut.getBounds().center;
        final away = middle - center;
        final speed = .5 + .9 * random.nextDouble();
        canvas.save();
        canvas.translate(middle.dx + away.dx * speed * t,
            middle.dy + away.dy * speed * t + 210 * shatter * shatter);
        canvas.rotate((random.nextDouble() - .5) * 3.4 * t);
        canvas.scale(1 - .35 * t);
        canvas.translate(-middle.dx, -middle.dy);
        canvas.drawPath(cut, ice);
        canvas.drawPath(cut, edge);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_IcePainter old) =>
      old.call != call ||
      old.hits != hits ||
      old.shatter != shatter ||
      old.palette != palette;
}

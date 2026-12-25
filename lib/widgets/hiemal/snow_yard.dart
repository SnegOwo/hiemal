import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:hiemal/theme/design_system.dart';

/// The end of Settings: a yard where a finger pours snow that piles up. Enough
/// of it and a snowman climbs out of the drift; poke him and he hops.
///
/// [child] sits on the snow. Frames only run while something is moving.
/// Reduced motion and Potato Mode show the finished scene, standing still.
class HiemalSnowYard extends StatefulWidget {
  const HiemalSnowYard({super.key, required this.child});

  final Widget child;

  @override
  State<HiemalSnowYard> createState() => _HiemalSnowYardState();
}

class _Flake {
  _Flake(this.x, this.y, this.vx, this.vy, this.r);
  double x, y, vx, vy;
  final double r;
}

class _HiemalSnowYardState extends State<HiemalSnowYard>
    with SingleTickerProviderStateMixin {
  static const _air = 210.0;
  static const _ground = 84.0;
  static const _columns = 72;
  static const _snowmanAfter = 90;
  static const _snowmanX = .74;
  static const _maxFlakes = 160;

  late final Ticker _ticker = createTicker(_tick);
  final _repaint = ValueNotifier<int>(0);
  final _random = Random();
  final _flakes = <_Flake>[];
  final _drift = List<double>.generate(
      _columns, (i) => 9 + 7 * sin(i / 9) + 4 * sin(i / 3.7 + 1));
  Duration _last = Duration.zero;
  int _landed = 0;
  double _grown = 0;
  double _hop = 1;
  bool _touched = false;
  bool _welcomed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (HiemalMotion.reduceMotion(context)) {
      _grown = 1;
    } else if (!_welcomed) {
      _welcomed = true;
      final width = MediaQuery.sizeOf(context).width;
      for (var i = 0; i < 16; i++) {
        _spawn(Offset(
            _random.nextDouble() * width, -_random.nextDouble() * _air * .6));
      }
      _run();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  void _run() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _spawn(Offset at) {
    if (_flakes.length >= _maxFlakes) return;
    _flakes.add(_Flake(
      at.dx + (_random.nextDouble() - .5) * 34,
      at.dy + (_random.nextDouble() - .5) * 22,
      (_random.nextDouble() - .5) * 46,
      20 + _random.nextDouble() * 40,
      1.4 + _random.nextDouble() * 2.2,
    ));
  }

  double _surfaceAt(double x, double width) {
    final at = (x / width * (_columns - 1)).clamp(0.0, _columns - 1.0);
    final i = at.floor(), j = min(i + 1, _columns - 1);
    return _air - (_drift[i] + (_drift[j] - _drift[i]) * (at - i));
  }

  void _tick(Duration elapsed) {
    final dt = min(.04, (elapsed - _last).inMicroseconds / 1e6);
    _last = elapsed;
    final width = context.size?.width ?? 0;
    if (width == 0) return;

    _flakes.removeWhere((f) {
      f.vy = min(230, f.vy + 210 * dt);
      f.vx *= 1 - 1.2 * dt;
      f.x =
          (f.x + (f.vx + 10 * sin(f.y / 26 + f.r * 9)) * dt).clamp(0.0, width);
      f.y += f.vy * dt;
      if (f.y < _surfaceAt(f.x, width)) return false;
      final column = (f.x / width * (_columns - 1)).round();
      if (_drift[column] < _air * .5) _drift[column] += f.r * 1.5;
      _landed++;
      return true;
    });
    // Steep piles slide, so a held finger builds a hill and not a spike.
    for (var pass = 0; pass < 2; pass++) {
      for (var i = 0; i < _columns - 1; i++) {
        final slope = _drift[i] - _drift[i + 1];
        if (slope.abs() <= 2.6) continue;
        final slide = (slope.abs() - 2.6) * .25 * slope.sign;
        _drift[i] -= slide;
        _drift[i + 1] += slide;
      }
    }
    if (_landed >= _snowmanAfter && _grown < 1) {
      if (_grown == 0) HiemalHaptics.big();
      _grown = min(1, _grown + dt / 1.1);
    }
    if (_hop < 1) _hop = min(1, _hop + dt / .55);
    _repaint.value++;
    if (_flakes.isEmpty && (_grown == 0 || _grown == 1) && _hop == 1) {
      _ticker.stop();
    }
  }

  void _pour(Offset at, int count) {
    if (HiemalMotion.reduceMotion(context) || at.dy > _air) return;
    if (!_touched) setState(() => _touched = true);
    for (var i = 0; i < count; i++) {
      _spawn(at);
    }
    _run();
  }

  void _down(PointerDownEvent event) {
    final width = context.size?.width ?? 0;
    final x = width * _snowmanX;
    final onSnowman = Rect.fromLTRB(
            x - 34, _surfaceAt(x, width) - 96, x + 34, _surfaceAt(x, width))
        .contains(event.localPosition);
    if (_grown == 1 && onSnowman && !HiemalMotion.reduceMotion(context)) {
      HiemalHaptics.change();
      _hop = 0;
      _run();
      return;
    }
    HiemalHaptics.tap();
    _pour(event.localPosition, 16);
  }

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _down,
      onPointerMove: (event) => _pour(event.localPosition, 2),
      child: SizedBox(
        height: _air + _ground + bottom,
        width: double.infinity,
        child: Stack(children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _YardPainter(
                  this,
                  snow: dark ? p.glacier : p.snowbank,
                  ink: dark ? p.frost : p.glacier,
                  cloth: p.rimeStrong,
                ),
              ),
            ),
          ),
          Positioned(
            top: 26,
            left: 20,
            right: 20,
            child: AnimatedOpacity(
              opacity: _touched || HiemalMotion.reduceMotion(context) ? 0 : 1,
              duration: HiemalMotion.large,
              child: Text(
                'you reached the snow. touch it',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: p.flurry,
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: bottom + 14,
            child: Center(
              child: DefaultTextStyle.merge(
                style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: dark ? p.frost : p.glacier,
                ),
                child: widget.child,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _YardPainter extends CustomPainter {
  _YardPainter(this.yard,
      {required this.snow, required this.ink, required this.cloth})
      : super(repaint: yard._repaint);

  final _HiemalSnowYardState yard;
  final Color snow;
  final Color ink;
  final Color cloth;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final white = Paint()..color = snow;
    if (yard._grown > 0) _snowman(canvas, size, white);

    final ground = Path()..moveTo(0, size.height);
    const last = _HiemalSnowYardState._columns - 1;
    for (var i = 0; i <= last; i++) {
      ground.lineTo(
          size.width * i / last, _HiemalSnowYardState._air - yard._drift[i]);
    }
    canvas.drawPath(
        ground
          ..lineTo(size.width, size.height)
          ..close(),
        white);
    for (final flake in yard._flakes) {
      canvas.drawCircle(Offset(flake.x, flake.y), flake.r, white);
    }
  }

  void _snowman(Canvas canvas, Size size, Paint white) {
    final x = size.width * _HiemalSnowYardState._snowmanX;
    final rise = Curves.easeOutBack.transform(yard._grown);
    final hop = sin(yard._hop * pi);
    canvas.save();
    canvas.translate(
        x, yard._surfaceAt(x, size.width) + 104 * (1 - rise) - 22 * hop);
    canvas.rotate(.1 * sin(yard._hop * pi * 2));
    final dark = Paint()..color = ink;
    final wool = Paint()..color = cloth;
    final arm = Paint()
      ..color = cloth
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    // Arms go up when he hops.
    for (final side in const [-1.0, 1.0]) {
      canvas.drawLine(
          Offset(17 * side, -40), Offset(36 * side, -46 - 18 * hop), arm);
    }
    canvas.drawCircle(const Offset(0, -12), 27, white);
    canvas.drawCircle(const Offset(0, -44), 19, white);
    canvas.drawCircle(const Offset(0, -69), 14, white);
    canvas.drawRRect(
        RRect.fromLTRBR(-13, -60, 13, -54, const Radius.circular(3)), wool);
    canvas.drawRRect(
        RRect.fromLTRBR(5, -58, 11, -42, const Radius.circular(3)), wool);
    canvas.drawRRect(
        RRect.fromLTRBR(-17, -82, 17, -78, const Radius.circular(2)), wool);
    canvas.drawRRect(
        RRect.fromLTRBR(-10, -97, 10, -79, const Radius.circular(3)), wool);
    for (final at in const [
      Offset(-5, -71),
      Offset(5, -71),
      Offset(0, -46),
      Offset(0, -37),
    ]) {
      canvas.drawCircle(at, 1.9, dark);
    }
    canvas.drawArc(
        const Rect.fromLTRB(-5, -70, 5, -62),
        .5,
        pi - 1,
        false,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_YardPainter old) =>
      old.yard != yard || old.snow != snow || old.cloth != cloth;
}

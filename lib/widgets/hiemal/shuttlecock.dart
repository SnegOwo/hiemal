import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:hiemal/theme/design_system.dart';

/// Something to do on an empty list: a shuttlecock (Ao no Hako) that can be
/// kept in the air. It never moves on its own, and there is no explanation.
class HiemalShuttlecock extends StatefulWidget {
  const HiemalShuttlecock({super.key});

  static const height = 260.0;

  @override
  State<HiemalShuttlecock> createState() => _HiemalShuttlecockState();
}

class _HiemalShuttlecockState extends State<HiemalShuttlecock>
    with SingleTickerProviderStateMixin {
  static const _gravity = 900.0;
  static const _drag = 1.5;
  static const _reach = 64.0;

  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  double _width = 0;
  // From where it lies: x to the right, y downwards.
  Offset _at = Offset.zero;
  Offset _speed = Offset.zero;
  double _angle = _lying;
  int _rally = 0;

  static const _lying = 1.9;

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  Offset get _rest => Offset(_width / 2, HiemalShuttlecock.height - 24);

  void _hit(TapDownDetails details) {
    final off = _rest + _at - details.localPosition;
    if (off.distance > _reach) return;
    HiemalHaptics.tap();
    setState(() {
      _rally++;
      // Hit it on the left and it goes right.
      _speed = Offset((off.dx * 5).clamp(-170.0, 170.0), -720);
    });
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = min((now - _last).inMicroseconds / 1e6, 1 / 30);
    _last = now;
    setState(() {
      // Feathers brake hard: quick up, slow down.
      _speed += Offset(0, _gravity) * dt - _speed * _drag * dt;
      _at += _speed * dt;
      final wall = max(0.0, _width / 2 - 24);
      if (_at.dx.abs() > wall) {
        _at = Offset(_at.dx.clamp(-wall, wall), _at.dy);
        _speed = Offset(-_speed.dx * .6, _speed.dy);
      }
      // The cork always leads.
      final heading = atan2(_speed.dy, _speed.dx) - pi / 2;
      final turn = atan2(sin(heading - _angle), cos(heading - _angle));
      _angle += turn * min(1.0, dt * 14);
      if (_at.dy >= 0 && _speed.dy > 0) {
        _at = Offset(_at.dx, 0);
        _speed = Offset.zero;
        _angle = _angle > 0 ? _lying : -_lying;
        _rally = 0;
        _ticker.stop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    return LayoutBuilder(builder: (context, constraints) {
      _width = constraints.maxWidth;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapDown: _hit,
        child: SizedBox(
          height: HiemalShuttlecock.height,
          width: double.infinity,
          child: Stack(children: [
            if (_rally > 1)
              Center(
                child: Text(
                  '$_rally',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 88,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    color: p.rime,
                  ),
                ),
              ),
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                    painter: _ShuttlePainter(_rest + _at, _angle, p)),
              ),
            ),
          ]),
        ),
      );
    });
  }
}

class _ShuttlePainter extends CustomPainter {
  const _ShuttlePainter(this.at, this.angle, this.palette);

  final Offset at;
  final double angle;
  final HiemalPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(angle);
    final fill = Paint()..color = palette.snowbank;
    final pen = Paint()
      ..color = palette.glacier
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // Upright: cork at the bottom, feathers open towards the top.
    const tips = 5;
    final skirt = Path()..moveTo(-6, 8);
    for (var i = 0; i < tips; i++) {
      final left = -18 + 36 * i / tips;
      final right = -18 + 36 * (i + 1) / tips;
      if (i == 0) skirt.lineTo(left, -18);
      skirt.quadraticBezierTo((left + right) / 2, -26, right, -18);
    }
    skirt
      ..lineTo(6, 8)
      ..close();
    canvas.drawPath(skirt, fill);
    canvas.drawPath(skirt, pen);
    for (var i = 1; i < tips; i++) {
      final t = i / tips;
      canvas.drawLine(Offset(-6 + 12 * t, 8), Offset(-18 + 36 * t, -18), pen);
    }
    canvas.drawLine(const Offset(-11.5, -4), const Offset(11.5, -4), pen);
    canvas.drawPath(
        Path()
          ..moveTo(-7, 8)
          ..lineTo(7, 8)
          ..arcToPoint(const Offset(-7, 8), radius: const Radius.circular(7))
          ..close(),
        Paint()..color = palette.glacier);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShuttlePainter old) =>
      old.at != at || old.angle != angle || old.palette != palette;
}
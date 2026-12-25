import 'dart:math';

import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:hiemal/pages/settings/optiontile.dart' show SettingsCard;
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal/widgets/hiemal/route_settled.dart';

/// The little instrument drawn on a [SettingTile].
enum SettingArt {
  moon,
  globe,
  bell,
  sliders,
  rows,
  house,
  tabs,
  wave,
  gauge,
  restore,
  play,
  link,
  star,
  door,
  layers,
  calendar,
  download,
}

/// A settings tile whose drawing moves while it is pressed, and once when it
/// first appears. The card tilts toward the finger.
class SettingTile extends StatefulWidget {
  const SettingTile({
    super.key,
    required this.art,
    required this.label,
    required this.onTap,
    this.desc,
    this.wide = false,
    this.artSize = 30,
    this.minHeight = 108,
  });

  final SettingArt art;
  final String label;
  final String? desc;
  final VoidCallback onTap;

  /// Drawing beside the text instead of above it.
  final bool wide;
  final double artSize;
  final double minHeight;

  @override
  State<SettingTile> createState() => _SettingTileState();
}

class _SettingTileState extends State<SettingTile>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    reverseDuration: const Duration(milliseconds: 620),
  )..addStatusListener((status) {
      // A quick tap still gets the whole gesture before it settles back.
      if (status == AnimationStatus.completed && !_held) _motion.reverse();
    });
  late final _curve = CurvedAnimation(
    parent: _motion,
    curve: HiemalMotion.air,
    reverseCurve: HiemalMotion.inOut,
  );
  bool _held = false;
  bool _woken = false;
  Offset? _downAt;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_woken) return;
    _woken = true;
    whenRouteSettles(context, () {
      if (mounted && !HiemalMotion.reduceMotion(context)) _motion.forward();
    });
  }

  @override
  void dispose() {
    _curve.dispose();
    _motion.dispose();
    super.dispose();
  }

  void _down(PointerDownEvent event) {
    if (HiemalMotion.reduceMotion(context)) return;
    _downAt = event.position;
    _held = true;
    _motion.forward();
  }

  void _release() {
    _downAt = null;
    _held = false;
    if (_motion.isCompleted) _motion.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    final art =
        SettingArtwork(art: widget.art, size: widget.artSize, motion: _curve);
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.label,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Geist',
            fontSize: widget.wide ? 17 : 15,
            height: 1.2,
            letterSpacing: -.2,
            fontWeight: FontWeight.w700,
            color: p.glacier,
          ),
        ),
        if (widget.desc != null) ...[
          const SizedBox(height: 4),
          Text(
            widget.desc!,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Geist',
              fontSize: 13,
              height: 1.3,
              fontWeight: FontWeight.w500,
              color: p.flurry,
            ),
          ),
        ],
      ],
    );
    return Listener(
      onPointerDown: _down,
      onPointerMove: (event) {
        final from = _downAt;
        // Scrolling the page is not pressing the tile.
        if (from != null && (event.position - from).distance > kTouchSlop) {
          _release();
        }
      },
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: HiemalPressScale(
        tilt: true,
        child: SettingsCard(
          child: InkWell(
            onTap: () {
              HiemalHaptics.tap();
              widget.onTap();
            },
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  minHeight: widget.wide ? 76 : widget.minHeight),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: widget.wide
                    ? Row(children: [
                        art,
                        const SizedBox(width: 16),
                        Expanded(child: text),
                      ])
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [art, const SizedBox(height: 14), text],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One drawing on its own, driven from outside.
class SettingArtwork extends StatelessWidget {
  const SettingArtwork({
    super.key,
    required this.art,
    required this.size,
    required this.motion,
  });

  final SettingArt art;
  final double size;
  final Animation<double> motion;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          size: Size.square(size),
          painter: _ArtPainter(art, motion, HiemalPalette.of(context)),
        ),
      );
}

/// Every drawing lives in a unit square; `t` runs 0 (rest) to 1 (pressed).
class _ArtPainter extends CustomPainter {
  _ArtPainter(this.art, this.motion, this.palette) : super(repaint: motion);

  final SettingArt art;
  final Animation<double> motion;
  final HiemalPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final t = motion.value;
    canvas.save();
    canvas.scale(size.width, size.height);
    final ink = Paint()
      ..color = palette.glacier
      ..style = PaintingStyle.stroke
      ..strokeWidth = .065
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final dim = Paint()
      ..color = palette.rimeStrong
      ..style = PaintingStyle.stroke
      ..strokeWidth = .065
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = palette.glacier;
    const c = Offset(.5, .5);
    void line(double x1, double y1, double x2, double y2, [Paint? paint]) =>
        canvas.drawLine(Offset(x1, y1), Offset(x2, y2), paint ?? ink);
    void box(double l, double top, double w, double h, Paint paint) =>
        canvas.drawRRect(
            RRect.fromLTRBR(
                l, top, l + w, top + h, Radius.circular(min(w, h) * .3)),
            paint);
    void turn(Offset about, double angle) {
      canvas.translate(about.dx, about.dy);
      canvas.rotate(angle);
      canvas.translate(-about.dx, -about.dy);
    }

    switch (art) {
      case SettingArt.moon:
        // The shadow slides off: crescent at rest, full moon when pressed.
        canvas.saveLayer(const Rect.fromLTWH(0, 0, 1, 1), Paint());
        canvas.drawCircle(c, .4, fill);
        canvas.drawCircle(Offset(.5 + .2 + .75 * t, .5 - .13 - .3 * t), .36,
            Paint()..blendMode = BlendMode.dstOut);
        canvas.restore();
        final star = Paint()..color = palette.flurry.withValues(alpha: 1 - t);
        canvas.drawCircle(const Offset(.78, .3), .022, star);
        canvas.drawCircle(const Offset(.66, .48), .014, star);
        canvas.drawCircle(const Offset(.88, .54), .016, star);
      case SettingArt.globe:
        canvas.drawCircle(c, .4, ink);
        line(.1, .5, .9, .5, dim);
        // Meridians sweep across, so the ball seems to turn.
        for (final at in const [.2, .7]) {
          final phase = (at + t * .5) % 1;
          final x = cos(phase * pi) * .4;
          canvas.drawArc(
              Rect.fromCenter(center: c, width: 2 * x.abs(), height: .8),
              x > 0 ? -pi / 2 : pi / 2,
              pi,
              false,
              ink);
        }
      case SettingArt.bell:
        turn(const Offset(.5, .1), sin(t * pi * 3) * .32 * (1 - t * .6));
        canvas.drawPath(
            Path()
              ..moveTo(.16, .7)
              ..quadraticBezierTo(.27, .6, .27, .42)
              ..arcToPoint(const Offset(.73, .42),
                  radius: const Radius.circular(.23))
              ..quadraticBezierTo(.73, .6, .84, .7)
              ..close(),
            ink);
        canvas.drawCircle(Offset(.5 - sin(t * pi * 3) * .1, .86), .06, fill);
      case SettingArt.sliders:
        for (final (y, from, to) in const [
          (.22, .3, .72),
          (.5, .7, .28),
          (.78, .42, .8),
        ]) {
          line(.08, y, .92, y, dim);
          canvas.drawCircle(Offset(from + (to - from) * t, y), .095, fill);
        }
      case SettingArt.rows:
        // The middle row jumps the queue.
        for (var i = 0; i < 3; i++) {
          final y = switch (i) {
            0 => .12 + .29 * t,
            1 => .41 - .29 * t,
            _ => .7,
          };
          box(.06, y, .2, .2, i == 1 ? fill : ink);
          line(.42, y + .1, i == 1 ? .92 : .8, y + .1, i == 1 ? ink : dim);
        }
      case SettingArt.house:
        // Home sections trade sizes.
        final split = .56 - .24 * t;
        box(.08, .08, .84, .26, dim);
        box(.08, .44, split - .04, .48, fill);
        box(.08 + split + .06, .44, .78 - split, .48, ink);
      case SettingArt.tabs:
        box(.08, .1, .84, .8, dim);
        line(.24, .32, .76, .32, dim);
        line(.22 + .32 * t, .32, .46 + .32 * t, .32);
        line(.24, .56, .76, .56, dim);
        line(.24, .72, .6, .72, dim);
      case SettingArt.wave:
        for (var i = 0; i < 6; i++) {
          final x = .1 + i * .16;
          final h =
              .1 + .28 * (.5 + .5 * sin(i * 1.7 + t * pi * 2)) * (.65 + .5 * t);
          line(x, .5 - h, x, .5 + h);
        }
      case SettingArt.gauge:
        const arc = Rect.fromLTWH(.08, .16, .84, .84);
        canvas.drawArc(arc, pi, pi, false, dim);
        canvas.drawArc(arc, pi, pi * (.25 + .65 * t), false, ink);
        final a = pi + pi * (.25 + .65 * t);
        const hub = Offset(.5, .58);
        canvas.drawLine(hub, hub + Offset(cos(a), sin(a)) * .28, ink);
        canvas.drawCircle(hub, .06, fill);
      case SettingArt.restore:
        canvas.save();
        turn(c, -t * pi * 2);
        canvas.drawArc(Rect.fromCircle(center: c, radius: .38), -pi * .8,
            pi * 1.7, false, ink);
        final tip = c + Offset(cos(-pi * .8), sin(-pi * .8)) * .38;
        canvas.drawLine(tip, tip + const Offset(-.02, -.18), ink);
        canvas.drawLine(tip, tip + const Offset(.18, .02), ink);
        canvas.restore();
        canvas.drawCircle(c, .07, fill);
      case SettingArt.play:
        canvas.drawCircle(c, .42, dim);
        canvas.drawArc(Rect.fromCircle(center: c, radius: .42), -pi / 2,
            pi * 2 * t, false, ink);
        canvas.drawPath(
            Path()
              ..moveTo(.42, .34)
              ..lineTo(.68, .5)
              ..lineTo(.42, .66)
              ..close(),
            fill);
      case SettingArt.link:
        // Two accounts drift together until they overlap.
        final gap = .22 - .1 * t;
        canvas.drawCircle(Offset(.5 - gap, .5), .25, ink);
        canvas.drawCircle(Offset(.5 + gap, .5), .25, ink);
        canvas.drawCircle(c, .03 + .05 * t, fill);
      case SettingArt.star:
        turn(c, t * pi * .4);
        final path = Path();
        for (var i = 0; i < 10; i++) {
          final r = i.isEven ? .4 + .06 * t : .18 + .02 * t;
          final a = -pi / 2 + i * pi / 5;
          final at = c + Offset(cos(a), sin(a)) * r;
          i == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
        }
        canvas.drawPath(path..close(), ink);
        canvas.drawPath(
            path, Paint()..color = palette.glacier.withValues(alpha: t));
      case SettingArt.door:
        canvas.drawPath(
            Path()
              ..moveTo(.5, .12)
              ..lineTo(.14, .12)
              ..lineTo(.14, .88)
              ..lineTo(.5, .88),
            dim);
        final x = .1 * t;
        line(.36 + x, .5, .84 + x * .6, .5);
        line(.68 + x * .6, .34, .84 + x * .6, .5);
        line(.68 + x * .6, .66, .84 + x * .6, .5);
      case SettingArt.calendar:
        box(.08, .14, .84, .78, dim);
        line(.3, .06, .3, .2);
        line(.7, .06, .7, .2);
        // The day slides along the week.
        for (var i = 0; i < 3; i++) {
          canvas.drawCircle(Offset(.28 + .22 * i, .42), .035, fill);
        }
        box(.2 + .44 * t, .58, .17, .2, fill);
      case SettingArt.download:
        line(.14, .72, .14, .88, dim);
        line(.14, .88, .86, .88, dim);
        line(.86, .72, .86, .88, dim);
        final y = .12 * t;
        line(.5, .1 + y, .5, .58 + y);
        line(.3, .4 + y, .5, .6 + y);
        line(.7, .4 + y, .5, .6 + y);
      case SettingArt.layers:
        for (var i = 2; i >= 0; i--) {
          final y = .36 + (i - .5) * (.13 + .07 * t);
          canvas.drawPath(
              Path()
                ..moveTo(.5, y - .2)
                ..lineTo(.9, y)
                ..lineTo(.5, y + .2)
                ..lineTo(.1, y)
                ..close(),
              i == 0 ? ink : dim);
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ArtPainter oldDelegate) =>
      oldDelegate.art != art || oldDelegate.palette != palette;
}

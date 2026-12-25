import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/frost_pane.dart';
import 'package:hiemal/widgets/hiemal/route_settled.dart';

/// The first thing anyone sees: Hiemal's name freezes over, and the first
/// touch, wherever it lands, cracks the whole screen from that point and
/// shatters it. [onBreak] is when the page behind should come in, [onGone] is
/// when this can be removed.
class IntroIce extends StatefulWidget {
  const IntroIce({
    super.key,
    required this.onBreak,
    required this.onGone,
    required this.foot,
  });

  final VoidCallback onBreak;
  final VoidCallback onGone;

  /// Sits on the ice. Gets the callback that breaks it, for screen readers.
  final Widget Function(VoidCallback smash) foot;

  @override
  State<IntroIce> createState() => _IntroIceState();
}

class _IntroIceState extends State<IntroIce> with TickerProviderStateMixin {
  static const _burstAt = .27;

  late final AnimationController _freeze = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2600));
  late final AnimationController _smash = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1750))
    ..addListener(_onSmash);
  _Ice? _ice;
  _Shards? _shards;
  bool _broken = false;
  Timer? _waiting;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_waiting != null) return;
    // The first frame draws all the ice. Let it land before anything moves.
    whenRouteSettles(context, () {
      if (!mounted) return;
      _waiting = Timer(const Duration(milliseconds: 350), () {
        if (_shards == null) _freeze.forward();
      });
    });
  }

  @override
  void dispose() {
    _waiting?.cancel();
    _freeze.dispose();
    _smash.dispose();
    _ice?.dispose();
    super.dispose();
  }

  void _hit(Offset at) {
    final ice = _ice;
    if (_shards != null || ice == null) return;
    HiemalHaptics.change();
    setState(() => _shards = _Shards(ice.size, at));
    _freeze.animateTo(1, duration: const Duration(milliseconds: 160));
    _smash.forward().whenComplete(() {
      if (mounted) widget.onGone();
    });
  }

  void _onSmash() {
    if (_broken || _smash.value < _burstAt) return;
    _broken = true;
    HiemalHaptics.big();
    widget.onBreak();
  }

  @override
  Widget build(BuildContext context) {
    final palette = HiemalPalette.of(context);
    final touched = _shards != null;
    return IgnorePointer(
      ignoring: touched,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) => _hit(event.localPosition),
        child: LayoutBuilder(builder: (context, constraints) {
          final size = constraints.biggest;
          if (_ice?.size != size || !identical(_ice?.palette, palette)) {
            _ice?.dispose();
            _ice = _Ice(size, palette);
          }
          return Stack(fit: StackFit.expand, children: [
            RepaintBoundary(
              child: CustomPaint(
                  painter: _IcePainter(_ice!, _shards, _freeze, _smash)),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: AnimatedOpacity(
                  opacity: touched ? 0 : 1,
                  duration: HiemalMotion.reveal,
                  child: widget.foot(() => _hit(size.center(Offset.zero))),
                ),
              ),
            ),
          ]);
        }),
      ),
    );
  }
}

/// The pictures everything is drawn from, made once.
class _Ice {
  _Ice(this.size, this.palette) {
    clear = _picture((canvas) {
      canvas.drawRect(Offset.zero & size, Paint()..color = palette.frost);
      final name = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: 'hiemal',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 100,
            height: 1,
            fontWeight: FontWeight.w700,
            letterSpacing: -4,
            color: palette.glacier,
          ),
        ),
      )..layout();
      canvas.save();
      canvas.translate(size.width / 2, size.height * nameAt);
      canvas.scale(min(size.width * .8, 420) / name.width);
      name.paint(canvas, Offset(-name.width / 2, -name.height / 2));
      canvas.restore();
      name.dispose();
    });
    frost = _picture((canvas) {
      canvas.drawRect(Offset.zero & size,
          Paint()..color = palette.snowbank.withValues(alpha: .62));
      final glint = Paint()..color = palette.glacier.withValues(alpha: .045);
      for (final (from, width) in const [(.05, 70.0), (.38, 18.0)]) {
        canvas.drawLine(Offset(size.width * from, size.height),
            Offset(size.width * (from + .75), 0), glint..strokeWidth = width);
      }
      paintHiemalFrost(canvas, size, palette, roots: 30);
    });
    whole = _picture((canvas) {
      drawLayer(canvas, clear);
      drawLayer(canvas, frost);
    });
  }

  static const density = 2.0;
  static const nameAt = .42;

  final Size size;
  final HiemalPalette palette;
  late final ui.Image clear;
  late final ui.Image frost;
  late final ui.Image whole;

  void drawLayer(Canvas canvas, ui.Image image) => canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium);

  ui.Image _picture(void Function(Canvas canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder)..scale(density));
    final picture = recorder.endRecording();
    final image = picture.toImageSync(max(1, (size.width * density).ceil()),
        max(1, (size.height * density).ceil()));
    picture.dispose();
    return image;
  }

  void dispose() {
    clear.dispose();
    frost.dispose();
    whole.dispose();
  }
}

typedef _Shard = ({
  List<Offset> corners,
  Offset middle,
  Offset away,
  double delay,
  double push,
  double near,
  double spin,
  double axis,
  double flip,
});

/// A web around the touch: its lines are the cracks, its cells the shards.
class _Shards {
  _Shards(Size size, this.origin) {
    for (final corner in [
      Offset.zero,
      size.topRight(Offset.zero),
      size.bottomLeft(Offset.zero),
      size.bottomRight(Offset.zero),
    ]) {
      reach = max(reach, (corner - origin).distance);
    }
    final random = Random(5);
    web = [
      for (final ring in _rings)
        [
          for (var i = 0; i < spokes; i++)
            origin +
                Offset.fromDirection(
                    (i + (random.nextDouble() - .5) * .95) * 2 * pi / spokes,
                    reach *
                        ring *
                        (ring > 1 ? 1 : .62 + .76 * random.nextDouble())),
        ],
    ];
    for (var ring = 1; ring < web.length; ring++) {
      for (var i = 0; i < spokes; i++) {
        final next = (i + 1) % spokes;
        final corners = [
          web[ring - 1][i],
          web[ring][i],
          web[ring][next],
          web[ring - 1][next],
        ];
        final middle = corners.reduce((a, b) => a + b) / 4;
        final away = middle - origin;
        shards.add((
          corners: corners,
          middle: middle,
          away: away / max(1, away.distance),
          delay: .22 * (away.distance / reach).clamp(0.0, 1.0),
          push: 50 + 170 * random.nextDouble(),
          near: .1 + .75 * random.nextDouble(),
          spin: (random.nextDouble() - .5) * 3,
          axis: random.nextDouble() * pi,
          flip: (random.nextDouble() - .5) * 7,
        ));
      }
    }
  }

  static const spokes = 17;
  static const _rings = [0.0, .05, .14, .27, .45, .7, 1.3];

  final Offset origin;
  double reach = 1;
  late final List<List<Offset>> web;
  final shards = <_Shard>[];
}

class _IcePainter extends CustomPainter {
  _IcePainter(this.ice, this.broken, this.freeze, this.smash)
      : super(repaint: Listenable.merge([freeze, smash]));

  final _Ice ice;
  final _Shards? broken;
  final Animation<double> freeze;
  final Animation<double> smash;

  @override
  void paint(Canvas canvas, Size size) {
    final web = broken;
    if (web != null && smash.value >= _IntroIceState._burstAt) {
      _burst(canvas, size, web);
      return;
    }
    canvas.save();
    if (web != null) {
      final jolt = 1 - smash.value / _IntroIceState._burstAt;
      canvas.translate(sin(smash.value * 190) * 4 * jolt, 0);
    }
    ice.drawLayer(canvas, ice.clear);
    _frostOver(canvas, size);
    if (web != null) _cracks(canvas, web);
    canvas.restore();
  }

  /// Frost creeps in from the edges and closes over the name last.
  void _frostOver(Canvas canvas, Size size) {
    // The name stays readable for a moment first.
    final t = ((freeze.value - .16) / .84).clamp(0.0, 1.0);
    if (t <= 0) return;
    if (t >= 1) {
      ice.drawLayer(canvas, ice.frost);
      return;
    }
    final open = size.longestSide * .85 * (1 - Curves.easeInOut.transform(t));
    canvas.saveLayer(Offset.zero & size, Paint());
    ice.drawLayer(canvas, ice.frost);
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..blendMode = BlendMode.dstOut
          ..shader = ui.Gradient.radial(
              Offset(size.width / 2, size.height * _Ice.nameAt),
              open + 1,
              const [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
              const [0, .55, 1]));
    canvas.restore();
  }

  void _cracks(Canvas canvas, _Shards web) {
    final run = Curves.easeOut.transform(
        (smash.value / (_IntroIceState._burstAt * .8)).clamp(0.0, 1.0));
    final front = web.reach * 1.35 * run;
    // Fixed, so a crack never changes its mind between two frames.
    final random = Random(9);
    for (var ring = 1; ring < web.web.length; ring++) {
      // Wide open at the finger, hairlines further out.
      final lines = Path();
      for (var i = 0; i < _Shards.spokes; i++) {
        final joined = random.nextDouble() < (ring < 3 ? .75 : .3);
        // Some cracks die on their way out.
        if (ring > 3 && (i * 7 + 3) % 5 < ring - 3) continue;
        final from = web.web[ring - 1][i];
        final to = web.web[ring][i];
        final start = (from - web.origin).distance;
        final end = (to - web.origin).distance;
        if (front <= start) continue;
        final part = ((front - start) / max(1, end - start)).clamp(0.0, 1.0);
        // A kink on the way: ice does not crack in straight lines.
        final way = to - from;
        final kink = Offset.lerp(from, to, .5)! +
            Offset(-way.dy, way.dx) * (((i * 5 + ring * 3) % 7) - 3) * .03;
        final bend = Offset.lerp(from, kink, min(1, part * 2))!;
        lines
          ..moveTo(from.dx, from.dy)
          ..lineTo(bend.dx, bend.dy);
        if (part > .5) {
          final tip = Offset.lerp(kink, to, part * 2 - 1)!;
          lines.lineTo(tip.dx, tip.dy);
        }
        if (part < 1 || !joined) continue;
        final side = web.web[ring][(i + 1) % _Shards.spokes];
        lines
          ..moveTo(to.dx, to.dy)
          ..lineTo(side.dx, side.dy);
      }
      canvas.drawPath(
          lines,
          Paint()
            ..color = ice.palette.glacier.withValues(alpha: .95 - .1 * ring)
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = 2.6 / ring + .5);
    }
  }

  /// Every shard in one draw call: the ice picture is its texture.
  void _burst(Canvas canvas, Size size, _Shards web) {
    final time =
        (smash.value - _IntroIceState._burstAt) / (1 - _IntroIceState._burstAt);
    final places = Float32List(web.shards.length * 12);
    final picture = Float32List(web.shards.length * 12);
    final tints = Int32List(web.shards.length * 6);
    final rims = Path();
    var n = 0;
    for (final shard in web.shards) {
      final u = ((time - shard.delay) / (1 - shard.delay)).clamp(0.0, 1.0);
      final go = Curves.easeOut.transform(u);
      final at = shard.middle +
          shard.away * shard.push * go +
          Offset(0, size.height * .75 * u * u);
      // Tumbles around its own axis, and some of it flies at you.
      final flip = cos(shard.flip * u);
      final grow = 1 + shard.near * go;
      final ax = cos(shard.axis), ay = sin(shard.axis);
      final sx = cos(shard.spin * u), sy = sin(shard.spin * u);
      Offset place(Offset corner) {
        final d = corner - shard.middle;
        final along = d.dx * ax + d.dy * ay;
        final across = (d.dy * ax - d.dx * ay) * flip;
        final x = along * ax - across * ay;
        final y = along * ay + across * ax;
        return at + Offset(x * sx - y * sy, x * sy + y * sx) * grow;
      }

      final alpha =
          1 - Curves.easeIn.transform(((u - .35) / .65).clamp(0.0, 1.0));
      final light = .72 + .28 * flip.abs();
      final tint =
          Color.from(alpha: alpha, red: light, green: light, blue: light)
              .toARGB32();
      final spots = [for (final corner in shard.corners) place(corner)];
      for (final corner in const [0, 1, 2, 0, 2, 3]) {
        places[n * 2] = spots[corner].dx;
        places[n * 2 + 1] = spots[corner].dy;
        picture[n * 2] = shard.corners[corner].dx;
        picture[n * 2 + 1] = shard.corners[corner].dy;
        tints[n++] = tint;
      }
      if (alpha > .05) rims.addPolygon(spots, true);
    }
    final mesh = ui.Vertices.raw(ui.VertexMode.triangles, places,
        textureCoordinates: picture, colors: tints);
    canvas.drawVertices(
        mesh,
        BlendMode.modulate,
        Paint()
          ..shader = ImageShader(
              ice.whole,
              TileMode.decal,
              TileMode.decal,
              Matrix4.diagonal3Values(1 / _Ice.density, 1 / _Ice.density, 1)
                  .storage,
              filterQuality: FilterQuality.medium));
    mesh.dispose();
    canvas.drawPath(
        rims,
        Paint()
          ..color = ice.palette.glacier.withValues(alpha: .5 * (1 - time))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
    _dust(canvas, web, time);
  }

  void _dust(Canvas canvas, _Shards web, double time) {
    final random = Random(3);
    final go = Curves.easeOutCubic.transform(time);
    for (final (size, alpha) in const [(2.0, .9), (3.5, .7), (5.5, .5)]) {
      canvas.drawPoints(
          ui.PointMode.points,
          [
            for (var i = 0; i < 45; i++)
              web.origin +
                  Offset.fromDirection(random.nextDouble() * 2 * pi,
                      web.reach * go * (.1 + .9 * random.nextDouble())) +
                  Offset(0, 160 * time * time),
          ],
          Paint()
            ..color = ice.palette.glacier.withValues(alpha: alpha * (1 - time))
            ..strokeWidth = size
            ..strokeCap = StrokeCap.round);
    }
  }

  @override
  bool shouldRepaint(_IcePainter old) => old.ice != ice || old.broken != broken;
}

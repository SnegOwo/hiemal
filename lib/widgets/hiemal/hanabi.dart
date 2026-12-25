import 'dart:math';

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/route_settled.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One firework. [t] runs from 0, when it leaves the ground, to 1, when the
/// last spark is gone. It opens like a snow crystal: six arms and their twigs.
void paintHanabi(
  Canvas canvas, {
  required Offset from,
  required Offset at,
  required double t,
  required double reach,
  required Color color,
  required double pixel,
  double turn = 0,
}) {
  if (t <= 0 || t >= 1) return;
  const opens = .3;
  final paint = Paint()..isAntiAlias = false;
  void spark(Offset spot, double alpha, [double scale = 1]) {
    if (alpha <= 0.02) return;
    paint.color = color.withValues(alpha: alpha.clamp(0.0, 1.0));
    // On a grid, so it stays pixel art however it moves.
    final x = (spot.dx / pixel).round() * pixel;
    final y = (spot.dy / pixel).round() * pixel;
    canvas.drawRect(Rect.fromLTWH(x, y, pixel * scale, pixel * scale), paint);
  }

  if (t < opens) {
    for (var tail = 0; tail < 5; tail++) {
      final rise = Curves.easeOut
          .transform(((t - tail * .02) / opens).clamp(0.0, 1.0));
      spark(Offset.lerp(from, at, rise)!, (1 - tail / 5) * .9);
    }
    return;
  }
  final u = (t - opens) / (1 - opens);
  final out = Curves.easeOutCubic.transform(u);
  final fade = 1 - Curves.easeIn.transform(u);
  final fall = Offset(0, reach * .35 * u * u);
  spark(at, 1 - u * 5, 2);
  for (var arm = 0; arm < 6; arm++) {
    final angle = turn + arm * pi / 3;
    for (var step = 1; step <= 5; step++) {
      final along = Offset.fromDirection(angle, reach * out * step / 5);
      // The tips burn longest.
      spark(at + along + fall, fade * (.35 + .65 * step / 5));
      if (step != 3 && step != 4) continue;
      for (final side in const [-1, 1]) {
        spark(
            at +
                along +
                Offset.fromDirection(
                    angle + side * pi / 3, reach * out * (step == 3 ? .3 : .2)) +
                fall,
            fade * .8);
      }
    }
  }
}

/// The pixel "HANABI" wordmark of 0.1.7: fireworks go up behind the letters
/// and light the ones they open over. Reduced motion and Potato Mode keep the
/// lettering still.
class HanabiBadge extends StatefulWidget {
  const HanabiBadge({super.key, this.size = 18});

  final double size;

  @override
  State<HanabiBadge> createState() => _HanabiBadgeState();
}

class _HanabiBadgeState extends State<HanabiBadge>
    with SingleTickerProviderStateMixin {
  static const _word = 'HANABI';

  /// Where along the word each one opens, and when it is lit.
  static const _shots = [(.2, 0.0), (.78, .3), (.48, .6)];
  static const _life = .55;

  late final AnimationController _time = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 4200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (HiemalMotion.reduceMotion(context)) {
      _time.stop();
    } else if (!_time.isAnimating) {
      whenRouteSettles(context, () {
        if (mounted && !_time.isAnimating) _time.repeat();
      });
    }
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  /// 0..1 of one shot's life; it wraps, so the loop has no seam.
  static double _age(double start, double t) => ((t - start) % 1) / _life;

  double _light(int letter, double t) {
    var light = 0.0;
    for (final (x, start) in _shots) {
      final age = _age(start, t);
      if (age < .3 || age > 1) continue;
      final far = (x * _word.length - letter - .5).abs();
      light = max(light, (1 - (age - .3) / .7) * exp(-far * far / 2.4));
    }
    return light;
  }

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    final still = HiemalMotion.reduceMotion(context);
    Widget letters(double t) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < _word.length; i++)
            Text(_word[i],
                style: TextStyle(
                  fontFamily: 'PressStart2P',
                  fontSize: widget.size,
                  height: 1,
                  color: Color.lerp(
                      p.flurry, p.ice, still ? .5 : _light(i, t)),
                )),
        ]);
    return Semantics(
      label: _word,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: SizedBox(
            height: widget.size * 1.45,
            child: still
                ? Center(widthFactor: 1, child: letters(0))
                : AnimatedBuilder(
                    animation: _time,
                    builder: (context, _) => CustomPaint(
                      painter:
                          _BadgeSky(_time.value, p.glacier, widget.size),
                      child: Center(widthFactor: 1, child: letters(_time.value)),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _BadgeSky extends CustomPainter {
  const _BadgeSky(this.t, this.color, this.size);

  final double t;
  final Color color;
  final double size;

  @override
  void paint(Canvas canvas, Size box) {
    for (final (x, start) in _HanabiBadgeState._shots) {
      paintHanabi(canvas,
          from: Offset(box.width * x, box.height * 1.1),
          at: Offset(box.width * x, box.height * .32),
          t: _HanabiBadgeState._age(start, t),
          reach: size * 1.5,
          color: color.withValues(alpha: .9),
          pixel: max(1.5, size / 9),
          turn: x);
    }
  }

  @override
  bool shouldRepaint(_BadgeSky old) => old.t != t || old.color != color;
}

const _seenKey = 'new_year_seen';

/// The year to celebrate, or null outside its first days.
int? newYearFor(DateTime now) => now.month == 1 && now.day <= 5 ? now.year : null;

/// Fireworks over the app, once a year, on the first opening of the first
/// days of January. Nothing waits for it: every touch goes straight through,
/// and the first one sends it away.
Future<void> maybeCelebrateNewYear(BuildContext context,
    {DateTime? now}) async {
  final year = newYearFor(now ?? DateTime.now());
  if (year == null) return;
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getInt(_seenKey) == year || !context.mounted) return;
  await prefs.setInt(_seenKey, year);
  if (!context.mounted || HiemalMotion.reduceMotion(context)) return;
  late final OverlayEntry sky;
  sky = OverlayEntry(
      builder: (_) => NewYearSky(year: year, onDone: () => sky.remove()));
  Overlay.of(context, rootOverlay: true).insert(sky);
}

class NewYearSky extends StatefulWidget {
  const NewYearSky({super.key, required this.year, required this.onDone});

  final int year;
  final VoidCallback onDone;

  @override
  State<NewYearSky> createState() => _NewYearSkyState();
}

class _NewYearSkyState extends State<NewYearSky> with TickerProviderStateMixin {
  late final AnimationController _time = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 7200))
    ..forward().whenComplete(_leave);
  late final AnimationController _away =
      AnimationController(vsync: this, duration: HiemalMotion.large);
  bool _opened = false;

  @override
  void initState() {
    super.initState();
    _time.addListener(() {
      if (_opened || _time.value < _SkyPainter.gathers) return;
      _opened = true;
      HiemalHaptics.big();
    });
  }

  @override
  void dispose() {
    _time.dispose();
    _away.dispose();
    super.dispose();
  }

  void _leave() {
    if (!mounted || _away.isAnimating || _away.isCompleted) return;
    _away.forward().whenComplete(() {
      if (mounted) widget.onDone();
    });
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => _leave(),
          child: IgnorePointer(
            child: FadeTransition(
              opacity: ReverseAnimation(_away),
              child: RepaintBoundary(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _SkyPainter(
                      _time, widget.year, HiemalPalette.of(context)),
                ),
              ),
            ),
          ),
        ),
      );
}

/// 0 to 9, five dots wide and seven tall.
const pixelDigits = [
  ['01110', '10001', '10011', '10101', '11001', '10001', '01110'],
  ['00100', '01100', '00100', '00100', '00100', '00100', '01110'],
  ['01110', '10001', '00001', '00010', '00100', '01000', '11111'],
  ['11110', '00001', '00001', '01110', '00001', '00001', '11110'],
  ['00010', '00110', '01010', '10010', '11111', '00010', '00010'],
  ['11111', '10000', '11110', '00001', '00001', '10001', '01110'],
  ['00110', '01000', '10000', '11110', '10001', '10001', '01110'],
  ['11111', '00001', '00010', '00100', '01000', '01000', '01000'],
  ['01110', '10001', '10001', '01110', '10001', '10001', '01110'],
  ['01110', '10001', '10001', '01111', '00001', '00010', '01100'],
];

/// Fireworks, then the sparks of the last one gather into the year, stay a
/// moment, and come down like snow.
class _SkyPainter extends CustomPainter {
  _SkyPainter(this.time, this.year, this.palette) : super(repaint: time);

  final Animation<double> time;
  final int year;
  final HiemalPalette palette;

  static const gathers = .3, stands = .46, falls = .74;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    // The app stays visible behind, only quieter.
    final dusk = Curves.easeInOut.transform((t / .08).clamp(0.0, 1.0)) *
        (1 - Curves.easeInOut.transform(((t - .86) / .14).clamp(0.0, 1.0)));
    canvas.drawRect(Offset.zero & size,
        Paint()..color = palette.frost.withValues(alpha: .82 * dusk));

    final random = Random(year);
    for (var i = 0; i < 11; i++) {
      final start = i * .052 + random.nextDouble() * .03;
      final x = size.width * (.12 + .76 * random.nextDouble());
      final y = size.height * (.1 + .5 * random.nextDouble());
      paintHanabi(canvas,
          from: Offset(x + (random.nextDouble() - .5) * 60, size.height),
          at: Offset(x, y),
          t: (t - start) / .3,
          reach: size.shortestSide * (.14 + .16 * random.nextDouble()),
          color: palette.glacier.withValues(alpha: i.isEven ? .9 : .6),
          pixel: 3,
          turn: random.nextDouble());
    }
    if (t < gathers) return;

    final digits = '$year'.split('').map(int.parse).toList();
    final cell = min(size.width * .8, 420) / (digits.length * 6 - 1);
    final left = (size.width - (digits.length * 6 - 1) * cell) / 2;
    final top = size.height * .4 - 3.5 * cell;
    final centre = Offset(size.width / 2, size.height * .4);
    final gather = ((t - gathers) / (stands - gathers)).clamp(0.0, 1.0);
    final fall = ((t - falls) / (1 - falls)).clamp(0.0, 1.0);
    final paint = Paint()..isAntiAlias = false;
    for (final (d, digit) in digits.indexed) {
      for (var row = 0; row < 7; row++) {
        for (var column = 0; column < 5; column++) {
          final late = random.nextDouble();
          final angle = random.nextDouble() * 2 * pi;
          final sway = random.nextDouble();
          if (pixelDigits[digit][row][column] == '0') continue;
          final home =
              Offset(left + (d * 6 + column) * cell, top + row * cell);
          final wide = size.shortestSide * (.3 + .4 * sway);
          // Thrown out first, then drawn in to its place.
          final out = Curves.easeOutCubic.transform((gather * 2).clamp(0, 1));
          final home01 = Curves.easeInOutCubic
              .transform(((gather - .3 - late * .2) / .5).clamp(0.0, 1.0));
          var spot = Offset.lerp(
              centre + Offset.fromDirection(angle, wide * out), home, home01)!;
          final drop = Curves.easeIn
              .transform(((fall - late * .35) / .65).clamp(0.0, 1.0));
          spot += Offset(sin(drop * 6 + sway * 6) * 16 * drop,
              size.height * .55 * drop);
          final glow = .8 + .2 * sin(t * 90 + late * 40);
          paint.color =
              palette.glacier.withValues(alpha: glow * (1 - drop));
          canvas.drawRect(spot & Size.square(cell * .86), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) =>
      old.year != year || old.palette != palette;
}

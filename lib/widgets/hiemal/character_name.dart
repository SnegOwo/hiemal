import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';

enum _Secret { cut, vanish, tilt, again, alias, flowers }

/// Whole names, in any order and with or without a comma.
const _secrets = {
  'denji': _Secret.cut,
  'mai sakurajima': _Secret.vanish,
  'koyomi araragi': _Secret.tilt,
  'subaru natsuki': _Secret.again,
  'makoto edamura': _Secret.alias,
  'frieren': _Secret.flowers,
};

_Secret? _secretOf(String name) {
  Set<String> words(String text) => text
      .toLowerCase()
      .split(RegExp(r'[\s,]+'))
      .where((word) => word.isNotEmpty)
      .toSet();
  final mine = words(name);
  for (final entry in _secrets.entries) {
    final theirs = words(entry.key);
    if (mine.length == theirs.length && mine.containsAll(theirs)) {
      return entry.value;
    }
  }
  return null;
}

/// A character's name. A few of them answer when tapped, and nothing says so.
/// Everyone else, and everyone with reduced motion, gets plain text.
class CharacterName extends StatelessWidget {
  const CharacterName(this.name, {super.key, required this.style});

  final String name;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final secret = _secretOf(name);
    final text = Text(name, textAlign: TextAlign.center, style: style);
    if (secret == null || HiemalMotion.reduceMotion(context)) return text;
    return _SecretName(
        key: ValueKey(name), secret: secret, name: name, style: style);
  }
}

class _SecretName extends StatefulWidget {
  const _SecretName(
      {super.key,
      required this.secret,
      required this.name,
      required this.style});

  final _Secret secret;
  final String name;
  final TextStyle style;

  @override
  State<_SecretName> createState() => _SecretNameState();
}

class _SecretNameState extends State<_SecretName>
    with SingleTickerProviderStateMixin {
  late final AnimationController _time = AnimationController(
    vsync: this,
    duration: switch (widget.secret) {
      _Secret.cut => const Duration(milliseconds: 1300),
      _Secret.vanish => const Duration(seconds: 12),
      _Secret.tilt => const Duration(milliseconds: 3200),
      _Secret.again => const Duration(milliseconds: 1500),
      _Secret.alias => const Duration(milliseconds: 2600),
      _Secret.flowers => const Duration(milliseconds: 2600),
    },
  );
  int _lives = 1;

  @override
  void initState() {
    super.initState();
    // She starts to slip away as soon as you stop looking.
    if (widget.secret == _Secret.vanish) _time.forward();
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  void _tap() {
    if (widget.secret == _Secret.vanish) {
      HiemalHaptics.tap();
      _time.forward(from: 0);
      return;
    }
    if (_time.isAnimating) return;
    HiemalHaptics.change();
    if (widget.secret == _Secret.again) _lives++;
    _time.forward(from: 0);
  }

  /// 0..1 between two moments of the whole.
  double _at(double from, double to, [Curve curve = Curves.easeInOut]) =>
      curve.transform(((_time.value - from) / (to - from)).clamp(0.0, 1.0));

  Text _text([String? text]) => Text(text ?? widget.name,
      textAlign: TextAlign.center, style: widget.style);

  @override
  Widget build(BuildContext context) => Semantics(
        label: widget.name,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _tap,
          child: AnimatedBuilder(
            animation: _time,
            builder: (context, _) => switch (widget.secret) {
              _Secret.cut => _cut(context),
              _Secret.vanish => Opacity(
                  opacity: 1 - .95 * _at(.2, 1, Curves.easeIn), child: _text()),
              _Secret.tilt => Transform.rotate(
                  angle: -.42 * (_at(0, .45) - _at(.78, 1, Curves.easeOutBack)),
                  alignment: const Alignment(.4, 1),
                  child: _text()),
              _Secret.again => _again(context),
              _Secret.alias => _text(_scrambled()),
              _Secret.flowers => _flowers(context),
            },
          ),
        ),
      );

  Widget _cut(BuildContext context) {
    final t = _time.value;
    if (t == 0 || t == 1) return _text();
    // The engine turns over, then one clean cut.
    final rev = sin(t * 260) * 2.2 * (1 - _at(.2, .24));
    final apart = _at(.22, .34, Curves.easeOutCubic) -
        _at(.72, .9, Curves.easeInOutCubic);
    Widget half(bool top) => ClipPath(
          clipper: _Slant(top),
          child: Transform.translate(
            offset: Offset(top ? 11 : -11, top ? -4 : 4) * apart,
            child: _text(),
          ),
        );
    return Transform.translate(
      offset: Offset(rev, 0),
      child: CustomPaint(
        foregroundPainter: _Slash(_at(.18, .3, Curves.easeOut),
            1 - _at(.34, .55), HiemalPalette.of(context).glacier),
        child: Stack(children: [half(true), half(false)]),
      ),
    );
  }

  Widget _again(BuildContext context) {
    final gone = _at(0, .28, Curves.easeInCubic) - _at(.52, .8);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Opacity(
        opacity: (1 - gone).clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(-34.0 * gone, 0),
          child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.skewX(.5 * gone),
              child: _text()),
        ),
      ),
      if (_lives > 1)
        Opacity(
          opacity: _at(.6, .8) * (1 - .4 * _at(.9, 1)),
          child: Text('attempt $_lives',
              style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: HiemalPalette.of(context).flurry)),
        ),
    ]);
  }

  String _scrambled() {
    const alias = 'Edamame';
    final t = _time.value;
    if (t == 0 || t == 1) return widget.name;
    final (from, to, part) = t < .5
        ? (widget.name, alias, t / .3)
        : (alias, widget.name, (t - .7) / .3);
    if (part >= 1) return to;
    if (part <= 0) return from;
    // Settles from the left, the rest keeps changing its mind.
    final random = Random((t * 40).floor());
    final length = lerpDouble(from.length, to.length, part)!.round();
    final settled = (length * part).floor();
    return [
      for (var i = 0; i < length; i++)
        i < settled && i < to.length
            ? to[i]
            : String.fromCharCode(97 + random.nextInt(26)),
    ].join();
  }

  Widget _flowers(BuildContext context) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        _text(),
        if (_time.value > 0)
          SizedBox(
            height: 46 * _at(0, .25, Curves.easeOut),
            width: double.infinity,
            child: CustomPaint(
                painter: _Meadow(_time.value, HiemalPalette.of(context))),
          ),
      ]);
}

class _Slant extends CustomClipper<Path> {
  const _Slant(this.top);

  final bool top;

  @override
  Path getClip(Size size) {
    // Generous, so the halves are not cropped as they slide.
    final left = size.height * .72, right = size.height * .3;
    return Path()
      ..moveTo(-40, top ? -40 : size.height + 40)
      ..lineTo(size.width + 40, top ? -40 : size.height + 40)
      ..lineTo(size.width + 40, right)
      ..lineTo(-40, left)
      ..close();
  }

  @override
  bool shouldReclip(_Slant old) => old.top != top;
}

class _Slash extends CustomPainter {
  const _Slash(this.drawn, this.left, this.color);

  final double drawn;
  final double left;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (drawn <= 0 || left <= 0) return;
    final from = Offset(-20, size.height * .72);
    final to = Offset(size.width + 20, size.height * .3);
    canvas.drawLine(
        from,
        Offset.lerp(from, to, drawn)!,
        Paint()
          ..color = color.withValues(alpha: left)
          ..strokeWidth = 2.5 * left + .5
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_Slash old) => old.drawn != drawn || old.left != left;
}

/// Small line flowers that come up one after another.
class _Meadow extends CustomPainter {
  const _Meadow(this.t, this.palette);

  final double t;
  final HiemalPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(4);
    final count = (size.width / 22).floor().clamp(6, 24);
    final pen = Paint()
      ..color = palette.glacier
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < count; i++) {
      final start = random.nextDouble() * .45;
      final grown = Curves.easeOutCubic
          .transform(((t - start) / .4).clamp(0.0, 1.0));
      final open = Curves.easeOutBack
          .transform(((t - start - .28) / .25).clamp(0.0, 1.0));
      final x = size.width * (i + .2 + .6 * random.nextDouble()) / count;
      final tall = 14 + 22 * random.nextDouble();
      final lean = (random.nextDouble() - .5) * 9;
      if (grown <= 0) continue;
      final foot = Offset(x, size.height);
      final head = foot + Offset(lean * grown, -tall * grown);
      canvas.drawPath(
          Path()
            ..moveTo(foot.dx, foot.dy)
            ..quadraticBezierTo(
                x, size.height - tall * .6 * grown, head.dx, head.dy),
          pen..color = palette.flurry);
      if (open <= 0) continue;
      pen.color = palette.glacier;
      for (var petal = 0; petal < 5; petal++) {
        final way = Offset.fromDirection(petal * 2 * pi / 5 - pi / 2);
        canvas.drawOval(
            Rect.fromCircle(center: head + way * 3.4 * open, radius: 2 * open),
            pen);
      }
    }
  }

  @override
  bool shouldRepaint(_Meadow old) => old.t != t || old.palette != palette;
}

import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/hanabi.dart';
import 'package:hiemal/widgets/hiemal/poster_flock.dart' show paintFlake;
import 'package:shared_preferences/shared_preferences.dart';

enum _Secret {
  cut(1300),
  vanish(12000),
  tilt(3200),
  again(6800),
  alias(2600),
  flowers(2600),
  line(3400),
  typed(2600),
  forty(46000),
  clones(2400),
  stretch(1700),
  small(2800),
  letter(2800),
  meter(3200),
  boom(4200),
  infinity(4200),
  forgotten(4600),
  hide(4200),
  tidy(2200),
  frozen(4600);

  const _Secret(this.milliseconds);

  final int milliseconds;
}

/// Whole names, in any order and with or without a comma, and what a few of
/// them say.
const _secrets = {
  'denji': (_Secret.cut, ''),
  'mai sakurajima': (_Secret.vanish, ''),
  'koyomi araragi': (_Secret.tilt, ''),
  'subaru natsuki': (_Secret.again, ''),
  'makoto edamura': (_Secret.alias, ''),
  'frieren': (_Secret.flowers, ''),
  'rem': (_Secret.forgotten, 'who?'),
  'emilia': (_Secret.frozen, ''),
  'saitama': (_Secret.line, 'ok.'),
  'thorfinn': (_Secret.line, 'i have no enemies.'),
  'thorfinn karlsefni': (_Secret.line, 'i have no enemies.'),
  'anya forger': (_Secret.line, 'waku waku'),
  'kaguya shinomiya': (_Secret.line, 'how cute.'),
  'spike spiegel': (_Secret.line, "you're gonna carry that weight."),
  'violet evergarden': (_Secret.typed, ''),
  'light yagami': (_Secret.forty, ''),
  'naruto uzumaki': (_Secret.clones, ''),
  'luffy monkey': (_Secret.stretch, ''),
  'luffy monkey d.': (_Secret.stretch, ''),
  'edward elric': (_Secret.small, "who's small?"),
  'l lawliet': (_Secret.letter, ''),
  'l': (_Secret.letter, ''),
  'rintarou okabe': (_Secret.meter, ''),
  'megumin': (_Secret.boom, "can't move."),
  'satoru gojou': (_Secret.infinity, ''),
  'satoru gojo': (_Secret.infinity, ''),
  'hitori gotou': (_Secret.hide, ''),
  'levi': (_Secret.tidy, ''),
  'levi ackerman': (_Secret.tidy, ''),
};

(_Secret, String)? _secretOf(String name) {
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
        key: ValueKey(name),
        secret: secret.$1,
        line: secret.$2,
        name: name,
        style: style);
  }
}

class _SecretName extends StatefulWidget {
  const _SecretName(
      {super.key,
      required this.secret,
      required this.line,
      required this.name,
      required this.style});

  final _Secret secret;
  final String line;
  final String name;
  final TextStyle style;

  @override
  State<_SecretName> createState() => _SecretNameState();
}

class _SecretNameState extends State<_SecretName>
    with SingleTickerProviderStateMixin {
  late final AnimationController _time = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.secret.milliseconds));

  // He remembers every one of them, so the count outlives the app.
  static const _livesKey = 'subaru_lives';
  int _lives = 1;
  Float32List? _snow;
  double _before = 0;

  @override
  void initState() {
    super.initState();
    // She starts to slip away as soon as you stop looking.
    if (widget.secret == _Secret.vanish) _time.forward();
    if (widget.secret == _Secret.again) {
      SharedPreferences.getInstance().then((prefs) {
        final lives = prefs.getInt(_livesKey) ?? 1;
        if (mounted && lives > _lives) setState(() => _lives = lives);
      });
    }
    _time.addListener(() {
      final now = _time.value;
      bool passed(double moment) => _before < moment && now >= moment;
      switch (widget.secret) {
        case _Secret.again when passed(.07) || passed(_wakes):
          HiemalHaptics.big();
        case _Secret.boom when passed(.3):
          HiemalHaptics.big();
        case _Secret.small when passed(.42):
          HiemalHaptics.change();
        default:
      }
      _before = now;
    });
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
    if (widget.secret == _Secret.again) {
      _lives++;
      SharedPreferences.getInstance()
          .then((prefs) => prefs.setInt(_livesKey, _lives));
      _snow == null ? _melt() : null;
    }
    _before = 0;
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
              _Secret.line => _saying(_text(), _at(.06, .16) - _at(.88, 1)),
              _Secret.typed => _typed(_at(0, .85, Curves.linear)),
              _Secret.forty => _forty(),
              _Secret.clones => _clones(),
              _Secret.stretch => _stretch(),
              _Secret.small => _small(),
              _Secret.letter => _letter(),
              _Secret.meter => _meter(context),
              _Secret.boom => _boom(context),
              _Secret.infinity => CustomPaint(
                  foregroundPainter:
                      _Infinity(_time.value, HiemalPalette.of(context).glacier),
                  child: _text()),
              _Secret.forgotten => _forgotten(),
              _Secret.hide => _hide(),
              _Secret.tidy => _tidy(),
              _Secret.frozen => CustomPaint(
                  foregroundPainter:
                      _Frost(_time.value, HiemalPalette.of(context).glacier),
                  child: Opacity(
                      opacity: 1 - .45 * (_at(.1, .4) - _at(.74, .8)),
                      child: _text())),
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

  // --- he dies, and it starts over ------------------------------------------

  static const _wakes = .8;

  /// Reads the name back as a cloud of small dots, to let them fall.
  Future<void> _melt() async {
    final painter = TextPainter(
      text: TextSpan(
          text: widget.name,
          style: DefaultTextStyle.of(context).style.merge(widget.style)),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: context.size?.width ?? double.infinity);
    final width = painter.width.ceil(), height = painter.height.ceil();
    final recorder = ui.PictureRecorder();
    painter.paint(Canvas(recorder), Offset.zero);
    painter.dispose();
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    final pixels = await image.toByteData();
    image.dispose();
    if (pixels == null || !mounted) return;
    final spots = <double>[
      for (var y = 0; y < height; y += _grain)
        for (var x = 0; x < width; x += _grain)
          if (pixels.getUint8((y * width + x) * 4 + 3) > 110) ...[
            x.toDouble(),
            y.toDouble(),
          ],
    ];
    _snow = Float32List.fromList(spots);
  }

  static const _grain = 2;

  Widget _again(BuildContext context) {
    final p = HiemalPalette.of(context);
    final t = _time.value, busy = t > 0 && t < 1;
    // Two beats of a heart that is about to stop.
    final beat = busy ? sin(_at(0, .04) * pi) + sin(_at(.05, .09) * pi) : 0.0;
    final snow = _snow;
    final falling = busy && t > .09 && t < _wakes;
    final rest = _lives > 1 ? (busy ? _at(.94, 1) : 1.0) : 0.0;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Transform.scale(
        scale: 1 + .05 * beat + .06 * sin(_at(_wakes, .88) * pi),
        child: CustomPaint(
          foregroundPainter:
              falling && snow != null ? _Snowfall(snow, t, p.glacier) : null,
          child: Opacity(
            opacity: !falling
                ? 1
                : snow != null
                    ? 0
                    : (1 - _at(.09, .4) + _at(.62, _wakes)).clamp(0.0, 1.0),
            child: _text(),
          ),
        ),
      ),
      // Room for the snow to land in, and for her.
      SizedBox(
        height: busy ? 74 * (_at(0, .09) - _at(_wakes, .95)) : 0,
        width: double.infinity,
        child: t > .44 && t < .66
            ? OverflowBox(
                maxHeight: 130,
                alignment: Alignment.bottomCenter,
                child: Stack(children: [
                  for (final (x, y, from, size) in const [
                    (-.75, .1, .45, 11.0),
                    (.7, -.35, .475, 12.0),
                    (-.35, -.7, .5, 13.0),
                    (.35, .3, .525, 15.0),
                    (0.0, -.2, .55, 24.0),
                  ])
                    Align(
                      alignment: Alignment(x, y),
                      child: Opacity(
                        opacity: (_at(from, from + .03) - _at(.61, .65))
                                .clamp(0.0, 1.0) *
                            size /
                            24,
                        child: Text('愛してる',
                            style: TextStyle(fontSize: size, color: p.glacier)),
                      ),
                    ),
                ]),
              )
            : null,
      ),
      if (rest > 0)
        Opacity(opacity: .7 * rest, child: _small14('attempt $_lives')),
    ]);
  }

  // --- everyone else --------------------------------------------------------

  Text _small14(String text) => Text(text,
      textAlign: TextAlign.center,
      style: TextStyle(
          fontFamily: 'Geist',
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: HiemalPalette.of(context).flurry));

  /// The name with a few words under it, [shown] 0..1.
  Widget _saying(Widget name, double shown, [String? words]) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        name,
        if (shown > 0)
          ClipRect(
            child: Align(
              heightFactor: shown.clamp(0.0, 1.0),
              child: Opacity(
                  opacity: shown.clamp(0.0, 1.0),
                  child: _small14(words ?? widget.line)),
            ),
          ),
      ]);

  /// Written letter by letter; the rest already takes its place.
  Widget _typed(double part) {
    if (_time.value == 0 || part >= 1) return _text();
    final cut = (widget.name.length * part).floor();
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: widget.name.substring(0, cut)),
        TextSpan(
            text: widget.name.substring(cut),
            style: const TextStyle(color: Colors.transparent)),
      ]),
      textAlign: TextAlign.center,
      style: widget.style,
    );
  }

  /// Written down, and then forty seconds.
  Widget _forty() {
    final now = _time.value * widget.secret.milliseconds / 1000;
    if (now == 0 || _time.value == 1) return _text();
    if (now < 2.5) return _typed(now / 2.5);
    final left = (42.5 - now).ceil();
    final gone =
        ((now - 42.5) / .5).clamp(0.0, 1.0) - ((now - 45) / 1).clamp(0.0, 1.0);
    return _saying(
        Opacity(opacity: (1 - gone).clamp(0.0, 1.0), child: _text()),
        left > 0 ? 1 : (1 - (now - 42.5) / .4).clamp(0.0, 1.0),
        '${max(0, left)}');
  }

  Widget _clones() {
    final out = _at(0, .22, Curves.easeOutBack) - _at(.72, .86);
    if (out == 0) return _text();
    return Stack(clipBehavior: Clip.none, children: [
      for (final (x, y, seen) in const [
        (12.0, -58.0, .2), (-12.0, 58.0, .2), //
        (-10.0, -30.0, .45), (10.0, 30.0, .45),
      ])
        Transform.translate(
            offset: Offset(x, y) * out,
            child:
                Opacity(opacity: (seen * out).clamp(0.0, 1.0), child: _text())),
      _text(),
    ]);
  }

  Widget _stretch() {
    final pull = _at(0, .35, Curves.easeOutCubic) *
        (1 - _at(.42, 1, const ElasticOutCurve(.28)));
    return Transform(
        alignment: Alignment.center,
        transform: Matrix4.diagonal3Values(1 + .36 * pull, 1 - .22 * pull, 1),
        child: _text());
  }

  Widget _small() {
    final angry = _at(.42, .48, Curves.easeOutBack) - _at(.84, 1);
    final size = 1 - .62 * (_at(0, .24) - _at(.42, .48)) + .22 * angry;
    return _saying(
        Transform.translate(
          offset: Offset(sin(_time.value * 330) * 2.4 * angry, 0),
          child: Transform.scale(scale: size, child: _text()),
        ),
        angry);
  }

  Widget _letter() {
    final alone = _at(0, .2) - _at(.8, 1);
    return Stack(alignment: Alignment.center, children: [
      Opacity(opacity: (1 - alone).clamp(0.0, 1.0), child: _text()),
      if (alone > 0)
        Opacity(
          opacity: alone.clamp(0.0, 1.0),
          child: Transform.scale(scale: .8 + .7 * alone, child: _text('L')),
        ),
    ]);
  }

  /// The number that means it worked.
  Widget _meter(BuildContext context) {
    final on = _at(0, .12) - _at(.86, 1);
    const line = '1.048596';
    final random = Random((_time.value * 60).floor());
    final settled = (line.length * _at(.15, .6, Curves.easeIn)).floor();
    return Stack(alignment: Alignment.center, children: [
      Opacity(opacity: (1 - on).clamp(0.0, 1.0), child: _text()),
      if (on > 0)
        Opacity(
          opacity: on.clamp(0.0, 1.0),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
                [
                  for (var i = 0; i < line.length; i++)
                    i == 1 || i < settled ? line[i] : '${random.nextInt(10)}',
                ].join(),
                style: TextStyle(
                    fontFamily: 'PressStart2P',
                    fontSize: 22,
                    height: 1.2,
                    color: HiemalPalette.of(context).glacier)),
          ),
        ),
    ]);
  }

  Widget _boom(BuildContext context) {
    final t = _time.value;
    final charge = _at(0, .28, Curves.easeIn) * (t < .3 ? 1 : 0);
    // Flat on her face, until someone carries her.
    final down = _at(.3, .42, Curves.easeOutBack) - _at(.86, 1);
    return _saying(
        CustomPaint(
          foregroundPainter: _Explosion(t, HiemalPalette.of(context).glacier),
          child: Transform.translate(
            offset: Offset(sin(t * 420) * 2.6 * charge, 5 * down),
            child: Transform.rotate(
              angle: .09 * down,
              child: Transform.scale(scale: 1 - .14 * charge, child: _text()),
            ),
          ),
        ),
        _at(.55, .62) - _at(.84, .92));
  }

  Widget _forgotten() {
    final gone = _at(0, .28) - _at(.78, 1);
    return Stack(alignment: Alignment.center, children: [
      Opacity(opacity: (1 - gone).clamp(0.0, 1.0), child: _text()),
      Opacity(
          opacity: (_at(.36, .44) - _at(.66, .74)).clamp(0.0, 1.0),
          child: _small14(widget.line)),
    ]);
  }

  /// Too many people. Slides away, peeks, comes back when it's quiet.
  Widget _hide() {
    final away = _at(0, .16, Curves.easeInCubic) - _at(.86, 1);
    final peek = _at(.42, .5) - _at(.62, .66);
    return ClipRect(
      child: FractionalTranslation(
        translation: Offset(0, 1.05 * away - .42 * peek),
        child: Transform.scale(
            scale: 1 - .22 * away,
            alignment: Alignment.topCenter,
            child: _text()),
      ),
    );
  }

  /// Somebody left it like this. Not for long.
  Widget _tidy() {
    if (_time.value == 0 || _time.value == 1) return _text();
    final letters = widget.name.characters.toList();
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final (i, letter) in letters.indexed)
          () {
            final random = Random(i * 7 + 3);
            final start = .32 + .5 * i / letters.length;
            final mess = _at(0, .14, Curves.easeOut) -
                _at(start, start + .07, Curves.easeOutBack);
            return Transform.translate(
              offset: Offset(0, (random.nextDouble() - .5) * 18 * mess),
              child: Transform.rotate(
                  angle: (random.nextDouble() - .5) * 1.5 * mess,
                  child: Text(letter, style: widget.style)),
            );
          }(),
      ]),
    );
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
    final length = ui.lerpDouble(from.length, to.length, part)!.round();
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
      final grown =
          Curves.easeOutCubic.transform(((t - start) / .4).clamp(0.0, 1.0));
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

/// The name as snow: it comes loose, falls, lies there, and is taken back up
/// again as if nothing happened.
class _Snowfall extends CustomPainter {
  _Snowfall(this.spots, this.t, this.color);

  final Float32List spots;
  final double t;
  final Color color;

  static const _back = .62;

  /// The one colour in the app that isn't a poster. He earned it.
  static const _blood = Color(0xFFD0142C);

  @override
  void paint(Canvas canvas, Size size) {
    double at(double from, double to) =>
        ((t - from) / (to - from)).clamp(0.0, 1.0);
    final random = Random(9);
    final ground = size.height + 60;
    final moved = Float32List(spots.length);
    for (var i = 0; i < spots.length; i += 2) {
      final x = spots[i], y = spots[i + 1];
      final late = random.nextDouble(), side = random.nextDouble() - .5;
      // The bottom of each letter goes first, like something bleeding.
      final start = .1 + .15 * late * late + .07 * (1 - y / size.height);
      final down = at(start, start + .13);
      final fall = down * down;
      final home = at(_back + .07 * late, _SecretNameState._wakes - .01);
      final rise = 1 - Curves.easeInOutCubic.transform(home);
      final pile = 7 * late * (.5 + .5 * sin(x * .11));
      moved[i] =
          x + (side * 26 * fall + sin(down * 9 + late * 6) * 3 * down) * rise;
      moved[i + 1] = y + (ground - pile - y) * fall * rise;
    }
    final buried = Curves.easeInOut.transform(at(.44, .52)) -
        Curves.easeInOut.transform(at(_back - .03, _back + .02));
    // It turns red as it comes loose, and is only his name again at the end.
    final bleeding = at(.09, .17) -
        at(_SecretNameState._wakes - .06, _SecretNameState._wakes);
    canvas.drawRawPoints(
        ui.PointMode.points,
        moved,
        Paint()
          ..color = Color.lerp(color, _blood, bleeding)!
              .withValues(alpha: 1 - .7 * buried)
          ..strokeWidth = _SecretNameState._grain.toDouble()
          ..isAntiAlias = false);
  }

  @override
  bool shouldRepaint(_Snowfall old) => old.t != t || old.spots != spots;
}

/// Everything slows down on its way here and never arrives.
class _Infinity extends CustomPainter {
  const _Infinity(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t == 0 || t == 1) return;
    final random = Random(6);
    final centre = size.center(Offset.zero);
    final near = Offset(size.width / 2 + 14, size.height / 2 + 14);
    final away = Curves.easeInCubic.transform(((t - .78) / .2).clamp(0.0, 1.0));
    final paint = Paint()..isAntiAlias = false;
    for (var i = 0; i < 90; i++) {
      final angle = random.nextDouble() * 2 * pi;
      final start = random.nextDouble() * .22;
      final stop = 1 + random.nextDouble() * .5;
      final came = 1 - exp(-max(0, t - start) * 9);
      final way = Offset(cos(angle) * near.dx, sin(angle) * near.dy);
      final far = stop + (1 - came) * 3.4 + away * 5;
      paint.color =
          color.withValues(alpha: (came * .85 * (1 - away)).clamp(0, 1));
      final spot = centre + way * far;
      canvas.drawRect(
          Rect.fromLTWH(
              (spot.dx / 3).round() * 3, (spot.dy / 3).round() * 3, 3, 3),
          paint);
    }
  }

  @override
  bool shouldRepaint(_Infinity old) => old.t != t;
}

/// Crystals that grow over the letters, hold, and then let go all at once.
class _Frost extends CustomPainter {
  const _Frost(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t == 0 || t == 1) return;
    final random = Random(11);
    final count = (size.width / 9).round().clamp(12, 40);
    for (var i = 0; i < count; i++) {
      final x = size.width * (i + random.nextDouble()) / count;
      final y = size.height * random.nextDouble();
      final start = .04 + .34 * random.nextDouble();
      final grown =
          Curves.easeOutCubic.transform(((t - start) / .22).clamp(0.0, 1.0));
      final drop = ((t - .74 - .05 * random.nextDouble()) / .2).clamp(0.0, 1.0);
      final reach = 5 + 9 * random.nextDouble();
      if (grown == 0 || drop == 1) continue;
      paintFlake(canvas, Offset(x, y + 70 * drop * drop), reach * grown,
          color.withValues(alpha: (1 - drop) * .95), 1.4);
    }
  }

  @override
  bool shouldRepaint(_Frost old) => old.t != t;
}

class _Explosion extends CustomPainter {
  const _Explosion(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (t < .28 || t > .8) return;
    final centre = size.center(Offset.zero);
    for (final (x, y, late, reach) in const [
      (0.0, 0.0, 0.0, 150.0),
      (-.2, -.6, .03, 95.0),
      (.24, -.4, .06, 105.0),
      (.05, .5, .09, 80.0),
    ]) {
      final at = centre + Offset(x * size.width, y * size.height);
      // Straight to the part where it opens.
      paintHanabi(canvas,
          from: at,
          at: at,
          t: .3 + (t - .29 - late) / .38 * .7,
          reach: reach,
          color: color,
          pixel: 4,
          turn: late * 9);
    }
  }

  @override
  bool shouldRepaint(_Explosion old) => old.t != t;
}

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/widgets/hiemal/character_name.dart';
import 'package:hiemal/widgets/hiemal/dither.dart';
import 'package:hiemal/widgets/hiemal/hanabi.dart';
import 'package:hiemal/widgets/hiemal/poster_flock.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The trailers: one shot each, and the posters never leave it. Everything on
/// screen is the app's own code, drawn one exact frame at a time. See
/// render-hanabi.ps1.
///
/// FILM_CUT: "long" for people who never heard of hiemal, "short" for one
/// breath, "new" for what 0.2.0 brings.
String _env(String name, [String or = '']) => Platform.environment[name] ?? or;

final posters = _env('FILM_POSTERS');
final out = _env('FILM_OUT');
final fps = int.parse(_env('FILM_FPS', '60'));
final tall = _env('FILM_TALL') == '1';
final scale = double.parse(_env('FILM_RATIO', '2'));

/// Only one frame of every so many, for a quick look.
final every = int.parse(_env('FILM_EVERY', '1'));

final size = tall ? const Size(540, 960) : const Size(960, 540);
final w = size.width, h = size.height;

const _cast = 110;
const _white = Color(0xFFF5F5F5);

double _part(double t, double from, double to, [Curve curve = Curves.linear]) =>
    curve.transform(((t - from) / (to - from)).clamp(0.0, 1.0));

// --- the script -------------------------------------------------------------

enum Kind {
  rush,
  lost,
  name,
  phone,
  accounts,
  number,
  crystal,
  grid,
  reel,
  secret,
  fresh,
  night
}

/// Everything is cut on the music: 152 beats a minute, four to a bar.
const bar = 4 * 60 / 152;

class Scene {
  Scene(this.kind, double bars, [this.words = '', this.screens = const []])
      : length = bars * bar;

  final Kind kind;
  final double length;
  final String words;

  /// Which screenshots, by their place in FILM_SCREENS.
  final List<int> screens;
  late final double start;
  double get end => start + length;

  /// Phones take turns, right and left.
  late final bool left;
}

const _home = 0, _detail = 1, _list = 2, _calendar = 3, _widgets = 4;

final script = () {
  final scenes = switch (_env('FILM_CUT', 'new')) {
    'long' => [
        Scene(Kind.rush, 2, 'you watch a lot of anime.'),
        Scene(Kind.lost, 2, 'which episode\nwas it again?'),
        // The drop.
        Scene(Kind.name, 2, 'it remembers.'),
        Scene(Kind.phone, 2, 'one tap,\nnext episode.', const [_list]),
        Scene(Kind.phone, 2, 'know when\nit\'s on.', const [_calendar]),
        Scene(Kind.phone, 2, 'know if it\'s\nworth it.', const [_detail]),
        Scene(Kind.phone, 2, 'find the\nnext one.', const [_home]),
        Scene(Kind.accounts, 2),
        Scene(Kind.phone, 2, 'even on your\nhome screen.', const [_widgets]),
        Scene(Kind.fresh, 2, 'new in 0.2.0'),
        Scene(Kind.number, 2, 'anime in 2026.'),
        Scene(Kind.crystal, 2, 'your year,\nto share.'),
        Scene(Kind.grid, 2, 'your top 9,\nto post.'),
        Scene(Kind.reel, 2, "can't pick one? spin."),
        Scene(Kind.secret, 2, 'tap a character. some react.'),
        Scene(Kind.night, 6, 'free, no ads. for android.'),
      ],
    'short' => [
        Scene(Kind.rush, 1, 'everything you watch.'),
        Scene(Kind.phone, 1.5, 'in one\nlist.', const [_list]),
        Scene(Kind.phone, 1.5, 'and when\nit\'s on.', const [_calendar]),
        Scene(Kind.grid, 1, 'your top 9,\nto post.'),
        Scene(Kind.night, 3, 'free, no ads. for android.'),
      ],
    _ => [
        Scene(Kind.rush, 2, 'you watched all this.'),
        Scene(Kind.number, 2, 'anime in 2026.'),
        Scene(Kind.crystal, 2, 'your year,\nto share.'),
        Scene(Kind.grid, 2, 'your top 9,\nto post.'),
        Scene(Kind.reel, 2, "can't pick one? spin."),
        Scene(Kind.phone, 2, 'and it still\nkeeps your list.',
            const [_home, _detail]),
        Scene(Kind.secret, 2, 'tap a character. some react.'),
        Scene(Kind.night, 5, '0.2.0 for android. free, no ads.'),
      ],
  };
  var at = 0.0, left = false;
  for (final scene in scenes) {
    scene.start = at;
    at += scene.length;
    scene.left = left;
    if (scene.kind == Kind.phone) left = !left;
  }
  return scenes;
}();

final end = script.last.end;
final quick = _env('FILM_CUT') == 'short';

Scene _now(double t) => script.lastWhere((scene) => t >= scene.start);

/// Seconds into the scene that is on, for the formations.
double _since(double t) => t - _now(t).start;

// --- formations -------------------------------------------------------------

double _chance(int seed) => PosterFlock.chance(seed);

Pose _rush(int i, double time) {
  final way =
      (_chance(i * 3) + time * (quick ? .34 : .2 + .05 * _chance(i))) % 1;
  final angle = i * 2.39996 + time * .12;
  final far = (tall ? 150 : 210) + 420 * _chance(i * 9);
  return Pose(cos(angle) * far * (tall ? .8 : 1.25), sin(angle) * far,
      z: -3400 + 4150 * way,
      width: 92,
      turn: sin(angle) * .3,
      flip: -cos(angle) * .7,
      light: _part(way, .05, .6),
      alpha: _part(way, 0, .1) * (1 - _part(way, .96, 1)));
}

Pose _snow(int i, double time) {
  final deep = _chance(i * 17);
  final fall = (_chance(i * 19) + time * (.016 + .02 * (1 - deep))) % 1;
  return Pose((_chance(i * 23) - .5) * w * 2.5 + sin(time * .5 + i) * 14,
      (fall - .5) * h * 2.6,
      z: -420 - 900 * deep,
      width: 74,
      turn: sin(time * .3 + i) * .4,
      flip: time * .4 * (_chance(i * 29) - .5) + i,
      light: .3 * (1 - deep * .6));
}

/// One of them, and nobody knows how far it got.
Pose _lost(int i, double time) {
  if (i != 0) return _snow(i, time);
  return Pose(tall ? 0 : -150, tall ? -150 : 0,
      z: 40,
      width: tall ? 230 : 210,
      flip: .22 * sin(time * 1.1),
      turn: .03 * sin(time * .8));
}

/// All around the phone, behind it and in front of it.
Pose _around(int i, double time) {
  const ring = 30;
  if (i >= ring) return _snow(i, time);
  final x = _phoneAt(_now(time)).dx;
  final angle = i * 2.39996 + time * .75;
  final wide = tall ? 235.0 : 250.0;
  final lift = ((i / ring + time * .02) % 1 - .5) * h * 1.15;
  final near = (cos(angle) + 1) / 2;
  return Pose(x + sin(angle) * wide, lift,
      z: cos(angle) * wide * .9,
      width: 56,
      flip: sin(angle) * 1.1,
      turn: .12 * sin(angle * 2),
      light: .35 + .65 * near,
      // In front, only past its edges: the screen has to be readable.
      alpha: (1 - _part(lift.abs(), h * .45, h * .57)) *
          (1 -
              _part(cos(angle), 0, .3) *
                  (1 - _part(sin(angle).abs(), .52, .72))));
}

Offset _phoneAt(Scene scene) => tall
    ? const Offset(0, -95)
    : Offset(scene.screens.length > 1 ? 215 : (scene.left ? -215 : 215), 0);

final _cells = () {
  const digits = [1, 2, 8];
  const columns = 17;
  final cell = tall ? (w - 60) / columns : h * .58 / 7 / 1.5;
  return (
    cell,
    [
      for (final (d, digit) in digits.indexed)
        for (var row = 0; row < 7; row++)
          for (var column = 0; column < 5; column++)
            if (pixelDigits[digit][row][column] == '1')
              Offset((d * 6 + column - (columns - 1) / 2) * cell,
                  (row - 3) * cell * 1.5 - h * .07),
    ]
  );
}();

Pose _number(int i, double time) {
  final (cell, spots) = _cells;
  if (i >= spots.length) return _snow(i, time);
  final at = spots[i];
  final wave = sin(time * 1.8 - at.dx * .02 + at.dy * .01);
  return Pose(at.dx, at.dy,
      z: 26 * wave, width: cell - 3, flip: .3 * wave, lean: .1 * wave);
}

final _middle = tall ? const Offset(0, -110) : const Offset(-205, 0);
final _spots = posterCrystal(reach: tall ? 245 : 232, seed: 3);

Pose _crystal(int i, double time) {
  if (i >= _spots.length) return _snow(i, time);
  final spot = _spots[i];
  final turn = _since(time) * .16;
  final x = spot.x * cos(turn) - spot.y * sin(turn);
  final y = spot.x * sin(turn) + spot.y * cos(turn);
  final wave = sin(time * 1.6 - sqrt(x * x + y * y) * .02);
  return Pose(x + _middle.dx, y + _middle.dy,
      z: spot.z + 16 * wave,
      width: spot.width,
      turn: i == 0 ? 0 : spot.turn + turn);
}

final _cell = tall ? 128.0 : 100.0;
final _gridAt = tall ? const Offset(0, -90) : const Offset(215, 0);

/// How far cell [i] of the 3x3 has turned over, 0..1.
double _turned(int i, double time) => _part(
    _since(time), bar + i * .05, bar + .55 + i * .05, HiemalMotion.inOut);

Pose _grid(int i, double time) {
  if (i >= 9) return _snow(i, time);
  return Pose(_gridAt.dx + (i % 3 - 1) * (_cell + 5),
      _gridAt.dy + (i ~/ 3 - 1) * (_cell * 1.5 + 5),
      z: 20 + 60 * sin(_turned(i, time) * pi),
      width: _cell,
      flip: 2 * pi * _turned(i, time));
}

const _strip = 21;
const _spin = Cubic(.16, .7, .1, 1);

Pose _reel(int i, double time) {
  if (i >= _strip) return _snow(i, time);
  final since = _since(time);
  var off = (i - 37 * _part(since, .3, bar * 1.45, _spin)) % _strip;
  if (off > _strip / 2) off -= _strip;
  final wide = tall ? 190.0 : 158.0;
  final near = (1 - off.abs()).clamp(0.0, 1.0);
  final won = _part(since, bar * 1.42, bar * 1.6, Curves.easeOutBack);
  return Pose(off * wide * 1.02, tall ? -90 : -34,
      z: near * (30 + 70 * won) - off.abs() * 34,
      width: wide,
      flip: -(off.clamp(-1.6, 1.6)) * .42,
      light: 1 - .5 * _part(off.abs(), 0, 1.6) - .25 * won * (1 - near),
      alpha: 1 - _part(off.abs(), 7, 9));
}

(Formation, double Function(int)?) _places(Scene scene) =>
    switch (scene.kind) {
      Kind.rush => (_rush, null),
      Kind.lost => (_lost, null),
      Kind.phone => (_around, null),
      Kind.number => (_number, (i) => (i / 70).clamp(0.0, 1.0)),
      Kind.crystal => (_crystal, null),
      Kind.grid => (_grid, (i) => i < 9 ? i / 14 : 0),
      Kind.reel => (_reel, null),
      Kind.secret => (_hero, null),
      _ => (_snow, null),
    };

/// The show he is from, dimmed, behind his name.
Pose _hero(int i, double time) => i != 0
    ? _snow(i, time)
    : Pose(0, tall ? -40 : -10,
        z: -60,
        width: tall ? 330 : 300,
        flip: .12 * sin(time * 1.2),
        light: .42);

DitherRoom _room(Kind kind) => switch (kind) {
      Kind.crystal => DitherRoom.halo,
      Kind.reel || Kind.lost => DitherRoom.spotlight,
      _ => DitherRoom.night,
    };

// --- the picture ------------------------------------------------------------

class _Film extends CustomPainter {
  _Film(this.flock, this.images, this.files, this.screens)
      : super(repaint: flock);

  final PosterFlock flock;
  final PosterImages images;
  final List<String> files;
  final List<ui.Image> screens;

  String _file(int i, double t) {
    // The 3x3 deals nine others while the cards are turned away.
    if (i == 0 && _now(t).kind == Kind.secret) {
      return files.firstWhere((file) => file.endsWith('/44511.jpg'),
          orElse: () => files.first);
    }
    final dealt = i < 9 && _now(t).kind == Kind.grid && _turned(i, t) > .5;
    return files[(dealt ? i + 60 : i) % files.length];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = flock.time, scene = _now(t), since = _since(t);
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.black);
    _dots(canvas, size, t);
    void burst(Offset at, double late, double reach, double pixel, double turn,
            [double life = 1.5]) =>
        paintHanabi(canvas,
            from: at,
            at: at,
            t: .3 + (since - late) / life * .7,
            reach: reach,
            color: _white,
            pixel: pixel,
            turn: turn);
    const frozen = 1.35;
    switch (scene.kind) {
      case Kind.crystal:
        burst(size.center(_middle), frozen, 300, 5, .52);
        burst(size.center(_middle), frozen + .25, 400, 5, 0);
      case Kind.reel:
        burst(size.center(Offset(-.28 * w, -.24 * h)), bar * 1.45, 130, 4, .2, 1.1);
        burst(size.center(Offset(.3 * w, -.2 * h)), bar * 1.5, 130, 4, .4, 1.1);
      case Kind.name || Kind.fresh:
        burst(size.center(Offset.zero), 0, 330, 5, .2, 1.8);
        burst(size.center(Offset(-.3 * w, -.22 * h)), bar / 2, 170, 4, .5);
        burst(size.center(Offset(.32 * w, -.16 * h)), bar * .75, 190, 4, .1);
      case Kind.night:
        _fireworks(canvas, size, since);
      default:
    }
    paintPosters(canvas, size,
        poses: flock.poses(),
        image: (i) => images[_file(i, t)],
        tilt: Offset(sin(t * .55) * .14, cos(t * .43) * .1),
        between: scene.kind == Kind.phone
            ? (canvas) => _phones(canvas, size, scene, t)
            : null);
    // The last phone finishes leaving over the next scene.
    final before = script.indexOf(scene) - 1;
    if (before >= 0 && script[before].kind == Kind.phone && since < .4) {
      _phones(canvas, size, script[before], t);
    }
  }

  void _dots(Canvas canvas, Size size, double t) {
    final time = (t * 12).floor() / 12;
    final scene = _now(t);
    final index = script.indexOf(scene);
    final room = _room(scene.kind);
    final last = index == 0 ? room : _room(script[index - 1].kind);
    final dawn = _part(t, .1, quick ? .6 : 1.4) *
        (1 - _part(t, end - .7, end - .1));
    // The room changes dot by dot, too.
    final mix = _part(t, scene.start, scene.start + .7);
    // The light stands behind whatever it is for.
    double x(double x) => scene.kind == Kind.crystal
        ? x - _middle.dx / w
        : scene.kind == Kind.lost && !tall
            ? x + 150 / w
            : x;
    paintDither(canvas, size,
        color: const Color(0xFF4A4A4A),
        light: (at, y) =>
            dawn *
            (last == room
                ? room.at(x(at), y, time)
                : last.at(x(at), y, time) * (1 - mix) +
                    room.at(x(at), y, time) * mix));
  }

  void _phones(Canvas canvas, Size size, Scene scene, double t) {
    final since = t - scene.start;
    final leave =
        _part(since, scene.length - .4, scene.length + .3, Curves.easeInCubic);
    final pair = scene.screens.length > 1;
    for (final (i, index) in scene.screens.indexed.toList().reversed) {
      final screen = screens[index % screens.length];
      final come = _part(since, .1 + i * .22, (quick ? 1 : 1.35) + i * .22,
          HiemalMotion.enter);
      final wide = tall ? (pair ? 236.0 : 262.0) : (pair ? 214.0 : 226.0);
      final high = wide * screen.height / screen.width;
      final base = _phoneAt(scene);
      final x = pair ? base.dx + (i == 0 ? -86 : 104) : base.dx;
      final y = base.dy + (pair ? (i == 0 ? 40 : -20) : 0);
      final side = scene.left ? -1 : 1;
      final matrix = Matrix4.identity()
        ..translateByDouble(size.width / 2, size.height / 2, 0, 1)
        ..multiply(Matrix4.identity()..setEntry(3, 2, -1 / 900))
        ..translateByDouble(x, y + (1 - come) * h * .95 - leave * h * 1.15,
            i == 0 ? 30 : -90, 1)
        ..rotateY(side * (-.4 + .2 * _part(since, 0, scene.length)) +
            (1 - come) * 1.7 * side)
        ..rotateX(.08)
        ..rotateZ(.035 * side);
      final box =
          Rect.fromCenter(center: Offset.zero, width: wide, height: high);
      final shape = RRect.fromRectAndRadius(box, const Radius.circular(26));
      canvas
        ..save()
        ..transform(matrix.storage)
        ..drawRRect(shape.inflate(5), Paint()..color = const Color(0xFF050505))
        ..drawRRect(
            shape.inflate(5),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6
              ..color = const Color(0xFF7A7A7A))
        ..clipRRect(shape)
        ..drawImageRect(
            screen,
            Offset.zero &
                Size(screen.width.toDouble(), screen.height.toDouble()),
            box,
            Paint()..filterQuality = FilterQuality.high)
        ..restore();
    }
  }

  void _fireworks(Canvas canvas, Size size, double since) {
    final random = Random(27);
    for (var i = 0; i < script.last.length / .18 - 4; i++) {
      final start = -.5 + i * .18 + random.nextDouble() * .15;
      final x = w * (.05 + .9 * random.nextDouble());
      final y = h * (.08 + (tall ? .3 : .42) * random.nextDouble());
      paintHanabi(canvas,
          from: Offset(x + (random.nextDouble() - .5) * 80, h),
          at: Offset(x, y),
          t: (since - start) / 2,
          reach: 80 + 130 * random.nextDouble(),
          color: _white.withValues(alpha: i.isEven ? 1 : .6),
          pixel: 4,
          turn: random.nextDouble());
    }
  }

  @override
  bool shouldRepaint(_Film old) => true;
}

/// Words that rise, stay and leave.
Widget _words(double t, double from, double to, Widget child,
    {required Alignment at, double wide = 420}) {
  if (t < from || t > to) return const SizedBox();
  final come = _part(t, from, from + .6, HiemalMotion.enter);
  final go = _part(t, to - .3, to, Curves.easeIn);
  final blur = 9 * (1 - come) + 7 * go;
  return Align(
    alignment: at,
    child: Opacity(
      opacity: (come * (1 - go)).clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, 26 * (1 - come) - 14 * go),
        child: ImageFiltered(
          enabled: blur > .1,
          imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: SizedBox(width: tall ? w - 60 : wide, child: child),
        ),
      ),
    ),
  );
}

Widget _title(String text, {double big = 58, bool centre = false}) =>
    Text(text,
        textAlign: tall || centre ? TextAlign.center : TextAlign.left,
        style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: big,
            height: 1.04,
            letterSpacing: -big * .04,
            fontWeight: FontWeight.w700,
            color: _white));

Widget _small(String text) => Text(text,
    textAlign: TextAlign.center,
    style: const TextStyle(
        fontFamily: 'Geist',
        fontSize: 19,
        fontWeight: FontWeight.w500,
        color: Color(0xFF9A9A9A)));

/// The number nobody is sure about.
String _guess(double since) {
  const guesses = [7, 8, 6, 9, 7, 11, 5, 8, 12, 7];
  final at = (_part(since, .5, bar * 1.5, Curves.easeOut) * guesses.length).floor();
  return at >= guesses.length ? 'ep ?' : 'ep ${guesses[at]}';
}

List<Widget> _said(Scene scene, double t) {
  final from = scene.start, to = scene.end + .05;
  const late = bar / 4;
  final low = Alignment(0, tall ? .66 : .84);
  final aside = tall
      ? const Alignment(0, .84)
      : scene.left
          ? const Alignment(.72, 0)
          : const Alignment(-.72, 0);
  return switch (scene.kind) {
    Kind.rush => [
        _words(
            t,
            from + (quick ? .15 : .5),
            to,
            _title(
                tall
                    ? scene.words.replaceFirst(
                        RegExp(r' (?=all this|a lot|you watch)'), '\n')
                    : scene.words,
                centre: true),
            at: Alignment.center,
            wide: 900),
      ],
    Kind.lost => [
        _words(
            t,
            from + .35,
            to,
            Text(_guess(t - from),
                textAlign: tall ? TextAlign.center : TextAlign.left,
                style: const TextStyle(
                    fontFamily: 'PressStart2P',
                    fontSize: 54,
                    height: 1.1,
                    color: _white)),
            at: tall ? const Alignment(0, .38) : const Alignment(.62, -.3),
            wide: 360),
        _words(t, from + bar / 2, to, _title(scene.words, big: 44),
            at: tall ? const Alignment(0, .68) : const Alignment(.62, .28),
            wide: 360),
      ],
    Kind.name => [
        _words(t, from - .12, to, _title('hiemal', big: tall ? 128 : 150, centre: true),
            at: const Alignment(0, -.12), wide: 900),
        _words(t, from + bar / 2, to, _title(scene.words, big: 38, centre: true),
            at: Alignment(0, tall ? .14 : .42), wide: 900),
      ],
    Kind.phone => [
        _words(t, from + late, to, _title(scene.words, big: 56),
            at: aside, wide: 400),
      ],
    Kind.accounts => [
        for (final (i, line)
            in const ['MyAnimeList.', 'AniList.', 'or no account at all.'].indexed)
          _words(
              t,
              from + i * bar / 2,
              to,
              _title(line,
                  big: i == 2 ? (tall ? 40 : 46) : (tall ? 62 : 70),
                  centre: true),
              at: Alignment(0, (tall ? .2 : .42) * (i - 1)),
              wide: 900),
      ],
    Kind.number => [
        _words(t, from + bar / 2, to, _title(scene.words, big: 50, centre: true),
            at: low, wide: 900),
      ],
    Kind.crystal => [
        _words(t, from + bar * .75, to, _title(scene.words, big: 66),
            at: tall ? const Alignment(0, .56) : const Alignment(.82, 0),
            wide: 330),
      ],
    Kind.grid => [
        _words(t, from + bar / 4, to, _title(scene.words),
            at: tall ? const Alignment(0, .68) : const Alignment(-.72, 0)),
      ],
    Kind.reel => [
        _words(t, from + bar / 4, to, _title(scene.words, big: 46, centre: true),
            at: low, wide: 900),
      ],
    Kind.secret => [
        Align(
          alignment: const Alignment(0, -.08),
          child: Opacity(
            opacity: _part(t, from + .1, from + .35) *
                (1 - _part(t, scene.end - .3, scene.end)),
            child: Transform.scale(
              scale: 3.6,
              child: const CharacterName('Denji',
                  style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 36,
                      letterSpacing: -1.4,
                      fontWeight: FontWeight.w700,
                      color: _white)),
            ),
          ),
        ),
        _words(t, from + bar / 4, scene.end,
            _title(scene.words, big: 34, centre: true),
            at: const Alignment(0, .5), wide: 900),
      ],
    Kind.fresh => [
        _words(t, from - .12, to,
            _title(scene.words, big: tall ? 74 : 92, centre: true),
            at: const Alignment(0, -.16), wide: 900),
        Align(
          alignment: Alignment(0, tall ? .12 : .34),
          child: Opacity(
            opacity: _part(t, from + bar / 4, from + bar / 2) *
                (1 - _part(t, to - .35, to - .05)),
            child: const HanabiBadge(size: 62),
          ),
        ),
      ],
    Kind.night => () {
        const up = 0.0, step = bar;
        if (t < from + up) return const <Widget>[];
        return [
          Opacity(
            opacity: _part(t, from + up, from + up + .7) *
                (1 - _part(t, end - .7, end - .1)),
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              _title('hiemal', big: tall ? 124 : 128, centre: true),
              const SizedBox(height: 14),
              HanabiBadge(size: tall ? 70 : 72),
              const SizedBox(height: 10),
              Opacity(
                  opacity: _part(t, from + up + step, from + up + step + .5),
                  child: _small(scene.words)),
              const SizedBox(height: 4),
              Opacity(
                  opacity:
                      _part(t, from + up + step + .3, from + up + step + .8),
                  child: _small('hiemal.vercel.app')),
            ]),
          ),
          Align(
            alignment: Alignment(0, tall ? .93 : .95),
            child: Opacity(
              opacity: .75 *
                  _part(t, from + bar * 1.5, from + bar * 2) *
                  (1 - _part(t, end - .7, end - .1)),
              child: const Text('music: prod. kuriously',
                  style: TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF9A9A9A))),
            ),
          ),
        ];
      }(),
  };
}

void main() {
  testWidgets('the trailer', (tester) async {
    late List<ui.Image> screens;
    await tester.runAsync(() async {
      for (final (family, file) in const [
        ('Geist', 'assets/fonts/Geist-Variable.ttf'),
        ('Poppins', 'assets/fonts/Poppins-Bold.ttf'),
        ('PressStart2P', 'assets/fonts/PressStart2P-Regular.ttf'),
      ]) {
        await (FontLoader(family)..addFont(rootBundle.load(file))).load();
      }
      screens = [
        for (final name in _env('FILM_SCREENS').split(';'))
          (await (await ui.instantiateImageCodec(File(name).readAsBytesSync()))
                  .getNextFrame())
              .image,
      ];
    });
    SharedPreferences.setMockInitialValues({});
    user = User.fromJson({});
    PosterImages.open = (url) => FileImage(File(url));
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final files = [
      for (final it
          in jsonDecode(File('$posters/list.json').readAsStringSync()) as List)
        it['file'] as String,
    ];
    final images = PosterImages();
    await tester.runAsync(() async {
      for (final file in files) {
        images.load(file, width: 420);
      }
      while (images.ready < files.length) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });

    final flock = PosterFlock(_cast, flight: quick ? 1.1 : 1.5);
    final film = _Film(flock, images, files, screens);
    final time = ValueNotifier(0.0);
    final screen = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: screen,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData.dark(),
        home: Material(
          color: Colors.black,
          child: ValueListenableBuilder(
            valueListenable: time,
            builder: (context, t, _) => Stack(fit: StackFit.expand, children: [
              CustomPaint(painter: film),
              ..._said(_now(t), t),
            ]),
          ),
        ),
      ),
    ));

    Scene? on;
    var cut = false;
    for (var frame = 0; frame < end * fps; frame++) {
      final t = frame / fps;
      // The flock keeps its own clock; the scene follows it exactly.
      final scene = _now(t);
      if (scene != on) {
        final (to, wait) = _places(scene);
        flock.fly(to, wait: wait, now: on == null);
        on = scene;
      }
      if (!cut && scene.kind == Kind.secret && t >= scene.start + bar - .3) {
        cut = true;
        tester
            .widgetList<GestureDetector>(find.byType(GestureDetector))
            .first
            .onTap!();
      }
      if (frame > 0) flock.tick(1 / fps, held: false);
      time.value = t;
      await tester.pump(Duration(microseconds: 1000000 ~/ fps));
      if (frame % every != 0) continue;
      await tester.runAsync(() async {
        final box = screen.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final image = await box.toImage(pixelRatio: scale);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        File('$out/${'${frame ~/ every}'.padLeft(5, '0')}.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(hours: 2)), skip: out.isEmpty);
}

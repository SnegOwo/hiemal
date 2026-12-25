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

/// The trailer: one shot, and the posters never leave it. Everything on screen
/// is the app's own code, drawn one exact frame at a time. See render.ps1.
String _env(String name, [String or = '']) => Platform.environment[name] ?? or;

final posters = _env('FILM_POSTERS');
final out = _env('FILM_OUT');
final fps = int.parse(_env('FILM_FPS', '60'));
final tall = _env('FILM_TALL') == '1';
final scale = double.parse(_env('FILM_RATIO', '2'));

/// Only this frame of every so many, for a quick look.
final every = int.parse(_env('FILM_EVERY', '1'));

final size = tall ? const Size(540, 960) : const Size(960, 540);
final w = size.width, h = size.height;

const _cast = 110;
const _white = Color(0xFFF5F5F5);

double _part(double t, double from, double to, [Curve curve = Curves.linear]) =>
    curve.transform(((t - from) / (to - from)).clamp(0.0, 1.0));

/// Where the scenes start.
const rush = 0.0, number = 2.6, crystal = 5.6, grid = 9.4, reel = 12.8;
const phones = 16.6, secret = 20.0, night = 22.4, end = 28.0;

// --- formations -------------------------------------------------------------

double _chance(int seed) => PosterFlock.chance(seed);

Pose _rush(int i, double time) {
  final way = (_chance(i * 3) + time * (.2 + .05 * _chance(i))) % 1;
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
  final turn = (time - crystal) * .16;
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

/// When cell [i] of the 3x3 turns over, and how far it is, 0..1.
double _turned(int i, double time) => _part(
    time, grid + 1.75 + i * .07, grid + 2.4 + i * .07, HiemalMotion.inOut);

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
double _reelAt(double time) => 37 * _part(time, reel + .5, reel + 3, _spin);

Pose _reel(int i, double time) {
  if (i >= _strip) return _snow(i, time);
  var off = (i - _reelAt(time)) % _strip;
  if (off > _strip / 2) off -= _strip;
  final wide = tall ? 190.0 : 158.0;
  final near = (1 - off.abs()).clamp(0.0, 1.0);
  final won = _part(time, reel + 2.9, reel + 3.2, Curves.easeOutBack);
  return Pose(off * wide * 1.02, tall ? -90 : -34,
      z: near * (30 + 70 * won) - off.abs() * 34,
      width: wide,
      flip: -(off.clamp(-1.6, 1.6)) * .42,
      light: 1 - .5 * _part(off.abs(), 0, 1.6) - .25 * won * (1 - near),
      alpha: 1 - _part(off.abs(), 7, 9));
}

Pose _gone(int i, double time) => _snow(i, time);

final _scenes = <(double, Formation, double Function(int)?)>[
  (rush, _rush, null),
  (number, _number, (i) => (i / 70).clamp(0.0, 1.0)),
  (crystal, _crystal, null),
  (grid, _grid, (i) => i < 9 ? i / 14 : 0),
  (reel, _reel, null),
  (phones, _gone, null),
];

DitherRoom _room(double t) => t >= crystal && t < grid
    ? DitherRoom.halo
    : t >= reel && t < phones
        ? DitherRoom.spotlight
        : DitherRoom.night;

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
    final dealt = i < 9 && t >= grid && _turned(i, t) > .5;
    return files[(dealt ? i + 60 : i) % files.length];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = flock.time;
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.black);
    _dots(canvas, size, t);
    if (t >= crystal && t < grid) {
      final at = size.center(_middle);
      for (final (late, reach, turn) in const [
        (1.75, 300.0, .52),
        (2.0, 400.0, 0.0),
      ]) {
        paintHanabi(canvas,
            from: at,
            at: at,
            t: .3 + (t - crystal - late) / 1.5 * .7,
            reach: reach,
            color: _white,
            pixel: 5,
            turn: turn);
      }
    }
    if (t >= reel + 2.9 && t < night) {
      for (final (x, y, late) in const [(-.28, -.24, 0.0), (.3, -.2, .15)]) {
        final at = size.center(Offset(x * w, y * h));
        paintHanabi(canvas,
            from: at,
            at: at,
            t: .3 + (t - reel - 2.95 - late) / 1.3 * .7,
            reach: 130,
            color: _white,
            pixel: 4,
            turn: x);
      }
    }
    if (t >= night) _fireworks(canvas, size, t);
    paintPosters(canvas, size,
        poses: flock.poses(),
        image: (i) => images[_file(i, t)],
        tilt: Offset(sin(t * .55) * .14, cos(t * .43) * .1));
    if (t >= phones && t < secret + .4) _phones(canvas, size, t);
  }

  void _dots(Canvas canvas, Size size, double t) {
    final time = (t * 12).floor() / 12;
    final room = _room(t);
    final dawn = _part(t, .1, 1.4) * (1 - _part(t, end - .7, end - .1));
    // The room changes dot by dot, too.
    final since = _scenes.map((s) => s.$1).where((at) => at <= t).last;
    final before = since == 0 ? room : _room(since - .01);
    final mix = _part(t, since, since + .7);
    paintDither(canvas, size,
        color: const Color(0xFF4A4A4A),
        light: (x, y) =>
            dawn *
            (before == room
                ? room.at(_x(x), y, time)
                : before.at(_x(x), y, time) * (1 - mix) +
                    room.at(_x(x), y, time) * mix));
  }

  /// The halo sits behind the crystal, wherever that is.
  double _x(double x) =>
      flock.time >= crystal && flock.time < grid ? x - _middle.dx / w : x;

  void _phones(Canvas canvas, Size size, double t) {
    final leave = _part(t, secret - .45, secret + .3, Curves.easeInCubic);
    for (final (i, screen) in screens.indexed.toList().reversed) {
      final come = _part(t, phones + .15 + i * .22, phones + 1.5 + i * .22,
          HiemalMotion.enter);
      final wide = tall ? 236.0 : 214.0;
      final high = wide * screen.height / screen.width;
      final x = tall ? (i == 0 ? -84.0 : 104.0) : (i == 0 ? 130.0 : 330.0);
      final y = tall ? (i == 0 ? -40.0 : -110.0) : (i == 0 ? 46.0 : 90.0);
      final matrix = Matrix4.identity()
        ..translateByDouble(size.width / 2, size.height / 2, 0, 1)
        ..multiply(Matrix4.identity()..setEntry(3, 2, -1 / 900))
        ..translateByDouble(
            x, y + (1 - come) * h * .95 - leave * h * 1.1, i == 0 ? 60 : -60, 1)
        ..rotateY((i == 0 ? -.42 : -.5) + .16 * sin(t * .8) + (1 - come) * 1.6)
        ..rotateX(.1)
        ..rotateZ(.05);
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
              ..color = const Color(0xFF6A6A6A))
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

  void _fireworks(Canvas canvas, Size size, double t) {
    final random = Random(27);
    for (var i = 0; i < 26; i++) {
      final start = night - .5 + i * .18 + random.nextDouble() * .15;
      final side = random.nextDouble();
      final x = w * (tall ? .08 + .84 * side : .05 + .9 * side);
      final y = h * (.08 + (tall ? .3 : .42) * random.nextDouble());
      paintHanabi(canvas,
          from: Offset(x + (random.nextDouble() - .5) * 80, h),
          at: Offset(x, y),
          t: (t - start) / 2,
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
  final come = _part(t, from, from + .7, HiemalMotion.enter);
  final go = _part(t, to - .35, to, Curves.easeIn);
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

Widget _title(String text, {double big = 58, TextAlign? align}) => Text(text,
    textAlign: align ?? (tall ? TextAlign.center : TextAlign.left),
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

Widget _frame(double t, _Film film) {
  final low = tall ? const Alignment(0, .62) : const Alignment(0, .82);
  final left = tall ? const Alignment(0, .68) : const Alignment(-.72, 0);
  final right = tall ? const Alignment(0, .56) : const Alignment(.82, 0);
  return Stack(fit: StackFit.expand, children: [
    CustomPaint(painter: film),
    _words(t, .55, number + .1,
        _title(tall ? 'you watched\nall this.' : 'you watched all this.', align: TextAlign.center),
        at: Alignment.center, wide: 900),
    _words(t, number + 1.1, crystal + .15,
        _title('in one year.', align: TextAlign.center),
        at: low, wide: 900),
    _words(t, crystal + 1.5, grid + .1, _title('so we\nfroze it.', big: 72),
        at: right, wide: 330),
    _words(t, grid + .7, reel + .1, _title('your nine.\nshow them.'), at: left),
    _words(t, reel + .4, phones + .1,
        _title("can't choose? spin.", align: TextAlign.center, big: 46),
        at: tall ? low : const Alignment(0, .86), wide: 900),
    _words(t, phones + .7, secret + .05,
        _title('and it still\nkeeps your list.', big: 54),
        at: tall ? const Alignment(0, .86) : left),
    if (t >= secret && t < night)
      Align(
        alignment: const Alignment(0, -.08),
        child: Opacity(
          opacity: _part(t, secret + .1, secret + .35) *
              (1 - _part(t, night - .3, night)),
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
    _words(t, secret + .9, night,
        _title('some of them answer.', align: TextAlign.center, big: 34),
        at: const Alignment(0, .5), wide: 900),
    if (t >= night + .7)
      Opacity(
        opacity: _part(t, night + .7, night + 1.5) *
            (1 - _part(t, end - .8, end - .15)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          _title('hiemal', big: tall ? 124 : 128, align: TextAlign.center),
          const SizedBox(height: 14),
          HanabiBadge(size: tall ? 70 : 72),
          const SizedBox(height: 10),
          Opacity(
              opacity: _part(t, night + 2, night + 2.6),
              child: _small('0.2.0 for android. free, no ads.')),
          const SizedBox(height: 4),
          Opacity(
              opacity: _part(t, night + 2.4, night + 3),
              child: _small('hiemal.vercel.app')),
        ]),
      ),
  ]);
}

void main() {
  testWidgets('the trailer', (tester) async {
    late List<ui.Image> screens;
    await tester.runAsync(() async {
      for (final (family, file) in const [
        ('Geist', 'assets/fonts/Geist-Variable.ttf'),
        ('Poppins', 'assets/fonts/Poppins-Bold.ttf'),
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

    final flock = PosterFlock(_cast);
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
              builder: (context, t, _) => _frame(t, film)),
        ),
      ),
    ));

    var scene = -1;
    var cut = false;
    for (var frame = 0; frame < end * fps; frame++) {
      final t = frame / fps;
      if (scene + 1 < _scenes.length && t >= _scenes[scene + 1].$1) {
        final (_, to, wait) = _scenes[++scene];
        flock.fly(to, wait: wait, now: scene == 0);
      }
      if (!cut && t >= secret + .75) {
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
  }, timeout: const Timeout(Duration(hours: 1)), skip: out.isEmpty);
}

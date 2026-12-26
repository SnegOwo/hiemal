import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:hiemal/constant.dart' show hiemalColorScheme, hiemalThemeData;
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/util/share_image.dart';
import 'package:hiemal/util/year_game.dart';
import 'package:hiemal/util/year_recap.dart';
import 'package:hiemal/widgets/hiemal/dither.dart';
import 'package:hiemal/widgets/hiemal/hanabi.dart';
import 'package:hiemal/widgets/hiemal/poster_flock.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal_commons/hiemal_commons.dart' show logHiemal;
import 'package:shared_preferences/shared_preferences.dart';

/// The posters of a year, falling on the beat of its song. Three lanes, as many
/// fingers as you like.
class YearGameScreen extends StatefulWidget {
  const YearGameScreen({
    super.key,
    required this.recap,
    required this.images,
    required this.bpm,
    required this.chorus,
    required this.music,
  });

  final YearRecap recap;
  final PosterImages images;
  final double bpm;

  /// Where the first one lands, in seconds into the song.
  final double chorus;

  /// Whether the song can be heard; the game keeps its own time without.
  final bool music;

  @override
  State<YearGameScreen> createState() => _YearGameScreenState();
}

class _YearGameScreenState extends State<YearGameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _native = MethodChannel('com.sneg.hiemal/native');
  static const _sounds = ['perfect', 'great', 'miss', 'streak', 'finish'];
  static String _file(String sound) => 'assets/sounds/$sound.ogg';

  late YearGame _game = _new();
  YearGame _new() => YearGame.of(widget.recap, bpm: widget.bpm);

  late final Ticker _ticker = createTicker((_) => _tick());
  final _frame = ValueNotifier<int>(0);
  final _picture = GlobalKey();

  /// Runs on its own, and is set right by what the speaker says.
  final _watch = Stopwatch();
  double _from = 0;
  final _heard = <double>[];
  Timer? _inTime;

  /// The last touch of every lane, for the pads.
  final _pressed = [-9.0, -9.0, -9.0];
  final _look = _Look();

  /// Every tenth in a row is a small party.
  double _party = -9;
  double _endedAt = 0;
  bool _over = false;
  bool _busy = false;
  int _record = 0;
  bool _newRecord = false;

  double get _lead => 4 * 60 / widget.bpm;

  /// Seconds since the chorus; below zero before it.
  double get _now => _watch.elapsedMicroseconds / 1e6 + _from;
  String get _recordKey => 'recap_points_${widget.recap.year}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _native.invokeMethod<void>(
        'loadSounds', {'assets': _sounds.map(_file).toList()}).ignore();
    _look.ready(_game.notes, widget.images);
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) _record = prefs.getInt(_recordKey) ?? 0;
    });
    _start();
  }

  Future<void> _start() async {
    _inTime?.cancel();
    _heard.clear();
    setState(() {
      _game = _new();
      _over = false;
      _newRecord = false;
      _party = -9;
    });
    _watch
      ..stop()
      ..reset();
    _from = -_lead - .4;
    if (!_ticker.isActive) unawaited(_ticker.start());
    if (widget.music) {
      try {
        await _native
            .invokeMethod<bool>('songFrom', {'at': widget.chorus - _lead - .4});
      } catch (e) {
        logHiemal(e);
      }
      if (!mounted) return;
      _inTime =
          Timer.periodic(const Duration(milliseconds: 250), (_) => _listen());
    }
    _watch.start();
  }

  /// Follows the song: at once in the beginning, too little to see later.
  Future<void> _listen() async {
    try {
      final at = await _native.invokeMethod<double>('songAt') ?? -1;
      if (!mounted || _over || at < 0) return;
      _heard.add(at - widget.chorus - _watch.elapsedMicroseconds / 1e6);
      if (_heard.length > 9) _heard.removeAt(0);
      final middle = ([..._heard]..sort())[_heard.length ~/ 2];
      final off = middle - _from;
      _from += _heard.length < 4 || off.abs() > .15 ? off : off * .2;
    } catch (e) {
      _inTime?.cancel();
    }
  }

  void _tick() {
    if (!_over) {
      final now = _now;
      if (_game.pass(now)) _play('miss', .4);
      if (now > _game.length) _finish();
    }
    _frame.value++;
  }

  Future<void> _finish() async {
    _inTime?.cancel();
    HiemalHaptics.big();
    _play('finish', .5);
    setState(() {
      _over = true;
      _endedAt = _now;
      _newRecord = _game.points > _record;
    });
    if (!_newRecord) return;
    _record = _game.points;
    await (await SharedPreferences.getInstance()).setInt(_recordKey, _record);
  }

  void _touch(PointerDownEvent event) {
    if (_over) return;
    final width = context.size?.width ?? 1;
    final lane = (event.localPosition.dx / width * 3).floor().clamp(0, 2);
    final now = _now;
    _pressed[lane] = now;
    final note = _game.tap(lane, now);
    if (note == null) return;
    HiemalHaptics.tap();
    note.hit == GameHit.perfect ? _play('perfect', .5) : _play('great', .42);
    if (_game.streak % 10 == 0) {
      _party = now;
      _play('streak', .4);
    }
  }

  void _play(String sound, double volume) => _native.invokeMethod<void>(
      'playSound', {'asset': _file(sound), 'volume': volume}).ignore();

  Future<void> _share() async {
    setState(() => _busy = true);
    await WidgetsBinding.instance.endOfFrame;
    await HiemalShareImage.export(_picture,
        name: '${widget.recap.year}_game', share: true);
    if (mounted) setState(() => _busy = false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Nobody can play what they can't see.
    if (state == AppLifecycleState.hidden && !_over) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _inTime?.cancel();
    _ticker.dispose();
    _frame.dispose();
    _look.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const p = HiemalPalette.dark;
    return Theme(
      data: hiemalThemeData(hiemalColorScheme(Brightness.dark)),
      child: Scaffold(
        backgroundColor: p.frost,
        body: Stack(fit: StackFit.expand, children: [
          RepaintBoundary(
            key: _picture,
            child: ColoredBox(
              color: p.frost,
              child: Stack(fit: StackFit.expand, children: [
                RepaintBoundary(
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: _StagePainter(p.snowbank),
                  ),
                ),
                Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _touch,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _GamePainter(
                        frame: _frame,
                        game: () => _game,
                        now: () => _now,
                        images: widget.images,
                        pressed: _pressed,
                        look: _look,
                        party: () => _party,
                        over: () => _over,
                        still: HiemalMotion.reduceMotion(context),
                      ),
                    ),
                  ),
                ),
                if (_over) _result(p),
              ]),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, color: p.glacier),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _result(HiemalPalette p) {
    final words = switch (_game.rank) {
      'S+' => 'you are the\nopening.',
      'S' => 'you really\nwatched all this.',
      'A' => 'main character\nmaterial.',
      'B' => 'the rival\nwith a backstory.',
      'C' => 'a training arc\nis coming.',
      _ => 'did you skip\nthe opening?',
    };
    Text text(String text, double size, Color color,
            {String font = 'Geist', FontWeight weight = FontWeight.w500}) =>
        Text(text,
            maxLines: font == 'Poppins' ? 2 : 1,
            style: TextStyle(
                fontFamily: font,
                fontSize: size,
                height: font == 'Poppins' ? 1.06 : 1.3,
                letterSpacing: font == 'Poppins' ? -size * .045 : 0,
                fontWeight: font == 'PressStart2P' ? null : weight,
                color: color));
    Widget stat(String name, int many) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: p.drift.withValues(alpha: .85),
              borderRadius: HiemalShape.card,
              border: Border.all(color: p.rime),
            ),
            child: Column(children: [
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: text('$many', 20, p.glacier, font: 'PressStart2P')),
              const SizedBox(height: 6),
              text(name, 13, p.flurry),
            ]),
          ),
        );
    return AnimatedBuilder(
      animation: _frame,
      builder: (context, _) {
        final since =
            HiemalMotion.reduceMotion(context) ? 9.0 : _now - _endedAt;
        double part(double from, double long) =>
            HiemalMotion.enter.transform(((since - from) / long).clamp(0, 1));
        final counted = (_game.points * part(.3, 1.4)).round();
        final digits = '$counted'.replaceAllMapped(
            RegExp(r'(\d)(?=(\d{3})+$)'), (match) => '${match[1]} ');
        return ColoredBox(
          color: p.frost.withValues(alpha: .78 * part(0, .5)),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
              child: Opacity(
                opacity: part(0, .4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    text('hiemal ${widget.recap.year}', 20, p.glacier,
                        font: 'Poppins', weight: FontWeight.w700),
                    const SizedBox(height: 14),
                    // Every one of them, in the order they came.
                    Expanded(
                      child: CustomPaint(
                        size: Size.infinite,
                        painter: _WallPainter(
                            _game.notes, widget.images, _look, since),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 92,
                      child: Row(children: [
                        Transform.scale(
                          scale: 1 + .9 * (1 - part(1.2, .5)),
                          child: Opacity(
                            opacity: part(1.2, .3),
                            child: text(_game.rank, 68, p.glacier,
                                font: 'PressStart2P'),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                text(words, 27, p.glacier,
                                    font: 'Poppins', weight: FontWeight.w700),
                              ],
                            ),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 30,
                      width: double.infinity,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(children: [
                          text(digits, 20, p.glacier, font: 'PressStart2P'),
                          const SizedBox(width: 12),
                          if (_game.fullCombo)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                  color: p.glacier,
                                  borderRadius: HiemalShape.pill),
                              child: text('full combo', 13, p.frost,
                                  weight: FontWeight.w700),
                            )
                          else
                            text('${_game.best} in a row', 15, p.flurry),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      stat('perfect', _game.count(GameHit.perfect)),
                      const SizedBox(width: 8),
                      stat('great', _game.count(GameHit.good)),
                      const SizedBox(width: 8),
                      stat('missed', _game.count(GameHit.missed)),
                    ]),
                    const SizedBox(height: 14),
                    Visibility.maintain(
                      visible: !_busy,
                      child: Row(children: [
                        Expanded(child: _button(p, 'again', true, _start)),
                        const SizedBox(width: 10),
                        Expanded(child: _button(p, 'share', false, _share)),
                      ]),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _button(
          HiemalPalette p, String label, bool strong, VoidCallback onTap) =>
      HiemalPressable(
        borderRadius: HiemalShape.pill,
        onTap: onTap,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: strong ? p.glacier : p.snowbank,
              borderRadius: HiemalShape.pill),
          child: Text(label,
              style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: strong ? p.frost : p.glacier)),
        ),
      );
}

/// Where a lane is, near and far: they meet in the distance.
class _Stage {
  _Stage(this.size);

  final Size size;
  double get horizon => size.height * .13;
  double get line => size.height * .78;
  double get poster => min(size.width * .23, size.height * .13);

  /// [far] is 0 on the line and 1 where they come from.
  double near(double far) => 1 / (1 + max(-.35, far) * 3.4);
  Offset at(int lane, double far) {
    final scale = near(far);
    return Offset(size.width / 2 + (lane - 1) * size.width * .305 * scale,
        horizon + (line - horizon) * scale);
  }
}

/// The room and the lanes. Nothing here moves.
class _StagePainter extends CustomPainter {
  const _StagePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    paintDither(canvas, size,
        color: Color.lerp(color, Colors.white, .1)!,
        // Light from where they come, and a little under the hands.
        light: (x, y) =>
            .5 * exp(-(pow((x - .5) * 2.2, 2) + pow((y - .13) * 4, 2))) +
            .22 * max(0, y - .72));
    final stage = _Stage(size);
    final line = Paint()
      ..strokeWidth = 1.2
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: .16)
        ],
      ).createShader(Offset.zero & size);
    for (var edge = 0; edge < 4; edge++) {
      final off = (edge - 1.5) * size.width * .305;
      Offset spot(double far) => Offset(size.width / 2 + off * stage.near(far),
          stage.horizon + (stage.line - stage.horizon) * stage.near(far));
      canvas.drawLine(spot(1.1), spot(-.3), line);
    }
  }

  @override
  bool shouldRepaint(_StagePainter old) => old.color != color;
}

/// The light of the game: a soft dot, and what colour every poster shines in.
class _Look {
  _Look() {
    const side = 64.0;
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawCircle(
        const Offset(side / 2, side / 2),
        side / 2,
        Paint()
          ..shader = ui.Gradient.radial(
              const Offset(side / 2, side / 2), side / 2, const [
            Color(0xFFFFFFFF),
            Color(0x66FFFFFF),
            Color(0x00FFFFFF),
          ], const [
            0,
            .35,
            1
          ]));
    final picture = recorder.endRecording();
    _dot = picture.toImageSync(side.toInt(), side.toInt());
    picture.dispose();
  }

  late final ui.Image _dot;
  final _inks = <String?, Color>{};
  bool _gone = false;

  Color inkOf(RecapTitle title) =>
      _inks[title.poster] ?? HiemalPalette.dark.glacier;

  /// The posters are the only colour here, so the light is theirs.
  Future<void> ready(List<GameNote> notes, PosterImages images) async {
    for (final note in notes) {
      final url = note.title.poster;
      final image = images[url];
      if (_gone) return;
      if (image == null || _inks.containsKey(url)) continue;
      try {
        _inks[url] = await _vivid(image);
      } catch (e) {
        logHiemal(e);
      }
    }
  }

  static Future<Color> _vivid(ui.Image image) async {
    const w = 8, h = 12;
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
        image,
        Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
        const Rect.fromLTWH(0, 0, w * 1.0, h * 1.0),
        Paint()..filterQuality = FilterQuality.medium);
    final picture = recorder.endRecording();
    final small = await picture.toImage(w, h);
    picture.dispose();
    final data = await small.toByteData();
    small.dispose();
    if (data == null) return Colors.white;
    var best = const HSVColor.fromAHSV(1, 0, 0, 1);
    var most = .12;
    for (var i = 0; i < w * h; i++) {
      final color = HSVColor.fromColor(Color.fromARGB(255, data.getUint8(i * 4),
          data.getUint8(i * 4 + 1), data.getUint8(i * 4 + 2)));
      final strong = color.saturation * color.value;
      if (strong > most) (best, most) = (color, strong);
    }
    return best
        .withValue(1)
        .withSaturation(best.saturation.clamp(0, .75))
        .toColor();
  }

  /// Adds light at [at].
  void glow(Canvas canvas, Offset at, double reach, Color color, double alpha) {
    if (alpha <= .01) return;
    canvas.drawImageRect(
        _dot,
        const Rect.fromLTWH(0, 0, 64, 64),
        Rect.fromCircle(center: at, radius: reach),
        Paint()
          ..blendMode = BlendMode.plus
          ..colorFilter = ColorFilter.mode(
              color.withValues(alpha: alpha.clamp(0.0, 1.0)),
              BlendMode.modulate));
  }

  void dispose() {
    _gone = true;
    _dot.dispose();
  }
}

/// All of the year at the end: bright when caught, dark when not.
class _WallPainter extends CustomPainter {
  const _WallPainter(this.notes, this.images, this.look, this.since);

  final List<GameNote> notes;
  final PosterImages images;
  final _Look look;
  final double since;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 5.0;
    // As big as they can be with all of them in it.
    var columns = 4;
    late double width;
    late int rows;
    for (;; columns++) {
      width = (size.width - gap * (columns - 1)) / columns;
      rows = (notes.length / columns).ceil();
      if (rows * (width * 1.5 + gap) - gap <= size.height || columns > 30)
        break;
    }
    final top = (size.height - (rows * (width * 1.5 + gap) - gap)) / 2;
    for (final (i, note) in notes.indexed) {
      final part = Curves.easeOutBack
          .transform(((since - .1 - i * .016) / .35).clamp(0.0, 1.0));
      if (part <= 0) continue;
      final perfect = note.hit == GameHit.perfect;
      final missed = note.hit == null || note.hit == GameHit.missed;
      final box = Rect.fromLTWH((i % columns) * (width + gap),
          top + (i ~/ columns) * (width * 1.5 + gap), width, width * 1.5);
      final shown = Rect.fromCenter(
          center: box.center, width: width * part, height: width * 1.5 * part);
      if (perfect) {
        look.glow(canvas, box.center, width * 1.05, look.inkOf(note.title),
            .34 * part);
      }
      final image = images[note.title.poster];
      final corner = Radius.circular(width * .09);
      if (image == null) {
        canvas.drawRRect(RRect.fromRectAndRadius(shown, corner),
            Paint()..color = HiemalPalette.dark.snowbank);
      } else {
        canvas.drawImageRect(
            image,
            Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
            shown,
            Paint()
              ..filterQuality = FilterQuality.medium
              ..colorFilter = missed
                  ? const ColorFilter.matrix([
                      .06, .15, .03, 0, 0, //
                      .06, .15, .03, 0, 0, //
                      .06, .15, .03, 0, 0, //
                      0, 0, 0, 1, 0,
                    ])
                  : perfect
                      ? null
                      : const ColorFilter.mode(
                          Color(0xFFB4B4B4), BlendMode.modulate));
      }
      if (perfect) {
        canvas.drawRRect(
            RRect.fromRectAndRadius(shown.deflate(.6), corner),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6
              ..color = Colors.white.withValues(alpha: .9));
      }
    }
  }

  @override
  bool shouldRepaint(_WallPainter old) => old.since != since && old.since < 3;
}

class _GamePainter extends CustomPainter {
  _GamePainter({
    required ValueNotifier<int> frame,
    required this.game,
    required this.now,
    required this.images,
    required this.pressed,
    required this.look,
    required this.party,
    required this.over,
    required this.still,
  }) : super(repaint: frame);

  final YearGame Function() game;
  final double Function() now;
  final PosterImages images;
  final List<double> pressed;
  final _Look look;
  final double Function() party;
  final bool Function() over;
  final bool still;

  /// Seconds from the distance to the line.
  static const _fall = 1.9;
  static const _p = HiemalPalette.dark;

  static double _chance(int seed) => PosterFlock.chance(seed);

  @override
  void paint(Canvas canvas, Size size) {
    if (over()) return;
    final stage = _Stage(size), t = now(), rules = game();
    final hits = [
      for (final note in rules.notes)
        if (note.hit != null && t - note.hitAt < 1.2 && t >= note.hitAt) note,
    ];
    final last =
        hits.isEmpty ? null : hits.reduce((a, b) => a.hitAt >= b.hitAt ? a : b);
    final ink = last == null || last.hit == GameHit.missed
        ? _p.glacier
        : look.inkOf(last.title);
    final beat = t < 0 ? 0.0 : exp(-((t * rules.bpm / 60) % 1) * 5);
    // The longer it goes well, the more there is to see.
    final heat = min(1.0, rules.streak / 30);

    canvas.save();
    if (!still && last != null) {
      final since = t - last.hitAt;
      final force = switch (last.hit) {
        GameHit.missed => 7.0,
        GameHit.perfect => last.loved ? 4.0 : 2.2,
        _ => 0.0,
      };
      canvas.translate(sin(since * 74) * force * exp(-since * 13),
          cos(since * 61) * force * .7 * exp(-since * 13));
    }
    if (!still) _sky(canvas, stage, t, ink, beat, heat);
    _lanes(canvas, stage, t, ink, beat, heat);
    _count(canvas, stage, rules, t, last);
    for (var lane = 0; lane < 3; lane++) {
      _pad(canvas, stage, lane, t, beat);
    }
    // The far ones first, so the next to land is on top.
    for (final note in rules.notes.reversed) {
      final until = rules.timeOf(note) - t;
      if (until > _fall || until < -1.2) continue;
      _note(canvas, stage, note, until, t);
    }
    for (final note in hits) {
      if (!still) _burst(canvas, stage, note, t - note.hitAt);
      _say(canvas, stage, note, t - note.hitAt);
    }
    canvas.restore();
    if (!still) _party(canvas, stage, t - party(), ink, beat, heat);
    // How far it is. The one thing that holds still.
    canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width * (t / rules.length).clamp(0, 1), 3),
        Paint()..color = _p.glacier);
  }

  /// Rushing past, faster with every one that is caught.
  void _sky(Canvas canvas, _Stage stage, double t, Color ink, double beat,
      double heat) {
    final from = Offset(stage.size.width / 2, stage.horizon);
    look.glow(canvas, from, stage.size.width * (.42 + .1 * beat + .2 * heat),
        ink, .16 + .12 * beat + .16 * heat);
    final many = 22 + (26 * heat).round();
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < many; i++) {
      final way = _chance(i * 13 + 5) * 2 * pi;
      final along =
          (_chance(i * 7 + 1) + t * (.22 + .3 * heat) * (.6 + _chance(i))) % 1;
      final near = along * along * along, far = stage.size.height;
      final ray = Offset.fromDirection(way);
      paint
        ..strokeWidth = .8 + 2.2 * near
        ..color = Color.lerp(Colors.white, ink, .5)!.withValues(
            alpha: (.1 + .34 * heat + .1 * beat) * min(1, along * 3));
      canvas.drawLine(from + ray * (near * far + 8),
          from + ray * (near * far * (1.05 + .1 * heat) + 14), paint);
    }
  }

  /// The floor lights up under a finger, and a little on every beat.
  void _lanes(Canvas canvas, _Stage stage, double t, Color ink, double beat,
      double heat) {
    final half = stage.size.width * .1525;
    Offset spot(double lane, double far) => Offset(
        stage.size.width / 2 + lane * stage.size.width * .305 * stage.near(far),
        stage.horizon + (stage.line - stage.horizon) * stage.near(far));
    for (var lane = 0; lane < 3; lane++) {
      final push = exp(-(t - pressed[lane]).clamp(0.0, 9.0) * 7);
      final light = .3 * push + .035 * beat * (1 + heat);
      if (light < .01) continue;
      final a = lane - 1.5, b = lane - .5;
      canvas.drawPath(
          Path()
            ..addPolygon(
                [spot(a, 1.1), spot(b, 1.1), spot(b, -.3), spot(a, -.3)], true),
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = ui.Gradient.linear(
                Offset(0, stage.horizon), Offset(0, stage.line + half), [
              ink.withValues(alpha: 0),
              ink.withValues(alpha: light),
            ]));
    }
    // Where they land.
    final line = Rect.fromLTWH(0, stage.line - 1, stage.size.width, 2);
    canvas.drawRect(
        line, Paint()..color = Colors.white.withValues(alpha: .1 + .3 * beat));
  }

  void _pad(Canvas canvas, _Stage stage, int lane, double t, double beat) {
    final at = stage.at(lane, 0);
    final push = exp(-(t - pressed[lane]).clamp(0.0, 9.0) * 9);
    final grow = 1.06 - .1 * push + .02 * beat;
    final box = RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: at,
            width: stage.poster * grow,
            height: stage.poster * 1.5 * grow),
        Radius.circular(stage.poster * .13));
    canvas
      ..drawRRect(
          box, Paint()..color = _p.frost.withValues(alpha: .55 - .3 * push))
      ..drawRRect(box,
          Paint()..color = Colors.white.withValues(alpha: .04 + .26 * push))
      ..drawRRect(
          box,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 + 1.5 * push
            ..color = Colors.white
                .withValues(alpha: min(1, .4 + .2 * beat + .6 * push)));
    paintFlake(
        canvas,
        at,
        stage.poster * (.2 + .05 * push),
        Colors.white.withValues(alpha: min(1, .25 + .15 * beat + .5 * push)),
        2);
  }

  void _note(
      Canvas canvas, _Stage stage, GameNote note, double until, double t) {
    final since = t - note.hitAt;
    var alpha = 1.0, grow = 1.0, light = 1.0, drop = 0.0;
    var far = until / _fall;
    switch (note.hit) {
      case null:
        alpha = ((1 - far) * 4).clamp(0.0, 1.0);
      case GameHit.missed:
        alpha = (1 - since * 2.4).clamp(0.0, 1.0);
        light = .3;
        drop = since * since * 320;
      case _:
        // Caught: it stays where it was hit, and jumps at you.
        far = 0;
        alpha = (1 - since * 3.4).clamp(0.0, 1.0);
        grow = 1 + .7 * Curves.easeOutCubic.transform(min(1, since * 3.4));
    }
    if (alpha <= .01) return;
    final scale = stage.near(far), at = stage.at(note.lane, far);
    final width = stage.poster * scale * grow;
    if (note.hit == null) {
      // It lights its own way down.
      look.glow(canvas, at, width * (note.loved ? 1.35 : 1.05),
          look.inkOf(note.title), alpha * (note.loved ? .55 : .3));
    }
    final box = Rect.fromCenter(
        center: at.translate(0, drop), width: width, height: width * 1.5);
    final image = images[note.title.poster];
    final corner = Radius.circular(width * .09);
    if (image != null) {
      canvas.drawImageRect(
          image,
          Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
          box,
          Paint()
            ..filterQuality = FilterQuality.medium
            ..color = Colors.white.withValues(alpha: alpha)
            ..colorFilter = light == 1
                ? null
                : ColorFilter.mode(
                    Color.lerp(Colors.black, Colors.white, light)!,
                    BlendMode.modulate));
    } else {
      canvas.drawRRect(RRect.fromRectAndRadius(box, corner),
          Paint()..color = _p.snowbank.withValues(alpha: alpha));
    }
    // The ones you loved shine.
    if (note.loved && note.hit != GameHit.missed) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(box.inflate(2.5 * scale), corner),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3 * scale
            ..color = _p.glacier.withValues(alpha: alpha));
    }
  }

  /// What a hit does to the room.
  void _burst(Canvas canvas, _Stage stage, GameNote note, double since) {
    final at = stage.at(note.lane, 0), size = stage.poster;
    final seed = (note.beat * 64).round() + note.lane;
    if (note.hit == GameHit.missed) {
      for (var i = 0; i < 6; i++) {
        final fade = 1 - since * 2.2;
        if (fade <= 0) break;
        final spot = at +
            Offset((_chance(seed + i) - .5) * size * 1.2,
                size * .4 + since * since * 500 + _chance(seed * 3 + i) * 30);
        canvas.drawRect(Rect.fromCircle(center: spot, radius: 2.5),
            Paint()..color = _p.flurry.withValues(alpha: fade * .7));
      }
      return;
    }
    final perfect = note.hit == GameHit.perfect;
    final power = (perfect ? 1.0 : .55) * (note.loved ? 1.3 : 1);
    final ink = look.inkOf(note.title);
    // A flash, and a pillar of light out of the floor.
    look.glow(canvas, at, size * (1.5 + 3 * since) * power, ink,
        (1 - since * 2.4) * .8);
    look.glow(
        canvas, at, size * .8 * power, Colors.white, .55 * (1 - since * 7));
    final pillar = (1 - since * 2.6).clamp(0.0, 1.0);
    if (pillar > 0) {
      final tall = stage.size.height * .5 * power;
      final box = Rect.fromLTWH(
          at.dx - size * .42 * pillar, at.dy - tall, size * .84 * pillar, tall);
      canvas.drawRect(
          box,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = ui.Gradient.linear(box.topCenter, box.bottomCenter, [
              ink.withValues(alpha: 0),
              ink.withValues(alpha: .5 * pillar),
            ]));
    }
    // Waves in the shape of what was hit.
    for (var wave = 0; wave < (perfect ? (note.loved ? 3 : 2) : 1); wave++) {
      final age = since - wave * .07;
      if (age < 0 || age > .5) continue;
      final out = Curves.easeOutCubic.transform(age * 2) * size * .75 * power;
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: at, width: size, height: size * 1.5)
                  .inflate(out),
              Radius.circular(size * .13 + out * .5)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5 * (1 - age * 2) + .5
            ..blendMode = BlendMode.plus
            ..color = Color.lerp(Colors.white, ink, .6)!
                .withValues(alpha: 1 - age * 2));
    }
    // Shards, on their way up and down again.
    final shard = Paint()..blendMode = BlendMode.plus;
    for (var i = 0; i < (18 * power).round(); i++) {
      final life = .45 + .5 * _chance(seed + i * 5);
      final fade = 1 - since / life;
      if (fade <= 0) continue;
      final way = -pi / 2 + (_chance(seed * 7 + i) - .5) * 2.9;
      final fast = size * (2.2 + 4.2 * _chance(seed * 11 + i)) * power;
      final spot = at +
          Offset.fromDirection(way, fast * since * (1 - since * .35)) +
          Offset(0, 620 * since * since);
      final side = (2.5 + 5 * _chance(seed * 5 + i)) * fade;
      canvas.drawRect(
          Rect.fromCenter(center: spot, width: side, height: side),
          shard
            ..color = Color.lerp(ink, Colors.white, _chance(i * 3 + seed) * .8)!
                .withValues(alpha: fade));
    }
    if (perfect && since < .9) {
      paintHanabi(
        canvas,
        from: Offset.zero,
        at: at,
        t: .3 + since * .77,
        reach: stage.size.width * .25 * power,
        color: Color.lerp(ink, Colors.white, .55)!,
        pixel: 4,
        turn: note.beat,
      );
    }
  }

  static final _words = {
    for (final (hit, word) in const [
      (GameHit.perfect, 'PERFECT'),
      (GameHit.good, 'GREAT'),
      (GameHit.missed, 'MISS'),
    ])
      hit: TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
            text: word,
            style: TextStyle(
                fontFamily: 'PressStart2P',
                fontSize: 13,
                color: hit == GameHit.missed ? _p.flurry : _p.glacier)),
      )..layout(),
  };

  void _say(Canvas canvas, _Stage stage, GameNote note, double since) {
    if (since > .5) return;
    final words = _words[note.hit]!;
    final pop = note.hit == GameHit.missed
        ? 1.0
        : 1 + .5 * exp(-since * 16) * (note.hit == GameHit.perfect ? 1 : .5);
    final at = stage.at(note.lane, 0).translate(
        0,
        -stage.poster * .98 +
            (note.hit == GameHit.missed ? 26 * since : -22 * since));
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(pop * min(1.0, stage.poster * 1.25 / words.width));
    final box = Rect.fromCenter(
        center: Offset.zero, width: words.width + 8, height: words.height + 8);
    final fade = (1 - (since - .28) * 4.5).clamp(0.0, 1.0);
    if (fade < 1) {
      canvas.saveLayer(
          box, Paint()..color = Colors.white.withValues(alpha: fade));
    }
    words.paint(canvas, Offset(-words.width / 2, -words.height / 2));
    if (fade < 1) canvas.restore();
    canvas.restore();
  }

  /// Ten in a row: fireworks over everything, and light from both sides.
  void _party(Canvas canvas, _Stage stage, double since, Color ink, double beat,
      double heat) {
    final size = stage.size;
    final flash = since < 0 ? 0.0 : exp(-since * 3.2);
    final side = (heat > .6 ? .16 + .16 * beat : 0.0) + .5 * flash;
    if (side > .01) {
      for (final left in const [true, false]) {
        final box = Rect.fromLTWH(
            left ? 0 : size.width * .82, 0, size.width * .18, size.height);
        canvas.drawRect(
            box,
            Paint()
              ..blendMode = BlendMode.plus
              ..shader = ui.Gradient.linear(
                  left ? box.centerLeft : box.centerRight,
                  left ? box.centerRight : box.centerLeft, [
                ink.withValues(alpha: min(.6, side)),
                ink.withValues(alpha: 0),
              ]));
      }
    }
    if (since < 0 || since > 1.8) return;
    for (final (i, (x, y)) in const [(.5, .24), (.2, .36), (.8, .34)].indexed) {
      paintHanabi(
        canvas,
        from: Offset.zero,
        at: Offset(size.width * x, size.height * y),
        t: .3 + (since - i * .13) * .62,
        reach: size.width * (i == 0 ? .4 : .27),
        color: Color.lerp(ink, Colors.white, .5)!,
        pixel: 5,
        turn: i * .4,
      );
    }
  }

  void _count(
      Canvas canvas, _Stage stage, YearGame rules, double t, GameNote? last) {
    void write(String text, String font, double size, double y, double alpha,
        [double scale = 1]) {
      if (alpha <= .01) return;
      final words = TextPainter(
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        text: TextSpan(
            text: text,
            style: TextStyle(
                fontFamily: font,
                fontSize: size,
                height: 1.2,
                fontWeight: font == 'Poppins' ? FontWeight.w700 : null,
                letterSpacing: font == 'Poppins' ? -1.2 : 0,
                color: _p.glacier.withValues(alpha: alpha.clamp(0.0, 1.0)))),
      )..layout(maxWidth: stage.size.width - 48);
      canvas
        ..save()
        ..translate(stage.size.width / 2, y)
        ..scale(scale);
      words.paint(canvas, Offset(-words.width / 2, -words.height / 2));
      canvas.restore();
      words.dispose();
    }

    final height = stage.size.height;
    if (t < 0) {
      final beat = -t * rules.bpm / 60;
      write('tap them\nwhen they land.', 'Poppins', 32, height * .36,
          min(1, -t * 2.5));
      if (beat < 3) {
        final part = beat % 1;
        write('${beat.ceil()}', 'PressStart2P', 40, height * .52, part,
            .8 + .4 * part);
      }
      return;
    }
    if (rules.streak < 3) return;
    final since = last == null ? 9.0 : t - last.hitAt;
    final heat = min(1.0, rules.streak / 30);
    write('${rules.streak}', 'PressStart2P', 40 + 14 * heat, height * .165,
        .55 + .35 * exp(-since * 6), 1 + .4 * exp(-since * 14));
    write('combo', 'Poppins', 17, height * .165 + 38 + 8 * heat, .65);
  }

  @override
  bool shouldRepaint(_GamePainter old) => old.still != still;
}

import 'dart:async';
import 'dart:math';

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
  static const _hitSound = 'assets/sounds/hit.ogg';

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
  bool _over = false;
  bool _busy = false;
  double _record = 0;
  bool _newRecord = false;

  double get _lead => 4 * 60 / widget.bpm;

  /// Seconds since the chorus; below zero before it.
  double get _now => _watch.elapsedMicroseconds / 1e6 + _from;
  String get _recordKey => 'recap_record_${widget.recap.year}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _native.invokeMethod<void>('loadSounds', {
      'assets': [_hitSound]
    }).ignore();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) _record = prefs.getDouble(_recordKey) ?? 0;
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
      if (_game.pass(now)) HiemalHaptics.select();
      if (now > _game.length) _finish();
    }
    _frame.value++;
  }

  Future<void> _finish() async {
    _inTime?.cancel();
    HiemalHaptics.big();
    setState(() {
      _over = true;
      _newRecord = _game.accuracy > _record;
    });
    if (!_newRecord) return;
    _record = _game.accuracy;
    await (await SharedPreferences.getInstance())
        .setDouble(_recordKey, _record);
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
    if (!widget.music) {
      _native.invokeMethod<void>(
          'playSound', {'asset': _hitSound, 'volume': .5}).ignore();
    }
  }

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
    final part = _game.accuracy;
    final words = switch (part) {
      >= .97 => 'you really\nwatched all this.',
      >= .8 => 'main character\nmaterial.',
      >= .5 => 'not bad.\nagain?',
      _ => 'did you skip\nthe opening?',
    };
    Widget small(String text) => Text(text,
        textAlign: TextAlign.center,
        style: TextStyle(
            fontFamily: 'Geist',
            fontSize: 16,
            height: 1.4,
            fontWeight: FontWeight.w500,
            color: p.flurry));
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: HiemalMotion.burst,
      curve: HiemalMotion.enter,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: ColoredBox(
          color: p.frost.withValues(alpha: .82),
          child: Transform.translate(
              offset: Offset(0, 24 * (1 - t)), child: child),
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 64, 24, 24),
          child: Column(children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${(part * 100).round()}%',
                      style: TextStyle(
                          fontFamily: 'PressStart2P',
                          fontSize: 54,
                          color: p.glacier)),
                  const SizedBox(height: 26),
                  Text(words,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 36,
                          height: 1.08,
                          letterSpacing: -1.6,
                          fontWeight: FontWeight.w700,
                          color: p.glacier)),
                  const SizedBox(height: 20),
                  small('${_game.caught} of ${_game.notes.length} caught. '
                      '${_game.best} in a row.'),
                  small(_newRecord
                      ? 'your best so far'
                      : 'your best is ${(_record * 100).round()}%'),
                  const SizedBox(height: 26),
                  Text('hiemal ${widget.recap.year}',
                      style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 18,
                          letterSpacing: -.8,
                          fontWeight: FontWeight.w700,
                          color: p.glacier)),
                ]),
              ),
            ),
            Visibility.maintain(
              visible: !_busy,
              child: Row(children: [
                Expanded(child: _button(p, 'again', true, _start)),
                const SizedBox(width: 10),
                Expanded(child: _button(p, 'share', false, _share)),
              ]),
            ),
          ]),
        ),
      ),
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

class _GamePainter extends CustomPainter {
  _GamePainter({
    required ValueNotifier<int> frame,
    required this.game,
    required this.now,
    required this.images,
    required this.pressed,
    required this.still,
  }) : super(repaint: frame);

  final YearGame Function() game;
  final double Function() now;
  final PosterImages images;
  final List<double> pressed;
  final bool still;

  /// Seconds from the distance to the line.
  static const _fall = 1.9;
  static const _p = HiemalPalette.dark;

  @override
  void paint(Canvas canvas, Size size) {
    final stage = _Stage(size), t = now(), rules = game();
    for (var lane = 0; lane < 3; lane++) {
      _pad(canvas, stage, lane, t);
    }
    // The far ones first, so the next to land is on top.
    for (final note in rules.notes.reversed) {
      final until = rules.timeOf(note) - t;
      if (until > _fall || until < -1) continue;
      _note(canvas, stage, note, until, t);
    }
    if (!still) {
      for (final note in rules.notes) {
        if (note.hit == null || note.hit == GameHit.missed) continue;
        final since = t - note.hitAt;
        if (since < 0 || since > .9) continue;
        paintHanabi(
          canvas,
          from: Offset.zero,
          at: stage.at(note.lane, 0),
          t: .3 + since * .77,
          reach: size.width *
              (note.hit == GameHit.perfect ? .24 : .13) *
              (note.loved ? 1.35 : 1),
          color: _p.glacier,
          pixel: 4,
          turn: note.beat,
        );
      }
    }
    _count(canvas, stage, rules, t);
  }

  void _pad(Canvas canvas, _Stage stage, int lane, double t) {
    final at = stage.at(lane, 0);
    final push = exp(-(t - pressed[lane]).clamp(0.0, 9.0) * 9);
    final box = RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: at,
            width: stage.poster * (1.06 - .08 * push),
            height: stage.poster * 1.5 * (1.06 - .08 * push)),
        Radius.circular(stage.poster * .13));
    canvas
      ..drawRRect(box,
          Paint()..color = Colors.white.withValues(alpha: .04 + .22 * push))
      ..drawRRect(
          box,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = Colors.white.withValues(alpha: .4 + .6 * push));
    paintFlake(canvas, at, stage.poster * .2,
        Colors.white.withValues(alpha: .25 + .5 * push), 2);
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
        light = .35;
        drop = since * since * 260;
      case _:
        // Caught: it stays where it was hit, and jumps at you.
        far = 0;
        alpha = (1 - since * 3.2).clamp(0.0, 1.0);
        grow = 1 + .55 * Curves.easeOutCubic.transform(min(1, since * 3.2));
    }
    if (alpha <= .01) return;
    final scale = stage.near(far), at = stage.at(note.lane, far);
    final width = stage.poster * scale * grow;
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

  void _count(Canvas canvas, _Stage stage, YearGame rules, double t) {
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
    final last = rules.notes
        .fold(-9.0, (at, note) => note.hit == null ? at : max(at, note.hitAt));
    write('${rules.streak}', 'PressStart2P', 34, height * .93, .9,
        1 + .3 * exp(-(t - last).clamp(0.0, 9.0) * 12));
  }

  @override
  bool shouldRepaint(_GamePainter old) => old.still != still;
}

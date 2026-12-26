import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:hiemal/constant.dart'
    show hiemalColorScheme, hiemalThemeData, launchURLWithConfirmation;
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/screens/year_game_screen.dart';
import 'package:hiemal/util/share_image.dart';
import 'package:hiemal/util/year_music.dart';
import 'package:hiemal/util/year_recap.dart';
import 'package:hiemal/util/year_song.dart';
import 'package:hiemal/widgets/hiemal/dither.dart';
import 'package:hiemal/widgets/hiemal/hanabi.dart';
import 'package:hiemal/widgets/hiemal/poster_flock.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _count(num value) => NumberFormat.decimalPattern('en').format(value);

String _time(double hours) {
  if (hours < 48) return '${hours.round()} hours';
  final days = hours / 24;
  return '${days < 10 ? days.toStringAsFixed(1) : days.round()} days';
}

enum _Page { cover, number, scores, podium, song, disagreement, crystal, card }

/// The year in anime, played by its own posters: one flock that flies from
/// shape to shape. Tap to go on, tap the left edge to go back, drag to look
/// around. Always dark, like a cinema.
class YearRecapScreen extends StatefulWidget {
  const YearRecapScreen(
      {super.key, required this.recap, required this.name, this.page = 0});

  final YearRecap recap;
  final String name;
  final int page;

  @override
  State<YearRecapScreen> createState() => _YearRecapScreenState();
}

class _YearRecapScreenState extends State<YearRecapScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  // Enough for the longest number and the fullest crystal.
  // shortcut: a year of more than 140 anime shows its best 140.
  late final int _posters = YearMusic.posters(_year);
  late final PosterFlock _flock = PosterFlock(_posters);
  final _images = PosterImages();
  late final Ticker _ticker = createTicker(_tick);

  /// One entrance per visit to a page, so the page that leaves keeps its own.
  final _entrances = <AnimationController>[];
  late AnimationController _enter = _entrance();

  final _card = GlobalKey();
  final _scene = GlobalKey();

  /// While a picture is taken: signed, and without the hints.
  bool _posing = false;
  Duration _last = Duration.zero;
  late int _page = widget.page;
  bool _busy = false;
  bool _held = false;
  bool _landed = false;

  /// The room behind changes twelve times a second. It is a small old screen.
  final _room = ValueNotifier<int>(0);
  Size _size = Size.zero;
  EdgeInsets _inset = EdgeInsets.zero;

  YearRecap get _year => widget.recap;
  late List<RecapTitle> _podium = _year.scored.take(3).toList();
  RecapTitle get _winner => _podium.isEmpty ? _year.cast.first : _podium.first;
  late final int _seed = YearMusic.seed(_year);
  String get _podiumKey => 'recap_podium_${_year.year}';

  late final List<_Page> _pages = [
    _Page.cover,
    _Page.number,
    if (_year.scored.length >= YearRecap.least) _Page.scores,
    if (_year.scored.length >= 3) _Page.podium,
    _Page.song,
    if (_year.disagreement != null) _Page.disagreement,
    _Page.crystal,
    _Page.card,
  ];

  AnimationController _entrance() {
    final enter = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1900));
    _entrances.add(enter);
    return enter;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _keptPodium();
    _native.invokeMethod<void>('loadSounds', {'assets': _bangs}).ignore();
    _startMusic();
  }

  Future<void> _keptPodium() async {
    final prefs = await SharedPreferences.getInstance();
    final kept = [
      for (final id in prefs.getStringList(_podiumKey) ?? const <String>[])
        ..._year.scored.where((t) => '${t.id}' == id),
    ];
    if (mounted && kept.length == 3) setState(() => _podium = kept);
  }

  static const _native = MethodChannel('com.sneg.hiemal/native');
  static const _bangs = [
    'assets/sounds/firework_1.ogg',
    'assets/sounds/firework_2.ogg',
    'assets/sounds/firework_3.ogg',
  ];
  bool _music = true;
  bool _loaded = false;
  Map<YearMood, YearTune> _tunes = const {};
  late YearMood _mood = YearMusic.guess(_year);
  YearTune? get _tune => _tunes[_mood];
  double get _beat => 60 / (_tune?.bpm ?? 100);

  late final YearSong _song = YearMusic.songOf(_year);

  /// Which notes a poster plays.
  late final Map<int, List<YearNote>> _parts = () {
    final parts = <int, List<YearNote>>{};
    for (final note in _song.notes) {
      (parts[note.poster] ??= []).add(note);
    }
    return parts;
  }();

  /// When the chorus began, on the flock's clock. The posters play it on their
  /// own while nothing is heard.
  double _songFrom = 0;
  Timer? _inTime;

  Future<void> _startMusic({bool asked = false}) async {
    final wanted = asked || await YearMusic.wanted;
    if (!mounted) return;
    try {
      if (_tunes.isEmpty) {
        final tunes = await YearMusic.tunes();
        final mood = await YearMusic.moodOf(_year);
        if (!mounted) return;
        setState(() {
          _tunes = tunes;
          _mood = mood;
        });
      }
      if (!wanted) {
        setState(() => _music = false);
        return;
      }
      final tune = _tune;
      if (tune == null) return;
      if (!_loaded) {
        await _native.invokeMethod<void>('loadMusic', {
          'asset': tune.asset,
          // A bar early, to come in without a jump.
          'chorus': tune.chorus - 4 * _beat,
          'beat': _beat,
        });
        if (!mounted) {
          _native.invokeMethod<void>('releaseMusic').ignore();
          return;
        }
        // Another one was picked in the meantime.
        if (tune != _tune) return await _startMusic(asked: asked);
        _loaded = true;
      }
      if (!mounted || !_music) return;
      await _conduct();
      final playing =
          await _native.invokeMethod<bool>('playMusic', {'force': asked});
      // Someone else's music is already on.
      if (mounted && playing != true) setState(() => _music = false);
    } catch (e) {
      logHiemal(e);
    }
  }

  Future<void> _switchMusic() async {
    setState(() => _music = !_music);
    await YearMusic.want(_music);
    if (_music) return _startMusic(asked: true);
    _native.invokeMethod<void>('stopMusic').ignore();
  }

  Future<void> _pickMood(YearMood mood) async {
    if (mood == _mood && _music) return;
    HiemalHaptics.change();
    setState(() {
      _mood = mood;
      _music = true;
      _loaded = false;
      _songFrom = _flock.time;
    });
    await YearMusic.pick(_year, mood);
    await YearMusic.want(true);
    await _startMusic(asked: true);
  }

  /// The beginning until the page of the song, the chorus from there on.
  Future<void> _conduct() async {
    final there = _pages.indexOf(_Page.song);
    if (_page == there) {
      _inTime ??= Timer.periodic(const Duration(milliseconds: 700), _listen);
    } else {
      _inTime?.cancel();
      _inTime = null;
    }
    if (!_loaded) return;
    try {
      await _native.invokeMethod<void>('wholeSong', {'on': _page >= there});
    } catch (e) {
      logHiemal(e);
    }
  }

  /// The posters follow what comes out of the speaker.
  Future<void> _listen(Timer timer) async {
    if (!_music || !_loaded) return;
    try {
      final at = await _native.invokeMethod<double>('songAt') ?? -1;
      if (mounted && at >= 0) {
        _songFrom = _flock.time - (at - (_tune?.chorus ?? 0));
      }
    } catch (_) {
      timer.cancel();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_loaded || !_music) return;
    if (state == AppLifecycleState.hidden) {
      _native.invokeMethod<void>('stopMusic').ignore();
    } else if (state == AppLifecycleState.resumed) {
      _startMusic();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sharp = MediaQuery.devicePixelRatioOf(context) > 1.5;
    final loved = {
      ..._podium,
      if (_year.disagreement != null) _year.disagreement!,
    };
    for (final (i, title) in _year.cast.take(_posters).indexed) {
      _images.load(title.poster,
          width: i < 12 || loved.contains(title) ? (sharp ? 420 : 300) : 220);
    }
    final size = MediaQuery.sizeOf(context);
    final still = HiemalMotion.reduceMotion(context);
    if (size != _size) {
      final first = _size == Size.zero;
      _size = size;
      _inset = MediaQuery.paddingOf(context);
      first ? _fly(still) : _flock.reshape(_formation());
    }
    if (still) {
      _enter.value = 1;
      _ticker.stop();
      _flock.still();
    } else {
      if (_enter.isDismissed) _enter.forward();
      if (!_ticker.isActive) {
        _last = Duration.zero;
        _ticker.start();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _inTime?.cancel();
    if (_loaded) _native.invokeMethod<void>('releaseMusic').ignore();
    _ticker.dispose();
    for (final enter in _entrances) {
      enter.dispose();
    }
    _flock.dispose();
    _room.dispose();
    _images.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    // A long pause is not a long step.
    final step = min((now - _last).inMicroseconds / 1e6, .5);
    _last = now;
    _flock.tick(step, held: _held || _leftTilted);
    if (_turnTo case final to?) {
      _flock.tilt = Offset.lerp(_flock.tilt, to, 1 - exp(-step * 6))!;
    }
    _room.value = (_flock.time * 12).floor();
    final lands = switch (_pages[_page]) {
      _Page.podium => .8,
      _Page.crystal => .97,
      _ => 2.0,
    };
    if (_music && _pages[_page] == _Page.podium) {
      final since = _flock.since;
      for (final (i, (_, _, start, reach)) in _ScenePainter.shots.indexed) {
        if (start > since || start <= since - step) continue;
        _native.invokeMethod<void>('playSound', {
          'asset': _bangs[i % _bangs.length],
          'volume': .1 + reach * .45,
        }).ignore();
      }
    }
    if (!_landed && _flock.flown > lands) {
      _landed = true;
      HiemalHaptics.big();
    }
  }

  /// Ways to hold the card, for who doesn't want to do it by hand.
  static const _holds = [
    ('front', Offset.zero),
    ('left', Offset(-.62, .16)),
    ('right', Offset(.62, .16)),
    ('from below', Offset(.22, -.55)),
  ];

  /// Where the card is turning to; null once a finger takes over.
  Offset? _turnTo;

  /// The card stays the way it is put down, unless that is nearly straight.
  bool get _leftTilted =>
      _pages[_page] == _Page.card && _flock.tilt.distance > .14;

  void _scare(Offset finger) => _flock.scare(finger - Offset(_w / 2, _h / 2));

  void _go(int by) {
    final next = _page + by;
    if (next < 0 || next >= _pages.length) return;
    HiemalHaptics.select();
    _turnTo = null;
    final still = HiemalMotion.reduceMotion(context);
    setState(() {
      _page = next;
      _enter = _entrance();
    });
    still ? _enter.value = 1 : _enter.forward();
    _landed = false;
    if (_pages[next] == _Page.song) _songFrom = _flock.time;
    _fly(still);
    _conduct();
  }

  // --- where everybody goes -------------------------------------------------

  double get _w => _size.width;
  double get _h => _size.height;
  double get _top => _inset.top + 58;
  double get _bottom => _inset.bottom + 26;

  /// The middle of the screen is 0, so this is a height measured from the top.
  double _y(double fromTop) => fromTop - _h / 2;

  RecapTitle _titleOf(int poster) => _year.cast[poster % _year.cast.length];
  int _posterOf(RecapTitle title) => _year.cast.indexOf(title);
  int _placeOf(int poster) =>
      _podium.indexWhere((title) => _posterOf(title) == poster);

  void _fly(bool now) => _flock.fly(_formation(),
      now: now,
      wait: switch (_pages[_page]) {
        _Page.number => (i) => (i / 60).clamp(0, 1),
        _Page.scores => _scoreWait,
        // Third, second, and then the winner.
        _Page.podium => (i) => const [0.0, 1.0, .6, .2][_placeOf(i) + 1],
        _ => null,
      });

  Formation _formation() => switch (_pages[_page]) {
        _Page.cover => _orbit,
        _Page.number => _number(),
        _Page.scores => _scores(),
        _Page.podium => _onPodium,
        _Page.song => _playing,
        _Page.disagreement => _alone,
        _Page.crystal => _crystal(),
        _Page.card => _snowfall,
      };

  static double _chance(int seed) => PosterFlock.chance(seed);

  /// Far behind, coming down like snow.
  Pose _snowfall(int i, double time) {
    final deep = _chance(i * 17);
    final fall = (_chance(i * 19) + time * (.012 + .016 * (1 - deep))) % 1;
    return Pose(
      (_chance(i * 23) - .5) * _w * 2.6 + sin(time * .5 + i) * 14,
      (fall - .5) * _h * 2.5,
      z: -420 - 900 * deep,
      width: _w * .2,
      turn: sin(time * .3 + i) * .4,
      flip: time * .35 * (_chance(i * 29) - .5) + i,
      light: .24 * (1 - deep * .6),
    );
  }

  /// Seconds until a note, less than 0 once it was heard.
  double _until(YearNote note, double now) {
    final length = _song.notes.length * _beat;
    return (note.beat * _beat - now + length / 2) % length - length / 2;
  }

  Offset _noteSpot(YearNote note, double until) => Offset(until * _w * .5,
      _h * (.2 - .4 * note.step / (YearSong.steps - 1)) + _h * .01);

  /// The sheet runs past, and whoever is in the middle is heard.
  Pose _playing(int i, double time) {
    final parts = _parts[i];
    if (parts == null) return _snowfall(i, time);
    final now = time - _songFrom;
    var note = parts.first;
    var until = _until(note, now);
    for (final other in parts.skip(1)) {
      final wait = _until(other, now);
      if (wait.abs() < until.abs()) (note, until) = (other, wait);
    }
    final hit = until > 0 ? exp(-until * 22) : exp(until * 4.5);
    final spot = _noteSpot(note, until);
    return Pose(
      spot.dx,
      spot.dy - 16 * hit,
      z: 90 * hit,
      width: _w * .165 * (1 + .55 * hit),
      turn: .05 * sin(i * 2.0) * (1 - hit),
      flip: (until * .5).clamp(-.7, .7),
      light: (until > 0 ? .5 : .26) + .5 * hit,
    );
  }

  Pose _orbit(int i, double time) {
    const ring = 64;
    if (i >= ring) return _snowfall(i, time);
    final angle = i * 2.39996 + time * .26;
    final near = (cos(angle) + 1) / 2;
    final reach = _w * (.56 + .3 * _chance(i * 31));
    // Leaning, so the ones in front pass under and over the year.
    final height = ((i / ring + time * .006) % 1 - .5) * _h * 1.7;
    return Pose(
      sin(angle) * reach,
      height + (height < 0 ? -1 : 1) * near * _h * .1,
      z: cos(angle) * reach * .95 - _w * .08,
      width: _w * .24,
      turn: .08 * sin(angle * 2),
      flip: sin(angle) * .95,
      light: .28 + .72 * near,
    );
  }

  Formation _number() {
    final digits = '${_year.titles.length}'.split('').map(int.parse).toList();
    final columns = digits.length * 6 - 1;
    final cell = min(min((_w - 40) / columns, 48.0), _h * .5 / 7 / 1.5);
    final middle = _y(_top + (_h * .72 - _top) / 2);
    final spots = <Offset>[
      for (final (d, digit) in digits.indexed)
        for (var row = 0; row < 7; row++)
          for (var column = 0; column < 5; column++)
            if (pixelDigits[digit][row][column] == '1')
              Offset((d * 6 + column - (columns - 1) / 2) * cell,
                  middle + (row - 3) * cell * 1.5),
    ];
    return (i, time) {
      if (i >= spots.length) return _snowfall(i, time);
      final at = spots[i];
      final wave = sin(time * 1.5 - at.dx * .018 + at.dy * .006);
      return Pose(at.dx, at.dy,
          z: 16 * wave, width: cell - 3, flip: .22 * wave);
    };
  }

  double get _column => (_w - 40) / 10;
  double get _floor => _h - _bottom - 34;

  bool _isScored(int i) => i < _year.scored.length;

  /// How many with the same score stand under this one.
  int _rank(int i) {
    var rank = 0;
    for (var j = i - 1; j >= 0; j--) {
      if (_year.cast[j].mine != _year.cast[i].mine) break;
      rank++;
    }
    return rank;
  }

  double _scoreWait(int i) => _isScored(i)
      ? (_rank(i) / max(1, _year.withScore(_year.usual) - 1)).clamp(0, 1)
      : 0;

  Formation _scores() {
    final width = _column - 4, height = width * 1.5;
    final most = _year.withScore(_year.usual);
    final room = _floor - (_top + 150) - height;
    final step = min(height * .72, room / max(1, most - 1));
    return (i, time) {
      if (!_isScored(i)) return _snowfall(i, time);
      final score = _year.cast[i].mine, rank = _rank(i);
      return Pose(
        (score - 5.5) * _column,
        _y(_floor - height / 2 - rank * step),
        // The lower ones in front, so the top of each one shows.
        z: -rank * .6,
        width: width,
        light: score == _year.usual ? 1 : .62,
      );
    };
  }

  double get _block => (_w - 40) / 3;
  double _blockHeight(int place) =>
      (_h * const [.26, .2, .155][place]).clamp(88.0, 250.0);

  /// Second on the left, the winner in the middle.
  static const _side = [0, -1, 1];

  double _standing(int place) {
    // Never into the words above, however short the screen is.
    final room = _h - _bottom - _blockHeight(place) - 8 - (_top + 100);
    return min(_block * const [1.04, .84, .84][place], room / 1.5);
  }

  Pose _onPodium(int i, double time) {
    final place = _placeOf(i);
    if (place < 0) return _snowfall(i, time);
    final width = _standing(place);
    return Pose(
      _side[place] * _block,
      _y(_h - _bottom - _blockHeight(place) - 8 - width * .75),
      z: place == 0 ? 30 : 10,
      width: width,
      flip: sin(time * .9 + place * 2) * (place == 0 ? .2 : .12),
    );
  }

  Pose _alone(int i, double time) {
    if (i != _posterOf(_year.disagreement!)) return _snowfall(i, time);
    final width = min(_w * .5, _h * .26);
    return Pose(-_w / 2 + 24 + width / 2, _y(_h * .56),
        z: 20, width: width, turn: -.045, flip: .16 * sin(time * .8));
  }

  double get _crystalMiddle => _top + (_h - _top - _bottom - 120) / 2;

  Formation _crystal() {
    final spots = posterCrystal(
        reach: min(_w * .47, (_h - _top - _bottom - 130) / 2), seed: _seed);
    final middle = _y(_crystalMiddle);
    // The winner takes the middle, and swaps seats with whoever had it.
    final winner = _posterOf(_winner);
    return (i, time) {
      final seat = i == winner ? 0 : (i == 0 ? winner : i);
      if (seat >= spots.length) return _snowfall(i, time);
      final spot = spots[seat];
      final turn = time * .1;
      final x = spot.x * cos(turn) - spot.y * sin(turn);
      final y = spot.x * sin(turn) + spot.y * cos(turn);
      // A slow breath, from the middle out.
      final wave = sin(time * 1.4 - sqrt(x * x + y * y) * .02);
      return Pose(x, middle + y,
          z: spot.z + 12 * wave,
          width: spot.width,
          // The middle one stays upright.
          turn: seat == 0 ? 0 : spot.turn + turn,
          light: seat == 0 ? 1 : .86 + .14 * wave);
    };
  }

  // --- the screen -----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final still = HiemalMotion.reduceMotion(context);
    final page = _pages[_page];
    // The last two are held and turned; a swipe there is not a page.
    final swipes = page != _Page.crystal && page != _Page.card;
    return Theme(
      data: hiemalThemeData(hiemalColorScheme(Brightness.dark)),
      child: Builder(builder: (context) {
        final p = HiemalPalette.of(context);
        return Scaffold(
          backgroundColor: p.frost,
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) =>
                _go(details.globalPosition.dx < _w * .25 ? -1 : 1),
            onPanDown: still
                ? null
                : (details) {
                    _held = true;
                    _turnTo = null;
                    _scare(details.globalPosition);
                  },
            onPanCancel: () => _held = false,
            onPanUpdate: still
                ? null
                : (details) {
                    _scare(details.globalPosition);
                    _flock.lean(Offset(
                        details.delta.dx / _w * 2, details.delta.dy / _h * 2));
                  },
            onPanEnd: (details) {
              _held = false;
              final speed = details.velocity.pixelsPerSecond;
              if (swipes && speed.dx.abs() > max(420, speed.dy.abs() * 1.5)) {
                _go(speed.dx < 0 ? 1 : -1);
              }
            },
            child: Stack(fit: StackFit.expand, children: [
              RepaintBoundary(
                key: _scene,
                child: ColoredBox(
                  color: p.frost,
                  child: Stack(fit: StackFit.expand, children: [
                    AnimatedSwitcher(
                      duration: still ? Duration.zero : HiemalMotion.burst,
                      child: RepaintBoundary(
                        key: ValueKey(_roomOf(page)),
                        child: CustomPaint(
                          size: Size.infinite,
                          painter:
                              _RoomPainter(_room, _roomOf(page), p.snowbank),
                        ),
                      ),
                    ),
                    RepaintBoundary(
                      child: CustomPaint(
                        painter: _ScenePainter(
                          flock: _flock,
                          images: _images,
                          title: _titleOf,
                          page: page,
                          year: '${_year.year}',
                          centre: page == _Page.crystal
                              ? Offset(_w / 2, _crystalMiddle)
                              : Offset(
                                  _w / 2,
                                  _h -
                                      _bottom -
                                      _blockHeight(0) -
                                      _standing(0) * .8),
                          still: still,
                          song: page == _Page.song ? _sheet : null,
                        ),
                      ),
                    ),
                    AnimatedSwitcher(
                      duration: still ? Duration.zero : HiemalMotion.tabSwitch,
                      // Gone before the next words are there.
                      reverseDuration:
                          still ? Duration.zero : HiemalMotion.reveal,
                      transitionBuilder: (child, animation) => AnimatedBuilder(
                        animation: animation,
                        child: child,
                        builder: (context, child) {
                          final t = HiemalMotion.air.transform(animation.value);
                          final sigma = HiemalMotion.blurLarge * (1 - t);
                          return Opacity(
                            opacity: t,
                            child: ImageFiltered(
                              enabled: sigma > .1,
                              imageFilter: ui.ImageFilter.blur(
                                  sigmaX: sigma, sigmaY: sigma),
                              child: child,
                            ),
                          );
                        },
                      ),
                      layoutBuilder: (current, previous) => Stack(
                          fit: StackFit.expand,
                          children: [
                            ...previous,
                            if (current != null) current
                          ]),
                      child: KeyedSubtree(
                          key: ValueKey(_page),
                          child: switch (page) {
                            _Page.cover => _cover(p),
                            _Page.number => _finished(p),
                            _Page.scores => _given(p),
                            _Page.podium => _best(p),
                            _Page.song => _sound(p),
                            _Page.disagreement => _against(p),
                            _Page.crystal => _frozen(p),
                            _Page.card => _share(p),
                          }),
                    ),
                    // The card is signed already.
                    if (_posing && page != _Page.card)
                      Positioned(
                          top: _top - 6,
                          right: 24,
                          child: _title('hiemal', p, size: 18)),
                  ]),
                ),
              ),
              SafeArea(
                child: Align(alignment: Alignment.topCenter, child: _bar(p)),
              ),
            ]),
          ),
        );
      }),
    );
  }

  static DitherRoom _roomOf(_Page page) => switch (page) {
        _Page.podium => DitherRoom.spotlight,
        _Page.crystal => DitherRoom.halo,
        _ => DitherRoom.night,
      };

  Widget _bar(HiemalPalette p) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
        child: Row(children: [
          for (var i = 0; i < _pages.length; i++)
            Expanded(
              child: AnimatedContainer(
                duration: HiemalMotion.standard,
                height: 3,
                margin: const EdgeInsets.only(right: 5),
                decoration: BoxDecoration(
                  color: i <= _page ? p.glacier : p.rimeStrong,
                  borderRadius: HiemalShape.pill,
                ),
              ),
            ),
          if (_pages[_page] != _Page.card)
            for (final (icon, label, share) in const [
              (Icons.file_download_outlined, 'save this one', false),
              (Icons.ios_share_rounded, 'share this one', true),
            ])
              IconButton(
                tooltip: label,
                visualDensity: VisualDensity.compact,
                onPressed: _busy ? null : () => _pose(share),
                icon: Icon(icon, size: 21, color: p.glacier),
              ),
          IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(Icons.close_rounded, color: p.glacier),
          ),
        ]),
      );

  // --- pieces ---------------------------------------------------------------

  /// 0..1 while [enter] runs from [from] to [to].
  static double _at(AnimationController enter, double from, double to,
          [Curve curve = HiemalMotion.enter]) =>
      curve.transform(((enter.value - from) / (to - from)).clamp(0.0, 1.0));

  Widget _rise(Widget child, double from) {
    final enter = _enter;
    return AnimatedBuilder(
      animation: enter,
      child: child,
      builder: (context, child) {
        final t = _at(enter, from, from + .35);
        return Opacity(
          opacity: t,
          child: Transform.translate(
              offset: Offset(0, 26 * (1 - t)), child: child),
        );
      },
    );
  }

  Widget _title(String text, HiemalPalette p, {double size = 46}) => Text(
        text,
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: size,
          height: 1.05,
          fontWeight: FontWeight.w700,
          letterSpacing: -size * .035,
          color: p.glacier,
        ),
      );

  Widget _text(String text, HiemalPalette p,
          {double size = 17, bool strong = false, int? lines}) =>
      Text(
        text,
        maxLines: lines,
        overflow: lines == null ? null : TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'Geist',
          fontSize: size,
          height: 1.35,
          fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
          color: strong ? p.glacier : p.flurry,
        ),
      );

  /// Words at the top or the bottom, never taller than [height]: they shrink
  /// before they touch the posters.
  Widget _words(List<Widget> children,
          {bool low = false, double height = 120}) =>
      Positioned(
        left: 24,
        right: 24,
        top: low ? null : _top,
        bottom: low ? _bottom : null,
        height: height,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: low ? Alignment.bottomLeft : Alignment.topLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: _w - 48),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ),
      );

  Widget _hint(Widget child) =>
      Visibility.maintain(visible: !_posing, child: child);

  // --- pages ----------------------------------------------------------------

  Widget _cover(HiemalPalette p) => Stack(children: [
        // Sinks into the dark, so the words keep a plain ground.
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [p.frost.withValues(alpha: 0), p.frost],
                stops: const [.6, .9],
              ),
            ),
          ),
        ),
        _words(low: true, height: _h * .33, [
          _rise(_title('your year in anime.', p, size: 32), .35),
          const SizedBox(height: 14),
          if (_tunes.isNotEmpty)
            _hint(_rise(
                SizedBox(
                  width: _w - 48,
                  child: Row(children: [
                    for (final mood in YearMood.values) ...[
                      if (mood != YearMood.values.first)
                        const SizedBox(width: 10),
                      Expanded(child: _songTile(p, mood)),
                    ],
                  ]),
                ),
                .5)),
          const SizedBox(height: 10),
          _hint(_rise(
              SizedBox(
                width: _w - 48,
                child: Row(children: [
                  Expanded(
                      child: _text('pick a song. tap to go on', p,
                          size: 15, lines: 2)),
                  Semantics(
                    toggled: _music,
                    child: HiemalPressable(
                      semanticLabel: _music ? 'sound: on' : 'sound: off',
                      onTap: _switchMusic,
                      borderRadius: HiemalShape.pill,
                      child: SizedBox.square(
                        dimension: 48,
                        child: Icon(
                            _music
                                ? Icons.volume_up_rounded
                                : Icons.volume_off_rounded,
                            size: 22,
                            color: p.glacier),
                      ),
                    ),
                  ),
                ]),
              ),
              .65)),
        ]),
      ]);

  /// The one that suits the year is picked already. After this page it stays.
  Widget _songTile(HiemalPalette p, YearMood mood) {
    final picked = mood == _mood && _music;
    final ink = picked ? p.frost : p.glacier;
    return Semantics(
      selected: picked,
      child: HiemalPressable(
        semanticLabel: 'song: ${mood.name}',
        borderRadius: HiemalShape.card,
        onTap: () => _pickMood(mood),
        child: AnimatedContainer(
          duration: HiemalMotion.standard,
          height: 96,
          decoration: BoxDecoration(
            color: picked ? p.glacier : p.drift.withValues(alpha: .8),
            borderRadius: HiemalShape.card,
            border: Border.all(color: picked ? p.glacier : p.rimeStrong),
          ),
          child: ExcludeSemantics(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  _tunes[mood]!.icon,
                  height: 42,
                  color: ink,
                  errorBuilder: (_, __, ___) =>
                      Icon(Icons.music_note_rounded, size: 34, color: ink),
                ),
                const SizedBox(height: 6),
                Text(mood.name,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                    style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: ink)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _finished(HiemalPalette p) => Stack(children: [
        _words(low: true, height: _h * .27, [
          _rise(
              Semantics(
                  label: '${_year.titles.length}',
                  child: _title('anime.', p, size: 60)),
              .4),
          const SizedBox(height: 8),
          _rise(
              _text(
                  '${_year.finished == _year.titles.length ? '' : '${_year.finished} finished. '}'
                  '${_count(_year.episodes)} episodes. '
                  '${_time(_year.hours)} of your life.',
                  p),
              .55),
          if (_year.unsure.isNotEmpty) ...[
            const SizedBox(height: 12),
            _hint(_rise(
                HiemalPressable(
                  borderRadius: HiemalShape.pill,
                  onTap: _addMissing,
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    decoration: BoxDecoration(
                        borderRadius: HiemalShape.pill,
                        border: Border.all(color: p.rimeStrong)),
                    child: Center(
                        widthFactor: 1,
                        child: _text('something missing?', p, size: 15)),
                  ),
                ),
                .8)),
          ],
        ]),
      ]);

  /// Some are finished without a date. Only one person knows about those.
  Future<void> _addMissing() async {
    final before = await YearRecap.picked(_year.year);
    if (!mounted) return;
    final picked = await showModalBottomSheet<Set<int>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: HiemalPalette.dark.drift,
      builder: (context) =>
          _MissingSheet(year: _year.year, titles: _year.unsure, picked: before),
    );
    if (picked == null || !mounted) return;
    await YearRecap.pick(_year.year, picked);
    final next = _year.including(picked);
    if (next == null || !mounted) return;
    // Everything is worked out anew, and this page counts again.
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<YearRecap>(
        transitionDuration: HiemalMotion.standard,
        pageBuilder: (_, __, ___) =>
            YearRecapScreen(recap: next, name: widget.name, page: _page),
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
      result: next,
    );
  }

  Widget _given(HiemalPalette p) {
    final tens = _year.withScore(10);
    final averages = _year.averages;
    final more = averages == null ? 0.0 : averages.$1 - averages.$2;
    final manner = more > .4
        ? "you're kinder than most"
        : more < -.4
            ? "you're hard to please"
            : 'you and everyone else agree';
    return Stack(children: [
      _words([
        _rise(
            _title(tens >= 3 ? '$tens tens.' : 'mostly ${_year.usual}s.', p,
                size: 52),
            .05),
        const SizedBox(height: 8),
        if (averages != null)
          _rise(
              _text(
                  'the scores you gave. $manner: '
                  '${averages.$1.toStringAsFixed(1)} on average, '
                  'they say ${averages.$2.toStringAsFixed(1)}.',
                  p),
              .2),
      ]),
      for (var score = 1; score <= 10; score++)
        Positioned(
          left: 20 + (score - 1) * _column,
          width: _column,
          top: _floor + 8,
          height: 20,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: _text('$score\u2605', p,
                size: 14, strong: score == _year.usual),
          ),
        ),
    ]);
  }

  Widget _best(HiemalPalette p) {
    final tens = _year.withScore(10);
    return Stack(children: [
      _words(height: 92, [
        _rise(_title('the podium.', p), .05),
        const SizedBox(height: 6),
        _hint(_rise(
            _text(
                tens > 3
                    ? '$tens tens. tap one to decide who stands here.'
                    : 'tap one to change it.',
                p,
                size: 15),
            .2)),
      ]),
      for (var place = 0; place < 3; place++)
        Positioned(
          left: _w / 2 + (_side[place] - .5) * _block + 3,
          width: _block - 6,
          bottom: _bottom,
          height: _blockHeight(place) + 8 + _standing(place) * 1.5,
          child: Semantics(
            button: true,
            label: '${place + 1}. ${_podium[place].title}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _choose(place),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: _step(p, place, _enter),
              ),
            ),
          ),
        ),
    ]);
  }

  /// A block of ice that grows out of the ground.
  Widget _step(HiemalPalette p, int place, AnimationController enter) =>
      AnimatedBuilder(
        animation: enter,
        builder: (context, child) => SizedBox(
          height: _blockHeight(place) * _at(enter, .08 * (2 - place), .5),
          width: double.infinity,
          child: child,
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [p.rimeStrong, p.snowbank.withValues(alpha: .35)],
              ),
            ),
            child: OverflowBox(
              alignment: Alignment.topCenter,
              minHeight: 0,
              maxHeight: _blockHeight(place),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 14, 8, 6),
                child: MediaQuery.withNoTextScaling(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('${place + 1}',
                        style: TextStyle(
                            fontFamily: 'PressStart2P',
                            fontSize: place == 0 ? 30 : 22,
                            height: 1,
                            color: place == 0 ? p.glacier : p.flurry)),
                    const SizedBox(height: 10),
                    Flexible(
                      child: Text(_podium[place].title,
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontFamily: 'Geist',
                              fontSize: 12,
                              height: 1.25,
                              fontWeight: FontWeight.w600,
                              color: p.glacier)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );

  Future<void> _choose(int place) async {
    HiemalHaptics.tap();
    final picked = await showModalBottomSheet<RecapTitle>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: HiemalPalette.dark.drift,
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: _h * .66),
        child: GridView.builder(
          shrinkWrap: true,
          padding: const EdgeInsets.all(20),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 100,
              childAspectRatio: 2 / 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8),
          itemCount: min(_posters, _year.scored.length),
          itemBuilder: (context, i) => HiemalPressable(
            semanticLabel: _year.scored[i].title,
            onTap: () => Navigator.of(context).pop(_year.scored[i]),
            child: Opacity(
              opacity: _podium.contains(_year.scored[i]) ? .35 : 1,
              child: _Poster(_year.scored[i].poster),
            ),
          ),
        ),
      ),
    );
    if (picked == null || !mounted || picked == _podium[place]) return;
    final already = _podium.indexOf(picked);
    setState(() {
      _podium = [..._podium];
      if (already >= 0) _podium[already] = _podium[place];
      _podium[place] = picked;
    });
    _landed = false;
    _fly(HiemalMotion.reduceMotion(context));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        _podiumKey, [for (final title in _podium) '${title.id}']);
  }

  /// Lines to read from, and a small firework for every note.
  void _sheet(Canvas canvas, Size size) {
    const p = HiemalPalette.dark;
    final middle = size.center(Offset.zero);
    final line = Paint()..color = p.glacier.withValues(alpha: .13);
    for (var i = 0; i < 5; i++) {
      final y = middle.dy + _h * (.21 - .1 * i);
      canvas.drawRect(Rect.fromLTWH(0, y.roundToDouble(), size.width, 1), line);
    }
    final now = _flock.time - _songFrom;
    for (final note in _song.notes) {
      final since = -_until(note, now);
      if (since < 0 || since > .9) continue;
      paintHanabi(
        canvas,
        from: middle,
        at: middle + _noteSpot(note, 0),
        // Without the way up.
        t: .3 + since * .77,
        reach: _w * (.1 + .012 * note.step),
        color: p.glacier,
        pixel: 3,
        turn: note.beat * 1.0,
      );
    }
  }

  /// Whoever was heard last.
  RecapTitle get _singing {
    final now = _flock.time - _songFrom;
    var last = _song.notes.first;
    var best = double.infinity;
    for (final note in _song.notes) {
      final since = -_until(note, now);
      if (since >= 0 && since < best) (last, best) = (note, since);
    }
    return _titleOf(last.poster);
  }

  Future<void> _play() async {
    _inTime?.cancel();
    _inTime = null;
    await Navigator.of(context).push(PageRouteBuilder<void>(
      transitionDuration: HiemalMotion.tabSwitch,
      pageBuilder: (_, __, ___) => YearGameScreen(
        recap: _year,
        images: _images,
        bpm: _tune?.bpm ?? 100,
        chorus: _tune?.chorus ?? 0,
        music: _music && _loaded,
      ),
      transitionsBuilder: (_, animation, __, child) =>
          FadeTransition(opacity: animation, child: child),
    ));
    if (mounted) await _conduct();
  }

  Widget _sound(HiemalPalette p) {
    final tune = _tune;
    return Stack(children: [
      _words([
        _rise(_title('it sounded\nlike ${_mood.name}.', p, size: 44), .05),
      ]),
      _words(low: true, height: _h * .2, [
        _rise(
            AnimatedBuilder(
              animation: _flock,
              builder: (context, _) => SizedBox(
                width: _w - 48,
                child: _text(_singing.title, p, strong: true, lines: 1),
              ),
            ),
            .3),
        if (tune != null && tune.title.isNotEmpty) ...[
          const SizedBox(height: 6),
          _rise(
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: tune.link.isEmpty
                    ? null
                    : () =>
                        launchURLWithConfirmation(tune.link, context: context),
                child: _text('${tune.title}, ${tune.artist}', p,
                    size: 15, lines: 1),
              ),
              .4),
        ],
        const SizedBox(height: 14),
        _hint(_rise(
            HiemalPressable(
              borderRadius: HiemalShape.pill,
              onTap: _play,
              child: Container(
                height: 54,
                padding: const EdgeInsets.symmetric(horizontal: 26),
                decoration: BoxDecoration(
                    color: p.glacier, borderRadius: HiemalShape.pill),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.play_arrow_rounded, color: p.frost, size: 24),
                  const SizedBox(width: 8),
                  Flexible(
                      child: Text('play your year',
                          maxLines: 1,
                          overflow: TextOverflow.fade,
                          softWrap: false,
                          style: TextStyle(
                              fontFamily: 'Geist',
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: p.frost))),
                ]),
              ),
            ),
            .6)),
      ]),
    ]);
  }

  Widget _against(HiemalPalette p) {
    final it = _year.disagreement!;
    final width = min(_w * .5, _h * .26);
    Widget score(String who, String value, double size, double from) => _rise(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _text(who, p, size: 14),
          _title(value, p, size: size),
        ]),
        from);
    return Stack(children: [
      _words([
        _rise(
            _title(
                it.mine > it.mean
                    ? "you saw something\nthey didn't."
                    : 'everyone else\nliked it.',
                p,
                size: 38),
            .05),
      ]),
      Positioned(
        left: 24 + width + 26,
        right: 20,
        top: _h * .56 - width * .75,
        height: width * 1.5,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                score('everyone', it.mean.toStringAsFixed(1), 36, .35),
                const SizedBox(height: 14),
                score('you', '${it.mine}', 92, .5),
              ]),
        ),
      ),
      _words(low: true, height: _h * .1, [
        _rise(_text(it.title, p, strong: true, lines: 2), .4),
      ]),
    ]);
  }

  Widget _frozen(HiemalPalette p) => Stack(children: [
        _words(low: true, height: 104, [
          _rise(_title('all of it, frozen.', p, size: 34), .5),
          const SizedBox(height: 6),
          _hint(_rise(_text('turn it with your finger.', p), .65)),
        ]),
      ]);

  Widget _share(HiemalPalette p) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 58, 24, 26),
          child: Column(children: [
            Expanded(
              child: Transform.translate(
                // In the middle, once the buttons are gone.
                offset: Offset(0, _posing ? 44 : 0),
                child: Center(child: FittedBox(child: _foil(p, _enter))),
              ),
            ),
            const SizedBox(height: 10),
            _hint(_rise(
                _text('tilt it. it is saved the way you leave it.', p,
                    size: 14, lines: 1),
                .6)),
            if (!HiemalMotion.reduceMotion(context))
              _hint(_rise(
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final (label, tilt) in _holds) _hold(p, label, tilt),
                    ],
                  ),
                  .5)),
            const SizedBox(height: 6),
            _hint(_rise(
                Row(children: [
                  Expanded(
                      child: _button(p, 'share', true, () => _export(true))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _button(p, 'save', false, () => _export(false))),
                ]),
                .45)),
          ]),
        ),
      );

  Widget _hold(HiemalPalette p, String label, Offset tilt) => HiemalPressable(
        semanticLabel: 'hold it $label',
        borderRadius: HiemalShape.pill,
        onTap: () => _turnTo = tilt,
        child: SizedBox(
          width: 56,
          height: 48,
          child: Center(
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, -.012)
                ..rotateY(tilt.dx * 1.2)
                ..rotateX(-tilt.dy * 1.2),
              child: Container(
                width: 19,
                height: 32,
                decoration: BoxDecoration(
                  color: p.glacier.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: p.glacier, width: 1.5),
                ),
              ),
            ),
          ),
        ),
      );

  /// The card turns over once, then follows the finger. The shine is only for
  /// the hand: it isn't in the picture that gets shared.
  Widget _foil(HiemalPalette p, AnimationController enter) => AnimatedBuilder(
        animation: Listenable.merge([_flock, enter]),
        child: RepaintBoundary(
          key: _card,
          child: YearRecapCard(
            recap: _year,
            name: widget.name,
            podium: _podium,
            images: _images,
            seed: _seed,
          ),
        ),
        builder: (context, child) {
          final open = _at(enter, 0, .75, Curves.easeOutCubic);
          final turn = (1 - open) * pi;
          final idle = _flock.time;
          final tilt = HiemalMotion.reduceMotion(context)
              ? Offset.zero
              : _flock.tilt +
                  Offset(sin(idle * .7) * .1, cos(idle * .9) * .07) * open;
          return Transform(
            alignment: Alignment.center,
            // The near side comes closer: room for it, or it is cut off.
            transform: Matrix4.diagonal3Values(
                1 - .14 * tilt.distance, 1 - .14 * tilt.distance, 1)
              ..setEntry(3, 2, -.0011)
              ..rotateY(turn + tilt.dx * .75)
              ..rotateX(-tilt.dy * .75),
            child: ClipRRect(
              borderRadius: HiemalShape.card,
              child: CustomPaint(
                foregroundPainter: _Shine(tilt, back: turn > pi / 2),
                child: child,
              ),
            ),
          );
        },
      );

  Widget _button(
          HiemalPalette p, String label, bool strong, VoidCallback onTap) =>
      HiemalPressable(
        onTap: _busy ? null : onTap,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: strong ? p.glacier : p.snowbank,
            borderRadius: HiemalShape.pill,
          ),
          child: Text(label,
              style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: strong ? p.frost : p.glacier,
              )),
        ),
      );

  /// Any page can be kept, not only the last one.
  Future<void> _pose(bool share) async {
    HiemalHaptics.change();
    setState(() {
      _busy = true;
      _posing = true;
    });
    await WidgetsBinding.instance.endOfFrame;
    final picture = HiemalShareImage.export(_scene,
        name: '${_year.year}_${_pages[_page].name}', share: share);
    // The hints can come back as soon as the picture is taken.
    await Future<void>.delayed(HiemalMotion.standard);
    if (mounted) setState(() => _posing = false);
    await picture;
    if (mounted) setState(() => _busy = false);
  }

  /// Straight, the card fills the picture. Tilted, it is kept as it is seen.
  Future<void> _export(bool share) async {
    if (_leftTilted) return _pose(share);
    setState(() => _busy = true);
    await HiemalShareImage.export(_card, name: '${_year.year}', share: share);
    if (mounted) setState(() => _busy = false);
  }
}

class _RoomPainter extends CustomPainter {
  _RoomPainter(this.frame, this.room, this.color) : super(repaint: frame);

  final ValueNotifier<int> frame;
  final DitherRoom room;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => paintDither(canvas, size,
      color: Color.lerp(color, Colors.white, .16)!,
      light: (x, y) => room.at(x, y, frame.value / 12));

  @override
  bool shouldRepaint(_RoomPainter old) =>
      old.room != room || old.color != color;
}

class _ScenePainter extends CustomPainter {
  _ScenePainter({
    required this.flock,
    required this.images,
    required this.title,
    required this.page,
    required this.year,
    required this.centre,
    required this.still,
    this.song,
  }) : super(repaint: Listenable.merge([flock, images]));

  final void Function(Canvas canvas, Size size)? song;

  final PosterFlock flock;
  final PosterImages images;
  final RecapTitle Function(int poster) title;
  final _Page page;
  final String year;
  final Offset centre;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    if (page == _Page.podium && !still) _fireworks(canvas, size);
    song?.call(canvas, size);
    if (page == _Page.crystal && !still) _freeze(canvas, size);
    paintPosters(
      canvas,
      size,
      poses: flock.poses(),
      image: (i) => images[title(i).poster],
      tilt: flock.tilt,
      between: page == _Page.cover ? (canvas) => _numerals(canvas, size) : null,
    );
  }

  /// The year stands in the middle of the ring: some pass behind it, some in
  /// front.
  void _numerals(Canvas canvas, Size size) {
    final arrive = still
        ? 1.0
        : HiemalMotion.enter.transform((flock.since / 1.6).clamp(0.0, 1.0));
    final words = TextPainter(
      textDirection: ui.TextDirection.ltr,
      text: TextSpan(
          text: year,
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 100,
            height: 1,
            fontWeight: FontWeight.w700,
            letterSpacing: -6,
            color: HiemalPalette.dark.glacier.withValues(alpha: arrive),
          )),
    )..layout();
    canvas
      ..save()
      ..translate(size.width / 2 + flock.tilt.dx * 20,
          size.height * .47 + flock.tilt.dy * 20)
      ..scale((size.width - 36) / words.width * (1.25 - .25 * arrive));
    words.paint(canvas, Offset(-words.width / 2 - 2, -words.height / 2));
    canvas.restore();
    words.dispose();
  }

  /// The moment the last piece is in, it sends out two crystals of light.
  void _freeze(Canvas canvas, Size size) {
    for (final (late, reach, turn) in const [
      (1.7, .62, .52),
      (1.95, .8, 0.0)
    ]) {
      paintHanabi(canvas,
          from: centre,
          at: centre,
          // Already in the sky: only the part where it opens.
          t: .3 + (flock.since - late) / 1.6 * .7,
          reach: size.width * reach,
          color: HiemalPalette.dark.glacier,
          pixel: 5,
          turn: turn);
    }
  }

  /// For whoever just won.
  static const shots = [
    (-.3, -.34, 1.55, .3),
    (.32, -.26, 1.8, .26),
    (.02, -.52, 2.1, .36),
    (-.36, -.1, 2.7, .22),
    (.36, -.46, 3.0, .28),
  ];

  void _fireworks(Canvas canvas, Size size) {
    for (final (x, y, start, reach) in shots) {
      paintHanabi(canvas,
          from: Offset(centre.dx, size.height),
          at: centre + Offset(x * size.width, y * size.width),
          t: (flock.since - start) / 1.9,
          reach: reach * size.width * .72,
          color: HiemalPalette.dark.glacier,
          pixel: 4,
          turn: start);
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.page != page || old.centre != centre || old.still != still;
}

/// Light running over a card as it tilts, and its back while it turns.
class _Shine extends CustomPainter {
  const _Shine(this.tilt, {required this.back});

  final Offset tilt;
  final bool back;

  @override
  void paint(Canvas canvas, Size size) {
    const p = HiemalPalette.dark;
    final box = Offset.zero & size;
    if (back) {
      canvas.drawRect(box, Paint()..color = p.snowbank);
      paintFlake(canvas, box.center, size.width * .26, p.glacier, 5);
      return;
    }
    final strength = (tilt.distance * .5).clamp(.05, .3);
    final at = tilt.dx * 1.6 + tilt.dy * .8;
    canvas.drawRect(
        box,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = LinearGradient(
            begin: Alignment(-1 + at * 2, -1),
            end: Alignment(1 + at * 2, 1),
            colors: [
              for (final light in const [0.0, .12, 1.0, .2, .55, 0.0])
                Colors.white.withValues(alpha: light * strength),
            ],
            stops: const [.3, .42, .5, .55, .6, .72],
          ).createShader(box));
    canvas.drawRRect(
        HiemalShape.card.toRRect(box).deflate(.75),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = p.glacier.withValues(alpha: .1 + strength * .6));
  }

  @override
  bool shouldRepaint(_Shine old) => old.tilt != tilt || old.back != back;
}

/// The picture people keep: 9:16, so it fills a story. Their year as a snow
/// crystal, every piece of it a poster.
class YearRecapCard extends StatelessWidget {
  const YearRecapCard({
    super.key,
    required this.recap,
    required this.name,
    required this.podium,
    required this.images,
    required this.seed,
  });

  final YearRecap recap;
  final String name;
  final List<RecapTitle> podium;
  final PosterImages images;
  final int seed;

  @override
  Widget build(BuildContext context) {
    const p = HiemalPalette.dark;
    TextStyle geist(double size, FontWeight weight, Color color) => TextStyle(
        fontFamily: 'Geist',
        fontSize: size,
        height: 1.3,
        fontWeight: weight,
        color: color);
    TextStyle poppins(double size) => TextStyle(
        fontFamily: 'Poppins',
        fontSize: size,
        height: 1,
        fontWeight: FontWeight.w700,
        letterSpacing: -size * .045,
        color: p.glacier);
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: 360,
        height: 640,
        color: p.frost,
        child: Stack(children: [
          Positioned.fill(
            child: CustomPaint(
                painter: _RoomPainter(
                    ValueNotifier(0), DitherRoom.halo, p.snowbank)),
          ),
          // The words need a quiet place.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 270,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [p.frost.withValues(alpha: 0), p.frost],
                  stops: const [0, .4],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            // Instagram shows the middle 4:5 of a tall picture in a chat: the
            // whole crystal and the year have to be in it.
            top: 98,
            height: 340,
            child: CustomPaint(
                painter: _CrystalPainter(images, recap.cast,
                    podium.isEmpty ? recap.cast.first : podium.first, seed)),
          ),
          Positioned(
            left: 24,
            right: 24,
            top: 22,
            child: Row(children: [
              Expanded(
                child: Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: geist(15, FontWeight.w700, p.glacier)),
              ),
              Text('hiemal', style: poppins(16)),
            ]),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('${recap.year}', style: poppins(74)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: Text(
                          '${_count(recap.titles.length)} anime\n'
                          '${_count(recap.episodes)} episodes\n'
                          '${_time(recap.hours)}',
                          style: geist(12.5, FontWeight.w600, p.flurry)),
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                for (final (place, title) in podium.indexed)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(children: [
                      SizedBox(
                        width: 22,
                        child: Text('${place + 1}',
                            style: TextStyle(
                                fontFamily: 'PressStart2P',
                                fontSize: 11,
                                height: 1,
                                color: place == 0 ? p.glacier : p.flurry)),
                      ),
                      Expanded(
                        child: Text(title.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: geist(14, FontWeight.w600,
                                place == 0 ? p.glacier : p.flurry)),
                      ),
                    ]),
                  ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

class _CrystalPainter extends CustomPainter {
  _CrystalPainter(this.images, this.cast, this.winner, this.seed)
      : super(repaint: images);

  final PosterImages images;
  final List<RecapTitle> cast;
  final RecapTitle winner;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final rest = [...cast]..remove(winner);
    if (rest.isEmpty) rest.add(winner);
    paintPosters(
      canvas,
      size,
      poses: posterCrystal(reach: size.shortestSide * .485, seed: seed),
      image: (i) =>
          images[(i == 0 ? winner : rest[(i - 1) % rest.length]).poster],
    );
  }

  @override
  bool shouldRepaint(_CrystalPainter old) =>
      old.winner != winner || old.cast != cast || old.seed != seed;
}

class _Poster extends StatelessWidget {
  const _Poster(this.url, {this.width, this.height, this.radius = 10});

  final String? url;
  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final blank = ColoredBox(color: HiemalPalette.dark.snowbank);
    final pixels =
        ((width ?? 240) * MediaQuery.devicePixelRatioOf(context)).ceil();
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: url == null
            ? blank
            : CachedNetworkImage(
                imageUrl: url!,
                memCacheWidth: pixels.clamp(48, 720),
                fit: BoxFit.cover,
                fadeInDuration: HiemalMotion.reveal,
                placeholder: (_, __) => blank,
                errorWidget: (_, __, ___) => blank,
              ),
      ),
    );
  }
}

/// Everything finished without a date, to tap what was watched this year.
class _MissingSheet extends StatefulWidget {
  const _MissingSheet(
      {required this.year, required this.titles, required this.picked});

  final int year;
  final List<RecapTitle> titles;
  final Set<int> picked;

  @override
  State<_MissingSheet> createState() => _MissingSheetState();
}

class _MissingSheetState extends State<_MissingSheet> {
  late final _picked = {...widget.picked};

  @override
  Widget build(BuildContext context) {
    const p = HiemalPalette.dark;
    return Theme(
      data: hiemalThemeData(hiemalColorScheme(Brightness.dark)),
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
            child: Text(
              'nobody wrote down when you finished these. '
              'tap the ones from ${widget.year}.',
              style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 16,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: p.glacier),
            ),
          ),
          Flexible(
            child: GridView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.all(20),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 100,
                  childAspectRatio: 2 / 3,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8),
              itemCount: widget.titles.length,
              itemBuilder: (context, i) {
                final title = widget.titles[i];
                final on = _picked.contains(title.id);
                return Semantics(
                  selected: on,
                  child: HiemalPressable(
                    semanticLabel: title.title,
                    onTap: () => setState(() =>
                        on ? _picked.remove(title.id) : _picked.add(title.id)),
                    child: Stack(fit: StackFit.expand, children: [
                      AnimatedOpacity(
                        duration: HiemalMotion.standard,
                        opacity: on ? 1 : .45,
                        child: _Poster(title.poster),
                      ),
                      if (on)
                        Align(
                          alignment: Alignment.bottomRight,
                          child: Container(
                            margin: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                                color: p.glacier, shape: BoxShape.circle),
                            child: Icon(Icons.check_rounded,
                                size: 20, color: p.frost),
                          ),
                        ),
                    ]),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: HiemalPressable(
                borderRadius: HiemalShape.pill,
                onTap: () => Navigator.of(context).pop(_picked),
                child: Container(
                  height: 54,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      color: p.glacier, borderRadius: HiemalShape.pill),
                  child: Text(
                    _picked.isEmpty ? 'none of them' : 'add ${_picked.length}',
                    style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: p.frost),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The way in, on the profile, around new year.
class YearRecapDoor extends StatefulWidget {
  const YearRecapDoor({super.key, required this.recap, required this.name});

  final YearRecap recap;
  final String name;

  @override
  State<YearRecapDoor> createState() => _YearRecapDoorState();
}

class _YearRecapDoorState extends State<YearRecapDoor> {
  late YearRecap recap = widget.recap;

  @override
  void didUpdateWidget(YearRecapDoor old) {
    super.didUpdateWidget(old);
    if (old.recap != widget.recap) recap = widget.recap;
  }

  Future<void> _open() async {
    final changed = await Navigator.of(context).push(
        MaterialPageRoute<YearRecap>(
            builder: (_) => YearRecapScreen(recap: recap, name: widget.name)));
    if (changed != null && mounted) setState(() => recap = changed);
  }

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    final posters = recap.cast.take(3).toList().reversed.toList();
    return HiemalPressable(
      borderRadius: HiemalShape.card,
      semanticLabel: 'your ${recap.year}',
      onTap: _open,
      child: Container(
        height: 128,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: p.drift,
          borderRadius: HiemalShape.card,
          border: Border.all(color: p.rime),
        ),
        child: Stack(children: [
          Positioned.fill(
            child: CustomPaint(
                painter:
                    _RoomPainter(ValueNotifier(0), DitherRoom.night, p.drift)),
          ),
          for (final (i, title) in posters.indexed)
            PositionedDirectional(
              end: 18.0 + (posters.length - 1 - i) * 44,
              top: 18.0 + (posters.length - 1 - i) * 7,
              child: Transform.rotate(
                angle: .1 - .1 * (posters.length - 1 - i),
                child:
                    _Poster(title.poster, width: 80, height: 120, radius: 12),
              ),
            ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 190, 0),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('your ${recap.year}',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 26,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.9,
                          color: p.glacier,
                        )),
                  ),
                  const SizedBox(height: 4),
                  Text('${recap.titles.length} anime later',
                      maxLines: 2,
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: p.flurry,
                      )),
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

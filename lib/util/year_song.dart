import 'dart:math';
import 'dart:typed_data';

/// One note, and the poster that plays it.
class YearNote {
  const YearNote(this.poster, this.at, this.step);

  final int poster;

  /// Seconds from the start of the song.
  final double at;

  /// 0 is the lowest it goes, [YearSong.steps] - 1 the highest.
  final int step;
}

/// What a year of anime sounds like, composed on the device from the list:
/// the shows play in the order they were finished, and loved ones go higher.
/// The same year is always the same song.
class YearSong {
  YearSong._(this.seed, this.notes);

  /// [loved] is one number per show, in the order they were finished; only how
  /// they compare matters. [poster] says who plays the nth show the kth time.
  factory YearSong.of(
    List<double> loved, {
    required int seed,
    required int Function(int show, int time) poster,
  }) {
    final chance = Random(seed);
    // A bar of eighths each: the second half answers the first.
    final rhythms = [..._rhythms]..shuffle(chance);
    final slots = [
      for (var bar = 0; bar < bars; bar++)
        for (final eighth in bar % 8 == 7
            ? const [0, 4]
            : rhythms[const [0, 1, 0, 2][bar % 4]])
          bar * 8 + eighth,
    ];
    final notes = <YearNote>[];
    var last = steps ~/ 2;
    for (final (k, slot) in slots.indexed) {
      final show = loved.length >= slots.length
          ? k * loved.length ~/ slots.length
          : k % loved.length;
      final below = loved.where((other) => other < loved[show]).length;
      final same = loved.where((other) => other == loved[show]).length;
      final place = (below + same / 2) / loved.length;
      var step = (place * (steps - 1) + chance.nextDouble() * 2 - 1).round();
      // Nobody can sing a jump over the whole scale.
      step = step.clamp(max(0, last - 5), min(steps - 1, last + 5));
      if (slot % 4 == 0) step = _onChord(step, _chords[slot ~/ 8]);
      if (k == slots.length - 1) step = 5;
      last = step;
      notes
          .add(YearNote(poster(show, k ~/ loved.length), slot * _eighth, step));
    }
    return YearSong._(seed, notes);
  }

  /// The same for the same song. The 1 goes up when the sound changes.
  late final String name =
      '1_${notes.fold(seed % 6, (sum, note) => (sum * 31 + note.poster * 11 + note.step + (note.at * 100).round()) & 0x3fffffff)}';

  final int seed;
  final List<YearNote> notes;

  static const steps = 11;
  static const bars = 16;
  static const rate = 32000;
  static const _eighth = 60 / 116 / 2;

  /// Seconds until it starts again.
  static const length = bars * 8 * _eighth;

  static const _rhythms = [
    [0, 3, 6],
    [0, 2, 3, 5, 6],
    [0, 1, 2, 4, 6],
    [0, 3, 4, 6, 7],
    [0, 2, 4, 5, 6],
  ];

  /// The chords half of all openings are built on: IV V iii vi. Semitones
  /// above C, the bass first.
  static const _chords = [
    [5, 9, 12, 16], [7, 11, 14, 19], [4, 7, 11, 14], [9, 12, 16, 19], //
    [5, 9, 12, 16], [7, 11, 14, 19], [0, 7, 12, 16], [0, 7, 11, 16], //
    [5, 9, 12, 16], [7, 11, 14, 19], [4, 7, 11, 14], [9, 12, 16, 19], //
    [2, 9, 12, 17], [7, 11, 14, 19], [0, 7, 12, 16], [0, 7, 12, 16], //
  ];

  /// Five notes that never fight each other.
  static const _scale = [0, 2, 4, 7, 9];
  static int _semitone(int step) => 12 * (step ~/ 5) + _scale[step % 5];

  static int _onChord(int step, List<int> chord) {
    for (final by in const [0, 1, -1, 2, -2]) {
      final near = step + by;
      if (near < 0 || near >= steps) continue;
      if (chord.any((note) => (note - _semitone(near)) % 12 == 0)) return near;
    }
    return step;
  }

  /// Both parts, as 16 bit stereo: a calm one, and the whole song. They are
  /// equally long and in time with each other.
  ({Uint8List calm, Uint8List song}) render() {
    final count = (length * rate).round();
    final key = seed % 6 - 3;
    double hertz(int semitone) =>
        261.626 * pow(2, (semitone + key) / 12).toDouble();
    final pad = _Tape(count), bells = _Tape(count);
    final lead = _Tape(count), low = _Tape(count);
    for (var bar = 0; bar < bars; bar++) {
      final chord = _chords[bar];
      final at = bar * 8 * _eighth;
      for (final (i, note) in chord.skip(1).indexed) {
        for (final side in const [-1, 1]) {
          pad.hold(at, 8 * _eighth, hertz(note - 12) * (1 + side * .0022), .075,
              side * (.35 + i * .2));
        }
      }
      // A music box, going up the chord and back.
      for (final (i, place) in const [0, 1, 2, 3, 2, 1, 2, 3].indexed) {
        bells.ring(at + i * _eighth, hertz(chord[place] + 12),
            i.isEven ? .085 : .06, (i % 4 - 1.5) * .4, .9);
      }
      for (final (eighth, long) in const [(0, 3), (3, 3), (6, 2)]) {
        low.pluck(at + eighth * _eighth, long * _eighth,
            hertz(chord.first - 24), .34);
      }
      for (var beat = 0; beat < 4; beat++) {
        low.kick(at + beat * 2 * _eighth, beat == 0 ? .62 : .5);
        if (beat.isOdd) low.noise(at + beat * 2 * _eighth, .16, .11, bar);
        low.noise(at + (beat * 2 + 1) * _eighth, .055, .035, bar * 4 + beat);
      }
    }
    for (final note in notes) {
      lead.ring(note.at, hertz(_semitone(note.step) + 12), .3,
          (note.step / (steps - 1) - .5) * .7, 1.5,
          bright: true);
    }
    bells.echo(3 * _eighth, .38);
    lead.echo(3 * _eighth, .34);
    return (
      calm: _Tape.mix([(pad, .6), (bells, 1.9)], .5),
      song: _Tape.mix(
          [(pad..duck(2 * _eighth), .75), (bells, .8), (lead, 1), (low, 1)],
          .82),
    );
  }
}

/// A loop being recorded: what rings past the end is heard at the start.
class _Tape {
  _Tape(this.count)
      : left = Float64List(count),
        right = Float64List(count);

  final int count;
  final Float64List left, right;
  static const _rate = YearSong.rate;

  void _play(
      double at, double long, double pan, double Function(double t) wave) {
    final from = (at * _rate).round();
    final l = sqrt((1 - pan) / 2), r = sqrt((1 + pan) / 2);
    for (var i = 0, n = (long * _rate).round(); i < n; i++) {
      final sound = wave(i / _rate);
      final spot = (from + i) % count;
      left[spot] += sound * l;
      right[spot] += sound * r;
    }
  }

  /// Fading sines, each worked out from its last two samples: a phone has to
  /// make the whole song in a moment. [parts] are hertz, loudness and how fast
  /// it fades.
  void _tones(double at, double long, double pan, double loud, double attack,
      double release, List<(double, double, double)> parts) {
    final n = (long * _rate).round();
    final sound = Float64List(n);
    for (final (hertz, part, fades) in parts) {
      final turn = 2 * pi * hertz / _rate, less = exp(-fades / _rate);
      final a = 2 * cos(turn) * less, b = less * less;
      var before = 0.0, now = part * loud * less * sin(turn);
      for (var i = 1; i < n; i++) {
        sound[i] += now;
        final next = a * now - b * before;
        before = now;
        now = next;
      }
    }
    final rise = (attack * _rate).round(), fall = (release * _rate).round();
    final l = sqrt((1 - pan) / 2), r = sqrt((1 + pan) / 2);
    var spot = (at * _rate).round() % count;
    for (var i = 0; i < n; i++) {
      var now = sound[i];
      if (i < rise) now *= i / rise;
      if (n - i < fall) now *= (n - i) / fall;
      left[spot] += now * l;
      right[spot] += now * r;
      if (++spot == count) spot = 0;
    }
  }

  /// Struck metal: the high parts die first.
  void ring(double at, double hertz, double loud, double pan, double long,
          {bool bright = false}) =>
      _tones(at, long, pan, loud, .004, .05, [
        (hertz, 1, 3.4),
        (hertz * 2, .34, 5.5),
        (hertz * 4.07, .14, 13),
        // A little of the old games.
        if (bright) (hertz * 3, .3, 6),
      ]);

  void hold(double at, double long, double hertz, double loud, double pan) =>
      _tones(at, long + .28, pan, loud, .28, .28, [
        (hertz, 1, 0),
        (hertz * 2, .4, 0),
        (hertz * 3, .18, 0),
        (hertz * 4, .08, 0),
      ]);

  /// Phones can't play the lowest part, so the octaves above carry it.
  void pluck(double at, double long, double hertz, double loud) =>
      _tones(at, long, 0, loud, .006, .03, [
        (hertz, 1, 2.2),
        (hertz * 2, .5, 2.2),
        (hertz * 3, .22, 2.2),
      ]);

  void kick(double at, double loud) => _play(at, .26, 0, (t) {
        final phase = 2 * pi * (48 * t + 90 * .028 * (1 - exp(-t / .028)));
        return loud * sin(phase) * exp(-t * 13) * min(1, (.26 - t) / .03);
      });

  void noise(double at, double long, double loud, int seed) {
    final chance = Random(seed);
    var before = 0.0;
    _play(at, long, 0, (t) {
      final now = chance.nextDouble() * 2 - 1;
      final high = now - before;
      before = now;
      return loud * high * exp(-t / long * 5) * min(1, (long - t) / .01);
    });
  }

  /// Each one softer, duller and on the other side.
  void echo(double after, double loud) {
    final gap = (after * _rate).round();
    final l = Float64List.fromList(left), r = Float64List.fromList(right);
    var part = loud;
    for (var time = 1; time <= 4; time++, part *= loud) {
      final from = time.isOdd ? (r, l) : (l, r);
      for (var i = 0; i < count; i++) {
        final spot = (i + gap * time) % count;
        left[spot] +=
            part * (from.$1[i] + from.$1[i == 0 ? count - 1 : i - 1]) / 2;
        right[spot] +=
            part * (from.$2[i] + from.$2[i == 0 ? count - 1 : i - 1]) / 2;
      }
    }
  }

  /// Makes room for the drum.
  void duck(double beat) {
    for (var i = 0; i < count; i++) {
      final since = (i / _rate) % beat;
      final room = 1 - .45 * exp(-since / .11) * min(1, since / .004);
      left[i] *= room;
      right[i] *= room;
    }
  }

  static Uint8List mix(List<(_Tape, num)> tapes, double peak) {
    final count = tapes.first.$1.count;
    final l = Float64List(count), r = Float64List(count);
    var top = 0.0;
    double soft(double x) => x / (1 + x.abs() * .35);
    for (var i = 0; i < count; i++) {
      for (final (tape, loud) in tapes) {
        l[i] += tape.left[i] * loud;
        r[i] += tape.right[i] * loud;
      }
      l[i] = soft(l[i]);
      r[i] = soft(r[i]);
      top = max(top, max(l[i].abs(), r[i].abs()));
    }
    final out = ByteData(count * 4);
    final gain = top == 0 ? 0 : peak * 32767 / top;
    for (var i = 0; i < count; i++) {
      out.setInt16(i * 4, (l[i] * gain).round(), Endian.little);
      out.setInt16(i * 4 + 2, (r[i] * gain).round(), Endian.little);
    }
    return out.buffer.asUint8List();
  }
}

import 'dart:math';

/// One beat, and the poster that plays it.
class YearNote {
  const YearNote(this.poster, this.beat, this.step);

  final int poster;
  final int beat;

  /// 0 is the lowest it goes, [YearSong.steps] - 1 the highest.
  final int step;
}

/// How a year is played: a show on every beat, in the order they were
/// finished, and loved ones go higher. The same year always looks the same.
class YearSong {
  const YearSong._(this.notes);

  /// [loved] is one number per show, in the order they were finished; only how
  /// they compare matters. [poster] says who plays the nth show the kth time.
  factory YearSong.of(
    List<double> loved, {
    required int seed,
    required int Function(int show, int time) poster,
  }) {
    final chance = Random(seed);
    final notes = <YearNote>[];
    var last = steps ~/ 2;
    // Whole bars, and never so few that the same one is on screen twice.
    final beats = (max(loved.length, 24) / 4).ceil() * 4;
    for (var beat = 0; beat < beats; beat++) {
      final show = beat % loved.length;
      final below = loved.where((other) => other < loved[show]).length;
      final same = loved.where((other) => other == loved[show]).length;
      final place = (below + same / 2) / loved.length;
      final step = (place * (steps - 1) + chance.nextDouble() * 4 - 2)
          .round()
          .clamp(max(0, last - 6), min(steps - 1, last + 6))
          .toInt();
      last = step;
      notes.add(YearNote(poster(show, beat ~/ loved.length), beat, step));
    }
    return YearSong._(notes);
  }

  final List<YearNote> notes;
  static const steps = 11;
}

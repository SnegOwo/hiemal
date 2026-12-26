import 'dart:math';

import 'package:hiemal/util/year_recap.dart';

/// A poster on its way down.
class GameNote {
  GameNote(this.title, this.lane, this.beat);

  final RecapTitle title;

  /// 0, 1 or 2, from the left.
  final int lane;

  /// Counted from the chorus.
  final double beat;

  /// Null until it was hit or let go.
  GameHit? hit;
  double hitAt = 0;

  bool get loved => title.mine >= 9;
}

enum GameHit { perfect, good, missed }

/// The year as a game: every show once, in the order it was watched. Tap it
/// when it lands. All of the rules, and nothing about how it looks.
class YearGame {
  YearGame._(this.notes, this.bpm);

  factory YearGame.of(YearRecap recap, {required double bpm}) {
    final chance = Random(recap.titles.fold<int>(0, (sum, t) => sum + t.id));
    final titles = recap.titles.length > _most
        ? [
            for (var i = 0; i < _most; i++)
              recap.titles[i * recap.titles.length ~/ _most]
          ]
        : recap.titles;
    final count = max(titles.length, _least);
    final notes = <GameNote>[];
    var lane = 1;
    for (var bar = 0; notes.length < count; bar++) {
      for (final beat in _bars[bar % _bars.length]) {
        if (notes.length == count) break;
        // Never the same lane twice in a row on a quick one.
        final next = chance.nextInt(3);
        lane = next == lane && beat != 0
            ? (lane + 1 + chance.nextInt(2)) % 3
            : next;
        notes.add(GameNote(
            titles[notes.length % titles.length], lane, bar * 4 + beat));
      }
    }
    return YearGame._(notes, bpm);
  }

  static const _least = 40;
  static const _most = 110;

  /// Eight bars that go somewhere, over and over.
  static const _bars = [
    [0.0, 1.0, 2.0, 3.0],
    [0.0, 1.0, 2.0, 2.5, 3.0],
    [0.0, 1.0, 2.0, 3.0],
    [0.0, 1.5, 2.0, 3.0],
    [0.0, 1.0, 2.0, 3.0, 3.5],
    [0.0, 0.5, 1.0, 2.0, 3.0],
    [0.0, 1.0, 1.5, 2.0, 3.0],
    [0.0, 2.0, 3.0],
  ];

  /// Seconds off that still count.
  static const perfect = .08;
  static const good = .165;

  final List<GameNote> notes;
  final double bpm;
  int streak = 0;
  int best = 0;

  double timeOf(GameNote note) => note.beat * 60 / bpm;
  double get length => timeOf(notes.last) + 1.2;

  int count(GameHit hit) => notes.where((note) => note.hit == hit).length;
  int get caught => count(GameHit.perfect) + count(GameHit.good);

  /// Out of a million: most of it for catching them, the rest for not letting
  /// go in between.
  int get points =>
      ((900000 * (count(GameHit.perfect) + .75 * count(GameHit.good)) +
                  100000 * best) /
              notes.length)
          .round();

  bool get fullCombo => caught == notes.length;

  String get rank => switch (points) {
        >= 1000000 => 'S+',
        >= 930000 => 'S',
        >= 820000 => 'A',
        >= 650000 => 'B',
        >= 400000 => 'C',
        _ => 'D',
      };

  /// What a finger on [lane] at [now] catches, if anything.
  GameNote? tap(int lane, double now) {
    GameNote? closest;
    for (final note in notes) {
      final off = timeOf(note) - now;
      if (off > good) break;
      if (note.lane != lane || note.hit != null || off < -good) continue;
      if (closest == null || off.abs() < (timeOf(closest) - now).abs()) {
        closest = note;
      }
    }
    if (closest == null) return null;
    closest
      ..hit = (timeOf(closest) - now).abs() <= perfect
          ? GameHit.perfect
          : GameHit.good
      ..hitAt = now;
    streak++;
    best = max(best, streak);
    return closest;
  }

  /// Lets go of what is too late by [now]; true when there was something.
  bool pass(double now) {
    var lost = false;
    for (final note in notes) {
      if (timeOf(note) > now - good) break;
      if (note.hit != null) continue;
      note
        ..hit = GameHit.missed
        ..hitAt = now;
      streak = 0;
      lost = true;
    }
    return lost;
  }
}

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/util/year_song.dart';

YearSong _of(List<double> loved, {int seed = 7}) =>
    YearSong.of(loved, seed: seed, poster: (show, time) => show);

void main() {
  test('the same year is the same song, and every show gets its turn', () {
    final loved = [for (var i = 0; i < 12; i++) 60.0 + i * 3 % 40];
    final song = _of(loved), again = _of(loved);
    List<Object> said(YearSong song) =>
        [for (final n in song.notes) (n.poster, n.at, n.step)];
    expect(said(song), said(again));
    expect(song.name, again.name);
    expect(_of(loved, seed: 8).name, isNot(song.name));
    expect(said(_of(loved, seed: 8)), isNot(said(song)));
    expect({for (final n in song.notes) n.poster}, hasLength(12));
    for (final n in song.notes) {
      expect(n.step, inInclusiveRange(0, YearSong.steps - 1));
      expect(n.at, inInclusiveRange(0, YearSong.length));
    }
  });

  test('loved ones go higher', () {
    final song = _of([for (var i = 0; i < 40; i++) i.isEven ? 95 : 50]);
    double mean(bool loved) {
      final steps = [
        for (final n in song.notes)
          if (n.poster.isEven == loved) n.step
      ];
      return steps.reduce((a, b) => a + b) / steps.length;
    }

    expect(mean(true), greaterThan(mean(false) + 2));
  });

  test('any year can be played, without cracks', () {
    for (final many in const [1, 5, 140]) {
      final parts = _of(List.filled(many, 80)).render();
      expect(parts.calm.length, parts.song.length);
      for (final part in [parts.calm, parts.song]) {
        final sound = Int16List.view(part.buffer);
        var jump = 0, top = 0;
        // The end runs into the start: it is a loop.
        for (var i = 0; i < sound.length; i++) {
          final step = (sound[i] - sound[(i + 2) % sound.length]).abs();
          if (step > jump) jump = step;
          if (sound[i].abs() > top) top = sound[i].abs();
        }
        expect(top, inInclusiveRange(9000, 32000));
        expect(jump, lessThan(24000));
      }
      final out = Platform.environment['SONG_OUT'];
      if (out != null) {
        File('$out/calm-$many.raw').writeAsBytesSync(parts.calm);
        File('$out/song-$many.raw').writeAsBytesSync(parts.song);
      }
    }
  });
}

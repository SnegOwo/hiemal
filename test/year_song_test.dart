import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/util/year_music.dart';
import 'package:hiemal/util/year_recap.dart';
import 'package:hiemal/util/year_song.dart';
import 'package:hiemal_commons/hiemal_commons.dart';

YearSong _of(List<double> loved) =>
    YearSong.of(loved, seed: 7, poster: (show, time) => show);

YearRecap _year(List<(String, int)> shows) => YearRecap.from([
      for (final (i, (genre, score)) in shows.indexed)
        BaseNode(
          content: AnimeDetailed(
            id: i + 1,
            title: '$i',
            genres: [
              MalGenre(id: i, name: genre),
              MalGenre(id: 4, name: 'Comedy')
            ],
            myListStatus: MyAnimeListStatus(
              status: 'completed',
              score: score,
              numEpisodesWatched: 12,
              finishDate: DateTime(2026, 1 + i),
            ),
          ),
        ),
    ], 2026)!;

void main() {
  test('every show gets its beat, in the order it was watched', () {
    final song = _of([for (var i = 0; i < 41; i++) 60.0 + i * 3 % 40]);
    expect(
        song.notes.take(41).map((n) => n.poster), List.generate(41, (i) => i));
    expect(song.notes.length % 4, 0);
    expect(song.notes.map((n) => n.beat), List.generate(44, (i) => i));
    for (final n in _of([80]).notes) {
      expect(n.step, inInclusiveRange(0, YearSong.steps - 1));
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

  test('the song suits what was watched, and favourites count more', () {
    YearMood of(List<(String, int)> shows) => YearMusic.guess(_year(shows));
    expect(of(List.filled(6, ('Romance', 8))), YearMood.snow);
    expect(of(List.filled(6, ('Action', 8))), YearMood.fire);
    expect(of(List.filled(6, ('Adventure', 8))), YearMood.dawn);
    expect(
        of([
          for (var i = 0; i < 3; i++) ('Romance', 10),
          for (var i = 0; i < 4; i++) ('Action', 4),
        ]),
        YearMood.snow);
  });

  // Whoever changes a song finds out here, not on the stage.
  test('the songs are written down the way the app reads them', () {
    final songs = jsonDecode(File('assets/music/songs.json').readAsStringSync())
        as Map<String, dynamic>;
    expect(songs.keys, YearMood.values.map((mood) => mood.name));
    for (final song in songs.values) {
      expect(song['file'], matches(r'^[\w-]+\.(mp3|wav|ogg|opus|m4a)$'));
      expect(File('assets/music/${song['icon']}').existsSync(), isTrue);
      expect(song['bpm'], inInclusiveRange(50, 220));
      expect(song['chorus'], isA<num>());
      expect(song['placeholder'], isA<bool>());
    }
  });
}

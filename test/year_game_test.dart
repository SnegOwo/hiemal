import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/screens/year_game_screen.dart';
import 'package:hiemal/util/year_game.dart';
import 'package:hiemal/util/year_recap.dart';
import 'package:hiemal/widgets/hiemal/poster_flock.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:shared_preferences/shared_preferences.dart';

YearRecap _year(int many) => YearRecap.from([
      for (var i = 0; i < many; i++)
        BaseNode(
          content: AnimeDetailed(
            id: i + 1,
            title: '$i',
            myListStatus: MyAnimeListStatus(
              status: 'completed',
              score: 8,
              numEpisodesWatched: 12,
              finishDate: DateTime(2026, 1, 1 + i),
            ),
          ),
        ),
    ], 2026)!;

void main() {
  test('every show comes once, in order, and a short year comes again', () {
    final game = YearGame.of(_year(49), bpm: 100);
    expect(game.notes.map((n) => n.title.id), List.generate(49, (i) => i + 1));
    for (var i = 1; i < game.notes.length; i++) {
      expect(game.notes[i].beat, greaterThan(game.notes[i - 1].beat));
    }
    expect(YearGame.of(_year(6), bpm: 100).notes, hasLength(40));
    expect(YearGame.of(_year(300), bpm: 100).notes, hasLength(110));
  });

  test('a tap catches the closest one in its lane, once', () {
    final game = YearGame.of(_year(49), bpm: 100);
    final first = game.notes.first, at = game.timeOf(first);
    expect(game.tap((first.lane + 1) % 3, at), isNull);
    expect(game.tap(first.lane, at - .3), isNull);
    expect(game.tap(first.lane, at + .05), first);
    expect(first.hit, GameHit.perfect);
    expect(game.tap(first.lane, at + .05), isNull);
    final second = game.notes[1];
    expect(game.tap(second.lane, game.timeOf(second) - .12), second);
    expect(second.hit, GameHit.good);
    expect(game.streak, 2);
  });

  test('what lands without a finger is gone, and so is the streak', () {
    final game = YearGame.of(_year(49), bpm: 100);
    game.tap(game.notes.first.lane, 0);
    expect(game.pass(.1), isFalse);
    expect(game.pass(game.timeOf(game.notes[1]) + .2), isTrue);
    expect(game.notes[1].hit, GameHit.missed);
    expect(game.streak, 0);
    expect(game.best, 1);
    game.pass(game.length + 1);
    expect(game.caught, 1);
    expect(game.count(GameHit.missed), 48);
  });

  test('all of it on the beat is all of it', () {
    final game = YearGame.of(_year(60), bpm: 100);
    for (final note in game.notes) {
      expect(game.tap(note.lane, game.timeOf(note)), note);
    }
    expect(game.points, 1000000);
    expect(game.rank, 'S+');
    expect(game.best, 60);
  });

  test('catching all of them is never less than an A', () {
    final game = YearGame.of(_year(48), bpm: 100);
    for (final (i, note) in game.notes.indexed) {
      game.tap(note.lane, game.timeOf(note) + (i.isEven ? 0 : .12));
    }
    expect(game.fullCombo, isTrue);
    expect(game.count(GameHit.good), 24);
    expect(game.rank, 'A');
  });

  for (final size in const [Size(320, 568), Size(412, 915)]) {
    testWidgets('it can be played to the end and again, $size', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final images = PosterImages();
      addTearDown(images.dispose);
      await tester.pumpWidget(MaterialApp(
          home: YearGameScreen(
              recap: _year(6),
              images: images,
              bpm: 180,
              chorus: 0,
              music: false)));
      Future<void> play() async {
        // It keeps time with a real clock.
        for (var i = 0; i < 400 && find.text('again').evaluate().isEmpty; i++) {
          await tester.tapAt(
              Offset(size.width * (.2 + .3 * (i % 3)), size.height * .7));
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 60)));
          await tester.pump(const Duration(milliseconds: 60));
        }
        await tester.pump(const Duration(seconds: 2));
      }

      await play();
      expect(find.text('again'), findsOneWidget);
      expect(find.text('missed'), findsOneWidget);
      expect(tester.takeException(), isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('recap_points_2026'), greaterThan(0));
      await tester.tap(find.text('again'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('again'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  }
}

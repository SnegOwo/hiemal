import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/screens/year_recap_screen.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/util/year_recap.dart';
import 'package:hiemal_commons/hiemal_commons.dart';

BaseNode _done(
  int id, {
  DateTime? finished,
  DateTime? started,
  DateTime? changed,
  int score = 0,
  double mean = 7,
  int episodes = 12,
  String status = 'completed',
}) =>
    BaseNode(
      content: AnimeDetailed(
        id: id,
        title: 'A rather long title for show number $id',
        mean: mean,
        averageEpisodeDuration: 1440,
        genres: [MalGenre(id: 1, name: id.isEven ? 'Drama' : 'Action')],
        myListStatus: MyAnimeListStatus(
          status: status,
          score: score,
          numEpisodesWatched: episodes,
          startDate: started,
          finishDate: finished,
          updatedAt: changed,
        ),
      ),
    );

List<BaseNode> _aYear() => [
      _done(1, finished: DateTime(2026, 1, 4), score: 8),
      _done(2, finished: DateTime(2026, 10, 2), score: 10, mean: 8.4),
      _done(3, finished: DateTime(2026, 10, 9), score: 10, mean: 9.1),
      _done(4, finished: DateTime(2026, 10, 30), score: 9, mean: 6.2),
      _done(5,
          started: DateTime(2026, 3, 1),
          finished: DateTime(2026, 3, 2),
          score: 7),
      _done(6, finished: DateTime(2025, 12, 31), score: 10),
      _done(7,
          finished: DateTime(2026, 5, 5), status: 'dropped', episodes: 2),
    ];

void main() {
  test('only shows up around new year', () {
    expect(YearRecap.yearFor(DateTime(2026, 12, 9)), isNull);
    expect(YearRecap.yearFor(DateTime(2026, 12, 25)), 2026);
    expect(YearRecap.yearFor(DateTime(2027, 1, 31)), 2026);
    expect(YearRecap.yearFor(DateTime(2027, 2)), isNull);
  });

  test('counts what was finished that year and nothing else', () {
    final recap = YearRecap.from(_aYear(), 2026)!;
    expect(recap.titles.map((t) => t.id), [1, 5, 2, 3, 4]);
    expect(recap.episodes, 60);
    expect(recap.hours, 24);
    expect(recap.busiest, 9);
    expect(recap.favourites.map((t) => t.id).take(3), [3, 2, 4]);
    expect(recap.disagreement?.id, 4);
    expect(recap.binge?.id, 5);
    expect(recap.binge?.days, 2);
    expect(recap.genres, ['Action', 'Drama']);
  });

  test('says nothing about a year with almost nothing in it', () {
    expect(YearRecap.from(_aYear().take(4), 2026), isNull);
  });

  test('a list imported in one go is not a marathon', () {
    final day = DateTime(2026, 6, 1, 12);
    final imported = [for (var i = 10; i < 60; i++) _done(i, changed: day)];
    expect(YearRecap.from(imported, 2026), isNull);
    // The same with a finish date that was filled in for all of them.
    expect(
        YearRecap.from([
          for (var i = 10; i < 60; i++) _done(i, started: day, finished: day)
        ], 2026),
        isNull);
    final recap = YearRecap.from([
      ..._aYear(),
      ...imported,
      _done(70, changed: DateTime(2026, 7, 2, 12)),
    ], 2026)!;
    expect(recap.titles.map((t) => t.id), contains(70));
    expect(recap.titles.length, 6);
  });

  test('nobody watches 100 episodes in a day', () {
    final recap = YearRecap.from([
      ..._aYear().where((n) => n.content?.id != 5),
      _done(8,
          started: DateTime(2026, 2, 1),
          finished: DateTime(2026, 2, 1),
          episodes: 100),
    ], 2026)!;
    expect(recap.binge, isNull);
  });

  for (final (size, scale) in [
    (const Size(320, 568), 1.0),
    (const Size(360, 740), 1.3),
    (const Size(412, 915), 1.0),
  ]) {
    testWidgets('every page fits at $size, text x$scale', (tester) async {
      await S.load(const Locale('en'));
      user = User.fromJson({});
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: YearRecapScreen(
            recap: YearRecap.from(_aYear(), 2026)!, name: 'SnegOwo'),
      ));
      // The cover's wall never stops, so no pumpAndSettle.
      Future<void> settle() async {
        await tester.pump();
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
      }

      await settle();
      expect(find.text('2026'), findsOneWidget);
      for (final words in [
        'anime.',
        'mostly october.',
        'nothing beat this.',
        "you saw something\nthey didn't.",
        '12 episodes.',
        'share',
      ]) {
        await tester.tapAt(Offset(size.width * .8, size.height * .5));
        await settle();
        expect(find.text(words), findsOneWidget);
        expect(tester.takeException(), isNull, reason: words);
      }
      // The left edge goes back.
      await tester.tapAt(Offset(10, size.height * .5));
      await settle();
      expect(find.text('12 episodes.'), findsOneWidget);
    });
  }
}

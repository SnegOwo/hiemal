import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/screens/year_recap_screen.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/util/year_recap.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      _done(7, finished: DateTime(2026, 5, 5), status: 'dropped', episodes: 2),
    ];

void main() {
  test('only shows up around new year', () {
    expect(YearRecap.yearFor(DateTime(2026, 12, 9)), isNull);
    expect(YearRecap.yearFor(DateTime(2026, 12, 25)), 2026);
    expect(YearRecap.yearFor(DateTime(2027, 1, 31)), 2026);
    expect(YearRecap.yearFor(DateTime(2027, 2)), isNull);
  });

  test('counts what was watched that year and nothing else', () {
    final recap = YearRecap.from(_aYear(), 2026)!;
    expect(recap.titles.map((t) => t.id), [1, 5, 7, 2, 3, 4]);
    // The dropped one was watched as well.
    expect(recap.finished, 5);
    expect(recap.episodes, 62);
    expect(recap.hours, closeTo(24.8, .01));
    expect(recap.scored.map((t) => t.id), [3, 2, 4, 1, 5]);
    expect(recap.withScore(10), 2);
    expect(recap.usual, 10);
    expect(recap.averages!.$1, closeTo(8.8, .01));
    expect(recap.disagreement?.id, 4);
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
    expect(recap.titles.length, 7);
  });

  test('a sync that dates half your list today does not fool it', () {
    final day = DateTime(2026, 12, 20);
    final recap = YearRecap.from([
      ..._aYear(),
      // Started years ago, or nobody knows when.
      for (var i = 20; i < 60; i++)
        _done(i,
            score: 10,
            started: i.isEven ? DateTime(2024, 10, 31) : null,
            finished: day),
      // Started this year, so finished this year whatever the day.
      _done(80, started: DateTime(2026, 4, 4), finished: day),
    ], 2026)!;
    expect(recap.titles.map((t) => t.id), [1, 5, 80, 7, 2, 3, 4]);
  });

  test('what the list was told counts where the dates are missing', () {
    final recap = YearRecap.from(
        [
          ..._aYear(),
          for (final id in [90, 91, 92]) _done(id),
        ],
        2026,
        added: {
          90: DateTime(2026, 2, 2),
          91: DateTime(2025, 6, 6),
          // Finished in another year, whenever it was put on the list.
          6: DateTime(2026, 1, 1),
        })!;
    expect(recap.titles.map((t) => t.id), [1, 90, 5, 7, 2, 3, 4]);
    expect(recap.unsure.map((t) => t.id), [91, 92]);
    final more = recap.including({92})!;
    expect(more.titles.map((t) => t.id), [1, 90, 5, 7, 2, 3, 4, 92]);
    // Still there, to take it back.
    expect(more.unsure.map((t) => t.id), containsAll([91, 92]));
    expect(more.including({})!.titles.length, 7);
  });

  testWidgets('what is missing can be added, and the page counts again',
      (tester) async {
    await S.load(const Locale('en'));
    user = User.fromJson({});
    SharedPreferences.setMockInitialValues({'recap_music': false});
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> wait() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    await tester.pumpWidget(MaterialApp(
        home: YearRecapScreen(
            recap: YearRecap.from([..._aYear(), _done(90)], 2026)!,
            name: 'SnegOwo',
            page: 1)));
    await wait();
    expect(find.bySemanticsLabel(RegExp(r'^6\b')), findsOneWidget);
    await tester.tap(find.text('something missing?'));
    await wait();
    await tester.tap(find.bySemanticsLabel(RegExp(r'number 90$')));
    await wait();
    await tester.tap(find.text('add 1'));
    await wait();
    expect(find.bySemanticsLabel(RegExp(r'^7\b')), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(await YearRecap.picked(2026), {90});
  });

  for (final (size, scale) in [
    (const Size(320, 568), 1.0),
    (const Size(360, 740), 1.3),
    (const Size(412, 915), 1.0),
  ]) {
    testWidgets('every page fits at $size, text x$scale', (tester) async {
      await S.load(const Locale('en'));
      user = User.fromJson({});
      SharedPreferences.setMockInitialValues({});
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
      // The snow never stops, so no pumpAndSettle.
      Future<void> settle() async {
        await tester.pump();
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
      }

      await settle();
      expect(find.text('your year in anime.'), findsOneWidget);
      for (final words in [
        'anime.',
        'mostly 10s.',
        'the podium.',
        'it sounded\nlike dawn.',
        "you saw something\nthey didn't.",
        'all of it, frozen.',
        'share',
      ]) {
        await tester.tapAt(Offset(size.width * .8, size.height * .2));
        await settle();
        expect(find.text(words), findsOneWidget);
        expect(tester.takeException(), isNull, reason: words);
      }
      // The left edge goes back.
      await tester.tapAt(Offset(10, size.height * .5));
      await settle();
      expect(find.text('all of it, frozen.'), findsOneWidget);
    });
  }

  testWidgets('the podium is yours to decide, and it is remembered',
      (tester) async {
    await S.load(const Locale('en'));
    user = User.fromJson({});
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> wait([int seconds = 3]) async {
      for (var i = 0; i < seconds * 4; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    Future<void> openPodium() async {
      await tester.pumpWidget(MaterialApp(
          key: UniqueKey(),
          home: YearRecapScreen(
              recap: YearRecap.from(_aYear(), 2026)!, name: 'SnegOwo')));
      await wait();
      for (var i = 0; i < 3; i++) {
        await tester.tapAt(const Offset(330, 170));
        await wait();
      }
    }

    await openPodium();
    final winner = find.bySemanticsLabel(RegExp('^1\\. .*number 3'));
    expect(winner, findsOneWidget);
    await tester.tap(winner);
    await wait(1);
    await tester.tap(find.bySemanticsLabel(RegExp(r'^A rather.*number 5$')));
    await wait();
    expect(find.bySemanticsLabel(RegExp('^1\\. .*number 5')), findsOneWidget);

    await openPodium();
    expect(find.bySemanticsLabel(RegExp('^1\\. .*number 5')), findsOneWidget);
  });

  testWidgets('its song starts by itself, grows, and can be switched off',
      (tester) async {
    await S.load(const Locale('en'));
    user = User.fromJson({});
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final year = YearRecap.from(_aYear(), 2026)!;
    const channel = MethodChannel('com.sneg.hiemal/native');
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
        (call) async {
      if (call.method.contains('Sound')) return null;
      calls.add(call.method == 'wholeSong'
          ? 'whole ${call.arguments['on']}'
          : call.method);
      return switch (call.method) {
        'playMusic' => true,
        'songAt' => 1.5,
        _ => null,
      };
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));
    Future<void> wait() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    Future<void> open() async {
      await tester.pumpWidget(MaterialApp(
          key: UniqueKey(),
          home: YearRecapScreen(recap: year, name: 'SnegOwo')));
      // The songs are read outside of the test's own time.
      for (var i = 0; i < 5; i++) {
        await tester.pump();
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
      }
      await wait();
    }

    await open();
    expect(calls, ['loadMusic', 'whole false', 'playMusic']);
    calls.clear();
    await tester.tap(find.bySemanticsLabel('song: fire'));
    await wait();
    expect(calls, ['loadMusic', 'whole false', 'playMusic']);
    for (var i = 0; i < 4; i++) {
      await tester.tapAt(const Offset(256, 113));
      await wait();
    }
    expect(find.text('it sounded\nlike fire.'), findsOneWidget);
    expect(calls, containsAllInOrder(['playMusic', 'whole true', 'songAt']));
    // It was picked on the first page, and there is no second thought here.
    expect(find.bySemanticsLabel('song: fire'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    expect(calls.last, 'releaseMusic');

    calls.clear();
    await open();
    await tester.tap(find.bySemanticsLabel('sound: on'));
    await wait();
    expect(calls.last, 'stopMusic');
    await tester.pumpWidget(const SizedBox());
    calls.clear();
    await open();
    expect(find.bySemanticsLabel('sound: off'), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets('the card stays as it was tilted, or straightens itself',
      (tester) async {
    await S.load(const Locale('en'));
    user = User.fromJson({});
    SharedPreferences.setMockInitialValues({'recap_music': false});
    tester.view.physicalSize = const Size(400, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> wait() async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
    }

    await tester.pumpWidget(MaterialApp(
        home: YearRecapScreen(
            recap: YearRecap.from(_aYear(), 2026)!, name: 'SnegOwo')));
    await wait();
    for (var i = 0; i < 7; i++) {
      await tester.tapAt(const Offset(330, 170));
      await wait();
    }
    // How far it is turned to the side.
    double turned() => tester
        .widget<Transform>(find
            .ancestor(
                of: find.byType(YearRecapCard),
                matching: find.byType(Transform))
            .first)
        .transform
        .entry(2, 0)
        .abs();
    await tester.dragFrom(const Offset(200, 400), const Offset(150, 0));
    await wait();
    expect(turned(), greaterThan(.3));
    await tester.dragFrom(const Offset(200, 400), const Offset(-140, 0));
    await wait();
    expect(turned(), lessThan(.12));
    // Or without a finger on it.
    await tester.tap(find.bySemanticsLabel('hold it left'));
    await wait();
    expect(turned(), greaterThan(.3));
    await tester.tap(find.bySemanticsLabel('hold it front'));
    await wait();
    expect(turned(), lessThan(.12));
    expect(find.byType(YearRecapCard), findsOneWidget);
  });
}

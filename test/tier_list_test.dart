import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/screens/three_by_three_screen.dart';
import 'package:hiemal/screens/tier_list_screen.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/widgets/user/picture_doors.dart';
import 'package:hiemal/widgets/user/tier_board.dart';
import 'package:hiemal/widgets/user/tier_filter.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:shared_preferences/shared_preferences.dart';

BaseNode _seen(int id, int score) => BaseNode(
      content: AnimeDetailed(
        id: id,
        title: 'Show $id',
        mean: 9 - id / 100,
        myListStatus: MyAnimeListStatus(status: 'completed', score: score),
      ),
    );

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await S.load(const Locale('en'));
    user = User.fromJson({});
  });

  GridPick pick(int id, int mine) =>
      GridPick(id: id, title: 'Show $id', mine: mine);

  test('a point is a tier, and what has no score waits', () {
    final list = TierList.from(
        'x', [pick(1, 10), pick(2, 9), pick(3, 7), pick(4, 3), pick(5, 0)]);
    expect([
      for (final tier in list.tiers) tier.ids
    ], [
      [1],
      [2],
      [],
      [3],
      [4],
    ]);
  });

  test('a title is only ever in one place', () {
    final list = TierList('x', [
      Tier('S', [1, 2]),
      Tier('A', [3]),
    ]);
    list.move(3, list.tiers.first, before: 2);
    expect(list.tiers.first.ids, [1, 3, 2]);
    expect(list.tiers.last.ids, isEmpty);
    list.move(1, list.tiers.first, before: 1);
    expect(list.tiers.first.ids, [1, 3, 2]);
    list.move(3, null);
    expect(list.ranked, {1, 2});
    final again = TierList.fromJson(list.toJson());
    expect(again.tiers.first.ids, [1, 2]);
    expect(again.tiers.first.label, 'S');
  });

  test('everything has its place, and room is made for what you hold', () {
    final plain = TierLayout([
      [1, 2, 3, 4, 5],
      [6],
      []
    ], 320);
    // The first tier shows four in a line, and bigger.
    expect(plain.posters[5]!.top, greaterThan(plain.posters[1]!.bottom));
    expect(plain.posters[1]!.width, greaterThan(plain.posters[6]!.width));
    for (final (i, ids) in [
      [1, 2, 3, 4, 5],
      [6]
    ].indexed) {
      for (final id in ids) {
        final rect = plain.posters[id]!;
        expect(plain.rows[i].contains(rect.topLeft), isTrue);
        expect(plain.rows[i].contains(rect.bottomRight), isTrue);
        expect(plain.spot(rect.center), (i, ids.indexOf(id)));
      }
    }
    // An empty tier is still a place, and so is far below it.
    expect(plain.spot(plain.rows[2].center), (2, 0));
    expect(plain.spot(const Offset(900, 9000)), (2, 0));
    final open = TierLayout(
        [
          [1, 2, 3, 4, 5],
          [6],
          []
        ],
        320,
        hole: (0, 1));
    expect(open.holeAt, plain.posters[2]);
    expect(open.posters[1], plain.posters[1]);
    expect(open.posters[2], plain.posters[3]);
    // It holds still under a finger that doesn't move.
    expect(open.spot(open.holeAt!.center), (0, 1));
  });

  Future<void> open(WidgetTester tester, List<BaseNode> nodes,
      {double text = 1}) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: TierListScreen(name: 'SnegOwo', load: (_) async => nodes),
    ));
    await tester.pumpAndSettle();
  }

  final some = [_seen(1, 10), _seen(2, 9), _seen(3, 0), _seen(4, 0)];

  /// What somebody looking at the screen would say.
  bool inTier(WidgetTester tester, String label, String title) {
    final poster = find.bySemanticsLabel(title);
    final tier = find.bySemanticsLabel('tier $label');
    expect(poster, findsOneWidget);
    return tester.getRect(tier).contains(tester.getCenter(poster));
  }

  testWidgets('tap a poster, tap a tier, and it is remembered', (tester) async {
    await open(tester, some);
    expect(inTier(tester, 'S', 'Show 1'), isTrue);
    expect(inTier(tester, 'S', 'Show 3'), isFalse);
    await tester.tap(find.bySemanticsLabel('Show 3'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('put it in S'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('tier S'));
    await tester.pumpAndSettle();
    expect(inTier(tester, 'S', 'Show 3'), isTrue);

    await tester.pumpWidget(const SizedBox());
    await open(tester, some);
    expect(inTier(tester, 'S', 'Show 3'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('drag one up from below, along the tiers, and back down',
      (tester) async {
    await open(tester, some);
    Future<void> drag(String title, Finder to, {bool long = false}) async {
      final finger = await tester
          .startGesture(tester.getCenter(find.bySemanticsLabel(title)));
      if (long) await tester.pump(const Duration(milliseconds: 250));
      await finger.moveBy(const Offset(0, -30));
      await tester.pump();
      await finger.moveTo(tester.getCenter(to) + const Offset(20, 24));
      await tester.pump();
      await finger.moveBy(const Offset(1, 0));
      await tester.pump(const Duration(milliseconds: 40));
      await finger.up();
      await tester.pumpAndSettle();
    }

    await drag('Show 4', find.bySemanticsLabel('tier A'));
    expect(inTier(tester, 'A', 'Show 4'), isTrue);
    await drag('Show 4', find.bySemanticsLabel('tier S'), long: true);
    expect(inTier(tester, 'S', 'Show 4'), isTrue);
    await drag('Show 4', find.bySemanticsLabel('Show 3'), long: true);
    expect(inTier(tester, 'S', 'Show 4'), isFalse);
    expect(tester.getCenter(find.bySemanticsLabel('Show 4')).dy,
        tester.getCenter(find.bySemanticsLabel('Show 3')).dy);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tap, tap, tap: the next one is up by itself', (tester) async {
    await open(tester, some);
    await tester.tap(find.bySemanticsLabel('Show 3'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('put it in S'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('put it in A'));
    await tester.pumpAndSettle();
    expect(inTier(tester, 'S', 'Show 3'), isTrue);
    expect(inTier(tester, 'A', 'Show 4'), isTrue);
    expect(find.text('everything has a place.'), findsOneWidget);
  });

  testWidgets('a tier below the screen comes up when something goes there',
      (tester) async {
    await open(tester, [
      for (var i = 1; i <= 60; i++) _seen(i, i > 50 ? 0 : 10 - i % 5),
    ]);
    final screen = Offset.zero & const Size(320, 640);
    expect(screen.contains(tester.getCenter(find.bySemanticsLabel('tier D'))),
        isFalse);
    await tester.tap(find.bySemanticsLabel('Show 51'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('put it in D'));
    await tester.pumpAndSettle();
    expect(inTier(tester, 'D', 'Show 51'), isTrue);
    expect(screen.contains(tester.getCenter(find.bySemanticsLabel('tier D'))),
        isTrue);
  });

  testWidgets('tiers can be renamed and removed, and nothing gets lost',
      (tester) async {
    await open(tester, some);
    await tester.tap(find.bySemanticsLabel('tier S'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'peak');
    await tester.tap(find.text('done'));
    await tester.pumpAndSettle();
    expect(inTier(tester, 'peak', 'Show 1'), isTrue);

    await tester.tap(find.bySemanticsLabel('tier peak'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('remove it'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('tier peak'), findsNothing);
    expect(find.bySemanticsLabel('Show 1'), findsOneWidget);
  });

  test('another scale keeps the order, and nothing gets lost', () {
    final list = TierList('x', [
      Tier('S', [1]),
      Tier('A', [2]),
      Tier('B', [3, 4]),
    ]);
    list.rename(['yes', 'no']);
    expect([for (final tier in list.tiers) (tier.label, tier.ids.join())],
        [('yes', '1'), ('no', '234')]);
    list.rename(['3', '2', '1']);
    expect(list.tiers.last.ids, isEmpty);
    expect(list.ranked, {1, 2, 3, 4});
  });

  test('your scores go into the tiers you have', () {
    final list = TierList.from(
        'x', [pick(1, 10), pick(2, 9), pick(3, 2)], ['top', 'rest']);
    expect(list.tiers.last.label, 'rest');
    expect(list.tiers.last.ids, [2, 3]);
  });

  testWidgets('make the tiers your own', (tester) async {
    await open(tester, some);
    Future<void> tap(Finder what) async {
      await tester.ensureVisible(what);
      await tester.pumpAndSettle();
      await tester.tap(what);
      await tester.pumpAndSettle();
    }

    await tap(find.text('edit tiers'));
    await tap(find.byTooltip('remove D'));
    await tap(find.text('add a tier'));
    await tester.enterText(find.byType(TextFormField), 'trash');
    await tap(find.text('done'));
    // The last one goes to the top.
    final handle = find.bySemanticsLabel('move trash');
    await tester.ensureVisible(handle);
    await tester.pumpAndSettle();
    final finger = await tester.startGesture(tester.getCenter(handle));
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(0, -30));
      await tester.pump(const Duration(milliseconds: 40));
    }
    await finger.up();
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(160, 4));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('tier D'), findsNothing);
    expect(tester.getTopLeft(find.bySemanticsLabel('tier trash')).dy,
        lessThan(tester.getTopLeft(find.bySemanticsLabel('tier S')).dy));
    expect(inTier(tester, 'S', 'Show 1'), isTrue);

    // Ten of them still fit under a thumb, and one tap brings yours back.
    await tap(find.text('edit tiers'));
    await tap(find.text('10 to 1'));
    expect(find.text('add a tier'), findsNothing);
    await tester.tapAt(const Offset(160, 4));
    await tester.pumpAndSettle();
    await tap(find.bySemanticsLabel('Show 3'));
    expect(tester.getSize(find.bySemanticsLabel('put it in 10')).width,
        greaterThanOrEqualTo(40));
    await tap(find.bySemanticsLabel('put it in 1'));
    expect(inTier(tester, '1', 'Show 3'), isTrue);
    await tap(find.text('edit tiers'));
    await tap(find.text('in words'));
    await tap(find.text('undo'));
    await tester.tapAt(const Offset(160, 4));
    await tester.pumpAndSettle();
    expect(inTier(tester, '1', 'Show 3'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty it, and think again', (tester) async {
    await open(tester, some);
    await tester.ensureVisible(find.text('empty it'));
    await tester.tap(find.text('empty it'));
    await tester.pumpAndSettle();
    expect(inTier(tester, 'S', 'Show 1'), isFalse);
    expect(find.text('empty it'), findsNothing);
    await tester.tap(find.text('undo'));
    await tester.pumpAndSettle();
    expect(inTier(tester, 'S', 'Show 1'), isTrue);
  });

  testWidgets('both pictures share one card on the profile', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final text in [1.0, 1.6]) {
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(text)),
            child: child!),
        home: const Scaffold(
            body: Align(
                alignment: Alignment.topCenter,
                child: PictureDoors(name: 'x'))),
      ));
      final a = tester.getRect(find.bySemanticsLabel('make your 3x3')),
          b = tester.getRect(find.bySemanticsLabel('make a tier list'));
      expect(a.top, b.top);
      expect(a.right, lessThanOrEqualTo(b.left));
      expect(tester.takeException(), isNull);
    }
  });

  BaseNode aired(int id, int score, int year, List<String> genres,
          {String type = 'tv'}) =>
      BaseNode(
        content: AnimeDetailed(
          id: id,
          title: 'Show $id',
          startDate: DateTime(year, 4),
          mediaType: type,
          genres: [for (final name in genres) MalGenre(name: name)],
          myListStatus: MyAnimeListStatus(
              status: 'completed', score: score, finishDate: DateTime(2026, 5)),
        ),
      );
  final mixed = [
    aired(1, 10, 2026, ['Action', 'Drama']),
    aired(2, 10, 2019, ['Romance']),
    aired(3, 9, 2026, ['Romance'], type: 'movie'),
    aired(4, 0, 2026, ['Action']),
    aired(5, 0, 2019, ['Action']),
  ];

  test('any of a group, and all of the groups', () {
    final all = GridPick.from(mixed);
    List<int> ids(Map<String, List<String>> only) => [
          for (final pick in all)
            if (TierFilter.fromJson(only).fits(pick)) pick.id,
        ]..sort();
    expect(ids({}), [1, 2, 3, 4, 5]);
    expect(
        ids({
          'year': ['2026']
        }),
        [1, 3, 4]);
    expect(
        ids({
          'genre': ['Romance', 'Drama']
        }),
        [1, 2, 3]);
    expect(
        ids({
          'year': ['2026'],
          'genre': ['Romance']
        }),
        [3]);
    expect(
        ids({
          'seen': ['2026'],
          'kind': ['Movie']
        }),
        [3]);
    final again = TierFilter.fromJson(TierFilter.fromJson({
      'year': ['2026'],
      'genre': ['Romance'],
      'nonsense': 7
    }).toJson());
    expect(again.says, '2026, Romance');
    expect(TierFilter.fromJson('broken').isEmpty, isTrue);
  });

  testWidgets('only 2026, and the others come back where they were',
      (tester) async {
    await open(tester, mixed);
    expect(inTier(tester, 'S', 'Show 2'), isTrue);
    Future<void> only(String what) async {
      await tester.tap(find.byTooltip('only some of them'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(what).first);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(160, 4));
      await tester.pumpAndSettle();
    }

    await only('2026');
    expect(find.bySemanticsLabel('Show 2'), findsNothing);
    expect(find.bySemanticsLabel('Show 5'), findsNothing);
    expect(inTier(tester, 'S', 'Show 1'), isTrue);
    expect(find.bySemanticsLabel('Show 4'), findsOneWidget);
    expect(find.textContaining('2 anime'), findsOneWidget);
    expect(find.textContaining('2026'), findsOneWidget);

    // Emptying takes out what you see, and nothing else.
    await tester.ensureVisible(find.text('empty it'));
    await tester.tap(find.text('empty it'));
    await tester.pumpAndSettle();
    expect(inTier(tester, 'S', 'Show 1'), isFalse);
    // The way back is on top of the buttons for a moment.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('from my scores'));
    await tester.tap(find.text('from my scores'));
    await tester.pumpAndSettle();
    expect(inTier(tester, 'S', 'Show 1'), isTrue);

    // It is remembered with the list.
    await tester.pumpWidget(const SizedBox());
    await open(tester, mixed);
    expect(find.bySemanticsLabel('Show 2'), findsNothing);
    await only('show all');
    expect(inTier(tester, 'S', 'Show 2'), isTrue);
    expect(inTier(tester, 'A', 'Show 3'), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('more than one list', (tester) async {
    await open(tester, some);
    await tester.tap(find.byTooltip('your tier lists'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('new tier list'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'best openings');
    await tester.tap(find.text('done'));
    await tester.pumpAndSettle();
    expect(find.text('best openings'), findsOneWidget);
    expect(inTier(tester, 'S', 'Show 1'), isFalse);
    await tester.tap(find.byTooltip('your tier lists'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('my anime tier list'));
    await tester.pumpAndSettle();
    expect(inTier(tester, 'S', 'Show 1'), isTrue);
  });

  testWidgets('starting over from the scores can be undone', (tester) async {
    await open(tester, some);
    await tester.tap(find.bySemanticsLabel('Show 3'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('tier S'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('from my scores'));
    await tester.tap(find.text('from my scores'));
    await tester.pumpAndSettle();
    expect(inTier(tester, 'S', 'Show 3'), isFalse);
    await tester.tap(find.text('undo'));
    await tester.pumpAndSettle();
    expect(inTier(tester, 'S', 'Show 3'), isTrue);
  });

  testWidgets('a big list and large text fit a small screen', (tester) async {
    await open(tester, [for (var i = 1; i <= 180; i++) _seen(i, 10 - i % 6)],
        text: 1.6);
    expect(tester.takeException(), isNull);
  });

  testWidgets('says so when the list is empty', (tester) async {
    await open(tester, const []);
    expect(find.text('nothing on this list yet.'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/screens/three_by_three_screen.dart';
import 'package:hiemal/screens/tier_list_screen.dart';
import 'package:hiemal/user/user.dart';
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

  Finder inTier(String label, String title) => find.descendant(
      of: find
          .ancestor(
              of: find.bySemanticsLabel('tier $label'),
              matching: find.byType(DragTarget<int>))
          .first,
      matching: find.bySemanticsLabel(title));

  testWidgets('tap a poster, tap a tier, and it is remembered', (tester) async {
    await open(tester, some);
    expect(inTier('S', 'Show 1'), findsOneWidget);
    expect(inTier('S', 'Show 3'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Show 3'));
    await tester.pumpAndSettle();
    expect(find.textContaining('now tap a tier'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('tier S'));
    await tester.pumpAndSettle();
    expect(inTier('S', 'Show 3'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await open(tester, some);
    expect(inTier('S', 'Show 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('drag one up from below, and back down', (tester) async {
    await open(tester, some);
    var finger = await tester
        .startGesture(tester.getCenter(find.bySemanticsLabel('Show 4')));
    await finger.moveBy(const Offset(0, -30));
    await tester.pump();
    await finger.moveTo(tester.getCenter(find.bySemanticsLabel('tier A')));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(inTier('A', 'Show 4'), findsOneWidget);

    finger = await tester
        .startGesture(tester.getCenter(find.bySemanticsLabel('Show 4')));
    await tester.pump(const Duration(milliseconds: 250));
    await finger.moveTo(tester.getCenter(find.bySemanticsLabel('Show 3')));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(inTier('A', 'Show 4'), findsNothing);
    expect(find.bySemanticsLabel('Show 4'), findsOneWidget);
  });

  testWidgets('tiers can be renamed and removed, and nothing gets lost',
      (tester) async {
    await open(tester, some);
    await tester.tap(find.bySemanticsLabel('tier S'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'peak');
    await tester.tap(find.text('done'));
    await tester.pumpAndSettle();
    expect(inTier('peak', 'Show 1'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('tier peak'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('remove it'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('tier peak'), findsNothing);
    expect(find.bySemanticsLabel('Show 1'), findsOneWidget);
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
    expect(inTier('S', 'Show 1'), findsNothing);
    await tester.tap(find.byTooltip('your tier lists'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('my anime tier list'));
    await tester.pumpAndSettle();
    expect(inTier('S', 'Show 1'), findsOneWidget);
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
    expect(inTier('S', 'Show 3'), findsNothing);
    await tester.tap(find.text('undo'));
    await tester.pumpAndSettle();
    expect(inTier('S', 'Show 3'), findsOneWidget);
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

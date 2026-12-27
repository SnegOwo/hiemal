import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/screens/three_by_three_screen.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:shared_preferences/shared_preferences.dart';

BaseNode _seen(int id, int score, {String status = 'completed'}) => BaseNode(
      content: AnimeDetailed(
        id: id,
        title: 'Show $id',
        mean: 10 - id / 10,
        myListStatus: MyAnimeListStatus(status: status, score: score),
      ),
    );

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await S.load(const Locale('en'));
    user = User.fromJson({});
  });

  test('best first, and nothing you have not seen', () {
    final picks = GridPick.from([
      _seen(1, 7),
      _seen(2, 10),
      _seen(3, 10),
      _seen(4, 10, status: 'plan_to_watch'),
      _seen(5, 0, status: 'watching'),
    ]);
    expect(picks.map((e) => e.id), [2, 3, 1, 5]);
  });

  Future<void> open(WidgetTester tester, int titles, {double text = 1}) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: ThreeByThreeScreen(
        name: 'SnegOwo',
        load: (_) async => [
          for (var i = 1; i <= titles; i++) _seen(i, i <= 12 ? 9 : 5),
        ],
      ),
    ));
    await tester.pumpAndSettle();
  }

  List<String> grid(WidgetTester tester) => tester
      .widgetList<Semantics>(find.byWidgetPredicate((w) =>
          w is Semantics && (w.properties.label ?? '').startsWith('Show ')))
      .map((w) => w.properties.label!)
      .toList();

  testWidgets('fills itself, swaps by dragging and remembers', (tester) async {
    await open(tester, 20);
    expect(grid(tester), [for (var i = 1; i <= 9; i++) 'Show $i']);

    final cells = find.byType(DragTarget<int>);
    final from = tester.getCenter(cells.at(0));
    final to = tester.getCenter(cells.at(4));
    final finger = await tester.startGesture(from);
    await finger.moveBy(const Offset(0, 24));
    await tester.pump();
    await finger.moveTo(to);
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(grid(tester).first, 'Show 5');
    expect(grid(tester)[4], 'Show 1');

    await tester.pumpWidget(const SizedBox());
    await open(tester, 20);
    expect(grid(tester).first, 'Show 5');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a cell can be anything on the list', (tester) async {
    await open(tester, 20);
    await tester.tap(find.byType(DragTarget<int>).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'show 17');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Show 17'));
    await tester.pumpAndSettle();
    expect(grid(tester).first, 'Show 17');
  });

  testWidgets('shuffle stays among what you loved', (tester) async {
    await open(tester, 60);
    await tester.tap(find.text('shuffle'));
    await tester.pumpAndSettle();
    final ids = grid(tester).map((t) => int.parse(t.substring(5)));
    expect(ids.toSet(), hasLength(9));
    expect(ids.every((id) => id <= 24), isTrue);
  });

  testWidgets('works with less than nine, and with large text',
      (tester) async {
    await open(tester, 4, text: 1.5);
    expect(grid(tester), hasLength(4));
    await tester.tap(find.text('shuffle'));
    await tester.pumpAndSettle();
    expect(grid(tester), hasLength(4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('says so when the list is empty', (tester) async {
    await open(tester, 0);
    expect(find.text('nothing on this list yet.'), findsOneWidget);
  });

  testWidgets('nine characters, anyone you like, and they are remembered',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    GridPick who(int id, [String? name]) =>
        GridPick(id: id, title: name ?? 'Show $id');
    var asked = <int>[];
    Future<void> start({double text = 1}) async {
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(text)),
            child: child!),
        home: ThreeByThreeScreen(
          name: 'SnegOwo',
          load: (_) async => [for (var i = 1; i <= 20; i++) _seen(i, 9)],
          cast: (titles) async {
            asked = [for (final title in titles) title.id];
            return [for (var i = 101; i <= 130; i++) who(i)];
          },
          search: (name) async => [who(999, 'Rem')],
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('characters'));
      await tester.pumpAndSettle();
    }

    await start();
    // Asked about your titles, the best first.
    expect(asked.take(3), [1, 2, 3]);
    expect(grid(tester), [for (var i = 101; i <= 109; i++) 'Show $i']);

    // Somebody from a show you have never seen.
    await tester.tap(find.byType(DragTarget<int>).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'rem');
    await tester.pump();
    expect(find.text('looking...'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Rem').last);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Rem'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await start(text: 1.6);
    expect(find.bySemanticsLabel('Rem'), findsOneWidget);
    // The shows have their own nine.
    await tester.tap(find.text('anime'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Rem'), findsNothing);
    expect(grid(tester).first, 'Show 1');
    expect(tester.takeException(), isNull);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/screens/generalsearchscreen.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/widgets/home/animecard.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _host(Widget child) => MaterialApp(
      localizationsDelegates: const [S.delegate],
      supportedLocales: S.delegate.supportedLocales,
      home: Scaffold(body: child),
    );

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await S.load(const Locale('en'));
    user = User.fromJson({});
  });

  AnimeGridCard card({
    required ValueChanged<int>? onDelta,
    int watched = 3,
    int total = 12,
  }) {
    return AnimeGridCard(
      node: AnimeDetailed(id: 1, title: 'Frieren', numEpisodes: total),
      category: 'anime',
      displaySubType: DisplaySubType.cover_only_grid,
      showEdit: true,
      myListStatus: MyAnimeListStatus(
        status: 'watching',
        numEpisodesWatched: watched,
      ),
      watchedEpisodes: watched,
      totalEpisodes: total,
      onEpisodeDelta: onDelta,
    );
  }

  testWidgets('cover-only poster shows the episode count and steppers',
      (tester) async {
    final deltas = <int>[];
    await tester.pumpWidget(_host(SizedBox(
      width: 180,
      height: 240,
      child: card(onDelta: deltas.add),
    )));
    await tester.pump();

    expect(find.text('EP 3 / 12'), findsOneWidget);
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    expect(find.byIcon(Icons.remove_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.remove_rounded));
    await tester.pump();
    expect(deltas, [1, -1]);
  });

  testWidgets('steppers stay hidden when the row is not editable',
      (tester) async {
    await tester.pumpWidget(_host(SizedBox(
      width: 180,
      height: 240,
      child: card(onDelta: null),
    )));
    await tester.pump();
    expect(find.text('EP 3 / 12'), findsNothing);
    expect(find.byIcon(Icons.add_rounded), findsNothing);
  });
}

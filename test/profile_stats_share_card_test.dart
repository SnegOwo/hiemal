import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/util/profile_stats_share_data.dart';
import 'package:hiemal/widgets/common/profile_stats_share_card.dart';

void main() {
  final data = ProfileStatsShareData(
    name: 'Tester',
    avatarUrl: null,
    category: 'anime',
    providerLabel: 'AniList',
    headlineValue: '2,320',
    headlineLabel: 'Episodes',
    entries: '330',
    meanScore: '7.77',
    days: '40.03',
    statuses: const [
      StatsShareBar('Watching', 6),
      StatsShareBar('Completed', 181),
      StatsShareBar('On Hold', 0),
      StatsShareBar('Dropped', 19),
      StatsShareBar('PTW', 124),
    ],
    formats: const [
      StatsShareBar('TV', 253),
      StatsShareBar('Movie', 39),
      StatsShareBar('Others', 38),
    ],
    genres: const [
      StatsShareBar('Drama', 167),
      StatsShareBar('Action', 156),
    ],
    studios: const [StatsShareBar('CloverWorks', 33)],
    sources: const [StatsShareBar('Manga', 100)],
    scoreCounts: const [13, 37, 52, 57, 19, 3, 0, 0, 0, 0],
    likedHated: const [
      StatsSharePick(
        title: 'Sword Art Online',
        personalScore: 7,
        communityScore: 6.9,
      ),
    ],
    monthly: const StatsShareMonthly(months: [
      StatsShareMonth('Jan', 10),
      StatsShareMonth('Feb', 20),
    ]),
  );

  testWidgets('stats share card renders every section and fits', (tester) async {
    tester.view.physicalSize = const Size(400, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.black,
        body: SingleChildScrollView(
          child: ProfileStatsShareCard(data: data),
        ),
      ),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('HIEMAL'), findsOneWidget);
    expect(find.text('Tester'), findsOneWidget);
    expect(find.text('2,320'), findsOneWidget);
    expect(find.text('STATUS BREAKDOWN'), findsOneWidget);
    expect(find.text('FORMATS'), findsOneWidget);
    expect(find.text('TOP GENRES'), findsOneWidget);
    expect(find.text('TOP STUDIOS'), findsOneWidget);
    expect(find.text('TOP SOURCES'), findsOneWidget);
    expect(find.text('I LIKED IT, THEY HATED IT'), findsOneWidget);
    expect(find.text('MONTHLY ACTIVITY'), findsOneWidget);
  });

  testWidgets('stats share card can hide every toggleable section',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        backgroundColor: Colors.black,
        body: SingleChildScrollView(
          child: ProfileStatsShareCard(
            data: data,
            options: const ProfileStatsShareOptions(
              identity: false,
              headline: false,
              entries: false,
              meanScore: false,
              days: false,
              statuses: false,
              formats: false,
              scores: false,
              genres: false,
              studios: false,
              sources: false,
              likedHated: false,
              monthly: false,
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Tester'), findsNothing);
    expect(find.text('STATUS BREAKDOWN'), findsNothing);
    expect(find.text('MONTHLY ACTIVITY'), findsNothing);
  });
}

import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/util/episode_alert_planner.dart';
import 'package:hiemal/util/upcoming_releases.dart';
import 'package:hiemal/widgets/home/anime_calendar.dart';
import 'package:dal_commons/commons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Pre-fix the calendar intersected watching/PTW with LiveChart schedules
// only: a broadcast-only watching title (the planner's fallback path)
// produced the "no scheduled notifications" empty state. These tests pin
// the shared computation (LiveChart preferred, broadcast fallback) and
// the widget rendering from it.
void main() {
  final now = DateTime(2026, 1, 7, 10); // Wednesday, local

  Node node(int id, String title,
          {String? status,
          String? listStatus,
          Broadcast? broadcast,
          int? numEpisodes}) =>
      Node(
        id: id,
        title: title,
        status: status,
        broadcast: broadcast,
        numEpisodes: numEpisodes,
        myListStatus:
            listStatus == null ? null : MyAnimeListStatus(status: listStatus),
      );

  int ts(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;

  group('buildUpcomingReleases', () {
    test('LiveChart future entry wins with its episode number', () async {
      final air = DateTime(2026, 1, 8, 18);
      final releases = await buildUpcomingReleases(
        nodes: [node(1, 'Show A', listStatus: 'watching', numEpisodes: 12)],
        scheduleById: {1: ScheduleData(timestamp: ts(air), episode: 5)},
        now: now,
      );
      expect(releases, hasLength(1));
      expect(releases.single.episode, 5);
      expect(releases.single.airTime, air);
    });

    test('broadcast fallback when LiveChart is missing or past', () async {
      final expected = nextBroadcastLocalTime(
          weekday: 'wednesday', startTime: '23:00', now: now);
      final releases = await buildUpcomingReleases(
        nodes: [
          node(1, 'No Schedule',
              listStatus: 'watching',
              broadcast:
                  Broadcast(dayOfTheWeek: 'wednesday', startTime: '23:00')),
          node(2, 'Stale Schedule',
              listStatus: 'plan_to_watch',
              broadcast:
                  Broadcast(dayOfTheWeek: 'wednesday', startTime: '23:00')),
        ],
        scheduleById: {
          2: ScheduleData(
              timestamp: ts(now.subtract(const Duration(hours: 2))),
              episode: 3),
        },
        now: now,
      );
      expect(releases.map((r) => r.node.id), [1, 2]);
      expect(releases.every((r) => r.airTime == expected), isTrue);
      expect(releases.every((r) => r.episode == null), isTrue);
    });

    test('broadcastForMissing supplies local entries without broadcast',
        () async {
      final releases = await buildUpcomingReleases(
        nodes: [node(7, 'Local Show', listStatus: 'watching')],
        scheduleById: {},
        now: now,
        broadcastForMissing: (id) async =>
            Broadcast(dayOfTheWeek: 'thursday', startTime: '12:00'),
      );
      expect(releases, hasLength(1));
      expect(
          releases.single.airTime,
          nextBroadcastLocalTime(
              weekday: 'thursday', startTime: '12:00', now: now));
    });

    test('drops finished, past-numEpisodes, and out-of-horizon releases',
        () async {
      final releases = await buildUpcomingReleases(
        nodes: [
          node(1, 'Finished',
              status: 'finished_airing', listStatus: 'watching'),
          node(2, 'Done Airing', listStatus: 'watching', numEpisodes: 12),
          node(3, 'Too Far', listStatus: 'watching'),
          node(4, 'Kept', listStatus: 'watching'),
        ],
        scheduleById: {
          1: ScheduleData(timestamp: ts(DateTime(2026, 1, 8, 12)), episode: 1),
          2: ScheduleData(timestamp: ts(DateTime(2026, 1, 8, 12)), episode: 13),
          3: ScheduleData(timestamp: ts(DateTime(2026, 1, 20, 12)), episode: 1),
          4: ScheduleData(timestamp: ts(DateTime(2026, 1, 8, 12)), episode: 2),
        },
        now: now,
      );
      expect(releases.map((r) => r.node.id), [4]);
    });

    test('groups by calendar day, chronological', () async {
      final releases = await buildUpcomingReleases(
        nodes: [
          node(1, 'A', listStatus: 'watching'),
          node(2, 'B', listStatus: 'watching'),
          node(3, 'C', listStatus: 'plan_to_watch'),
        ],
        scheduleById: {
          1: ScheduleData(timestamp: ts(DateTime(2026, 1, 9, 9)), episode: 1),
          2: ScheduleData(timestamp: ts(DateTime(2026, 1, 8, 20)), episode: 4),
          3: ScheduleData(timestamp: ts(DateTime(2026, 1, 8, 8)), episode: 2),
        },
        now: now,
      );
      final grouped = groupUpcomingByDay(releases);
      expect(
          grouped.keys.toList(), [DateTime(2026, 1, 8), DateTime(2026, 1, 9)]);
      expect(grouped[DateTime(2026, 1, 8)]!.map((r) => r.node.id), [3, 2]);
    });
  });

  group('AnimeCalendarWidget', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      dotenv.testLoad(
          fileInput: 'MAL_CLIENT_ID=test\nAPP_CONFIG_URL=https://config.test');
      await S.load(const Locale('en'));
      user = User.fromJson({});
    });

    UpcomingRelease release(int id, String title, DateTime air, int? ep,
            {String listStatus = 'watching'}) =>
        UpcomingRelease(
          node: Node(
            id: id,
            title: title,
            numEpisodes: 12,
            myListStatus: MyAnimeListStatus(status: listStatus),
            mainPicture: Picture(large: 'https://example.invalid/$id.jpg'),
          ),
          scheduleData: ScheduleData(timestamp: ts(air), episode: ep),
          airTime: air,
          episode: ep,
        );

    Future<void> pumpCalendar(WidgetTester tester,
        Future<List<UpcomingRelease>> Function() loader) async {
      tester.view.physicalSize = const Size(1600, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await http.runWithClient(() async {
        await tester.pumpWidget(MaterialApp(
          localizationsDelegates: const [S.delegate],
          home: AnimeCalendarWidget(releasesLoader: loader),
        ));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        tester.takeException();
      }, () => MockClient((_) async => http.Response('{}', 404)));
    }

    testWidgets('lists upcoming episodes grouped by day with episode numbers',
        (tester) async {
      final today = DateTime.now();
      final tomorrow = today.add(const Duration(days: 1));
      final dayAfter = today.add(const Duration(days: 2));
      await pumpCalendar(
        tester,
        () async => [
          release(2, 'Show B',
              DateTime(dayAfter.year, dayAfter.month, dayAfter.day, 9), 1,
              listStatus: 'plan_to_watch'),
          release(1, 'Show A',
              DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 18), 5),
        ],
      );
      expect(find.text('Show A'), findsOneWidget);
      expect(find.text('Show B'), findsOneWidget);
      expect(find.textContaining('Episode 5'), findsOneWidget);
      expect(find.textContaining('Episode 1'), findsWidgets);
      expect(find.textContaining('Anime Calendar'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      tester.takeException();
    });

    testWidgets('empty state only when there are no releases', (tester) async {
      await pumpCalendar(tester, () async => []);
      expect(find.text(S.current.No_Scheduled_Notificatons), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      tester.takeException();
    });

    testWidgets('error state with retry, never blank', (tester) async {
      await pumpCalendar(tester, () async => throw StateError('boom'));
      expect(find.text(S.current.Error_Loading_Content), findsOneWidget);
      expect(find.text(S.current.refresh), findsWidgets);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      tester.takeException();
    });
  });
}

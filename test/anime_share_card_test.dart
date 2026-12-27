import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/util/share_image.dart';
import 'package:hiemal/widgets/common/anime_share_card.dart';
import 'package:hiemal_commons/hiemal_commons.dart';

AnimeShareCardData _data() => AnimeShareCardData(
      title: 'Frieren: Beyond Journey\'s End',
      category: 'anime',
      mediaType: 'TV',
      airStatus: 'finished_airing',
      startYear: 2023,
      malScore: 9.31,
      rank: 1,
      popularity: 142,
      members: 1400000,
      totalEpisodes: 28,
      genres: const ['Adventure', 'Drama', 'Fantasy'],
      studios: const ['Madhouse'],
      synopsis: 'The elf mage Frieren sets out to understand the years she '
          'spent travelling with the hero party.',
      myScore: 10,
      myStatus: 'completed',
      myProgress: 28,
      username: 'sneg',
    );

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('card renders selected fields with no overflow', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 760));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host(HiemalAnimeShareCard(
      data: _data(),
      options: const AnimeShareOptions(
        members: true,
        synopsis: true,
      ),
    )));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Frieren: Beyond Journey\'s End'), findsOneWidget);
    expect(find.text('9.31'), findsOneWidget);
    expect(find.text('#1'), findsOneWidget);
    expect(find.text('#142'), findsOneWidget);
    expect(find.text('1.4M'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    expect(find.text('MY SCORE'), findsOneWidget);
    expect(find.text('COMPLETED'), findsOneWidget);
    expect(find.text('28 / 28 EP'), findsOneWidget);
    expect(find.text('MADHOUSE'), findsNothing);
    expect(find.text('Madhouse'), findsOneWidget);
  });

  testWidgets('a favourite says so, and nothing is cut off', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 820));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host(HiemalAnimeShareCard(
      data: _data(),
      options: const AnimeShareOptions(
          favourite: true, members: true, synopsis: true),
    )));
    await tester.pumpAndSettle();
    expect(find.text('my favourite anime'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(_host(HiemalAnimeShareCard(data: _data())));
    expect(find.text('my favourite anime'), findsNothing);
  });

  testWidgets('turned-off fields disappear from the card', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host(HiemalAnimeShareCard(
      data: _data(),
      options: const AnimeShareOptions(
        malScore: false,
        rank: false,
        popularity: false,
        genres: false,
        studios: false,
        myScore: false,
        myStatus: false,
        myProgress: false,
      ),
    )));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('9.31'), findsNothing);
    expect(find.text('#1'), findsNothing);
    expect(find.text('MY SCORE'), findsNothing);
    expect(find.text('COMPLETED'), findsNothing);
    expect(find.text('28 / 28 EP'), findsNothing);
    expect(find.text('Adventure'), findsNothing);
  });

  testWidgets('card height follows the selected fields', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host(HiemalAnimeShareCard(
      data: _data(),
      options: const AnimeShareOptions(members: true, synopsis: true),
    )));
    await tester.pump();
    final full = tester.getSize(find.byType(HiemalAnimeShareCard)).height;

    await tester.pumpWidget(_host(HiemalAnimeShareCard(
      data: _data(),
      options: const AnimeShareOptions(
        members: false,
        synopsis: false,
        genres: false,
        studios: false,
        myScore: false,
        myStatus: false,
        myProgress: false,
        rank: false,
        popularity: false,
      ),
    )));
    await tester.pump();
    final lean = tester.getSize(find.byType(HiemalAnimeShareCard)).height;
    expect(lean, lessThan(full));
  });

  test('fromContent flattens MAL scores, rank and list status', () {
    final content = AnimeDetailed(
      id: 52991,
      title: 'Frieren',
      mean: 9.31,
      rank: 1,
      popularity: 142,
      numListUsers: 1400000,
      numEpisodes: 28,
      mediaType: 'tv',
      status: 'finished_airing',
      genres: [MalGenre(id: 1, name: 'Adventure')],
      studios: [AnimeStudio(id: 1, name: 'Madhouse')],
    );
    final data = AnimeShareCardData.fromContent(
      content,
      category: 'anime',
      title: 'Frieren',
      listStatus: MyAnimeListStatus(
        status: 'watching',
        score: 9,
        numEpisodesWatched: 12,
      ),
      username: 'sneg',
    );
    expect(data.malScore, 9.31);
    expect(data.rank, 1);
    expect(data.popularity, 142);
    expect(data.members, 1400000);
    expect(data.totalEpisodes, 28);
    expect(data.genres, ['Adventure']);
    expect(data.studios, ['Madhouse']);
    expect(data.myScore, 9);
    expect(data.myStatus, 'watching');
    expect(data.myProgress, 12);
    expect(data.username, 'sneg');
  });

  test('fromContent keeps manga chapters and author names separate', () {
    final content = MangaDetailed(
      id: 2,
      title: 'Berserk',
      numChapters: 380,
      numVolumes: 42,
      authors: [
        MangaAuthors(
          role: 'Story & Art',
          author: AuthorNode(firstName: 'Kentaro', lastName: 'Miura'),
        ),
      ],
    );
    final data = AnimeShareCardData.fromContent(
      content,
      category: 'manga',
      title: 'Berserk',
      listStatus: MyMangaListStatus(
        status: 'reading',
        score: 10,
        numChaptersRead: 120,
      ),
    );
    expect(data.isAnime, isFalse);
    expect(data.myTotal, 380);
    expect(data.myProgress, 120);
    expect(data.authors, ['Kentaro Miura']);
  });

  test('share file names are safe', () {
    expect(HiemalShareImage.safeFileName('Frieren: Beyond Journey\'s End'),
        'Frieren_Beyond_Journeys_End');
    expect(HiemalShareImage.safeFileName('  ???  '), 'hiemal');
  });
}

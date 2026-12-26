import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/pages/userpop.dart';
import 'package:hiemal/screens/contentdetailedscreen.dart';
import 'package:hiemal/screens/generalsearchscreen.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/util/pathutils.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    await S.load(const Locale('en'));
    user = User.fromJson({});
  });

  test('an AniList link opens the same title by its MAL id', () async {
    late Map asked;
    final page = await http.runWithClient(
      () => HiemalPathUtils.handleUri(
          Uri.parse('https://anilist.co/manga/30002/Berserk')),
      () => MockClient((request) async {
        asked = jsonDecode(request.body)['variables'] as Map;
        return http.Response('{"data":{"Media":{"idMal":2}}}', 200);
      }),
    );
    expect(asked, {'id': 30002, 'type': 'MANGA'});
    expect(page, isA<ContentDetailedScreen>());
    expect((page! as ContentDetailedScreen).id, 2);
    expect((page as ContentDetailedScreen).category, 'manga');
  });

  test('and still does when only the path of it arrives', () async {
    // What MainActivity marks and Flutter then hands to an app already open.
    final page = await http.runWithClient(
      () => HiemalPathUtils.handleUri(Uri.parse('/anilist/anime/151384/Kaguya')),
      () => MockClient((_) async =>
          http.Response('{"data":{"Media":{"idMal":52198}}}', 200)),
    );
    expect((page! as ContentDetailedScreen).id, 52198);
  });

  test('an AniList title that MAL lacks opens nothing', () async {
    final page = await http.runWithClient(
      () => HiemalPathUtils.handleUri(Uri.parse('https://anilist.co/anime/5')),
      () => MockClient((_) async =>
          http.Response('{"data":{"Media":{"idMal":null}}}', 200)),
    );
    expect(page, isNull);
  });

  test('when AniList cannot say which one it is, its name is searched',
      () async {
    for (final link in [
      '/anilist/anime/151384/Kaguya-sama-wa-Kokurasetai',
      '/anilist/character/120649/Kaguya-Shinomiya',
    ]) {
      final page = await http.runWithClient(
        () => HiemalPathUtils.handleUri(Uri.parse(link)),
        () => MockClient((_) async => http.Response('busy', 500)),
      );
      expect((page! as GeneralSearchScreen).searchQuery, startsWith('Kaguya'));
    }
  });

  test('MAL links open with and without a last slash', () async {
    for (final link in ['anime/21', 'anime/21/', 'anime/21/One_Piece']) {
      final page = await HiemalPathUtils.handleUri(
          Uri.parse('https://myanimelist.net/$link'));
      expect((page! as ContentDetailedScreen).id, 21, reason: link);
    }
  });

  test('a MAL profile link opens the profile', () async {
    final page = await HiemalPathUtils.handleUri(
        Uri.parse('https://myanimelist.net/profile/SnegOwo'));
    expect((page! as UserPopSlideOpenPage).username, 'SnegOwo');
  });
}

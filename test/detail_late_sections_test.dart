import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/pages/animedetailed/synopsiswidget.dart';
import 'package:hiemal/screens/contentdetailedscreen.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal_commons/commons.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('late sections keep the selected tab and the built sections',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    dotenv.testLoad(
        fileInput: 'MAL_CLIENT_ID=test\nAPP_CONFIG_URL=https://config.test');
    await S.load(const Locale('en'));
    user = User.fromJson({});

    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: const [S.delegate],
        home: ContentDetailedScreen(
          category: 'anime',
          id: 1,
          node: Node(id: 1, title: 'Naruto'),
        ),
      ));
      await tester.pump();

      final dynamic screen = tester.state(find.byType(ContentDetailedScreen));
      // The page html can win the race; its first tab is not a choice.
      screen.updateVisibleSections();
      final early = screen.visibleTabSections.first;
      screen.contentDetailed = AnimeDetailed.fromJson(
          {'id': 1, 'title': 'Naruto', 'synopsis': 'A ninja.'});
      screen.updateVisibleSections();
      await tester.pump(const Duration(seconds: 1));

      TabController tabs() =>
          tester.widget<TabBar>(find.byType(TabBar)).controller!;
      String selected() => screen.visibleTabSections[tabs().index] as String;

      expect(screen.visibleTabSections.first, isNot(early));
      expect(tabs().index, 0);

      final last = (screen.visibleTabSections as List).length - 1;
      expect(last, greaterThan(0));
      tabs().index = last;
      final reading = selected();
      final synopsis = tester.element(find.byType(SysonpsisWidget).first);

      screen.animeDetailedHtml = AnimeDetailedHtml(
        links: [
          AnimeLink(
            name: 'Crunchyroll',
            url: 'https://example.com',
            linkType: LinkType.streaming,
          ),
        ],
      );
      screen.updateVisibleSections();
      await tester.pump(const Duration(seconds: 1));

      expect(screen.visibleTabSections.length, last + 2);
      expect(selected(), reading);
      expect(
          tester.element(find.byType(SysonpsisWidget).first), same(synopsis));

      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(seconds: 5));
      }
      tester.takeException();
    }, () => MockClient((_) => Completer<http.Response>().future));
  });
}

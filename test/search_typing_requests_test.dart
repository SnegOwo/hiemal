import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/screens/generalsearchscreen.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/util/streamutils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('typing in the search box requests live suggestions',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    dotenv.testLoad(
      fileInput: 'MAL_CLIENT_ID=test\nAPP_CONFIG_URL=https://config.test',
    );
    await S.load(const Locale('en'));
    user = User.fromJson({});
    StreamUtils.i.init();

    final requests = <Uri>[];
    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: const [S.delegate],
        supportedLocales: S.delegate.supportedLocales,
        home: const GeneralSearchScreen(autoFocus: false),
      ));
      await tester.pump(const Duration(seconds: 1));
      tester.takeException();

      final baseline = requests.length;
      final field = find.byType(TextFormField);
      for (final text in ['n', 'na', 'nar', 'naru', 'narut', 'naruto']) {
        await tester.enterText(field, text);
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(seconds: 2));
      tester.takeException();

      expect(requests.length, greaterThan(baseline),
          reason: 'typing should request live suggestions');
      expect(
          requests
              .map((u) => u.toString())
              .where((u) => u.contains('limit=31')),
          isEmpty,
          reason: 'suggestions must not trigger the full search request');

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
      tester.takeException();
    }, () {
      return MockClient((request) async {
        requests.add(request.url);
        return http.Response('{}', 404);
      });
    });
  });

  for (final category in ['all', 'character']) {
    testWidgets('a second search in $category suggests again after deleting',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      dotenv.testLoad(
        fileInput: 'MAL_CLIENT_ID=test\nAPP_CONFIG_URL=https://config.test',
      );
      await S.load(const Locale('en'));
      user = User.fromJson({});
      await tester.runAsync(StreamUtils.i.init);
      await http.runWithClient(() async {
        await tester.pumpWidget(MaterialApp(
          localizationsDelegates: const [S.delegate],
          supportedLocales: S.delegate.supportedLocales,
          home: GeneralSearchScreen(
              autoFocus: false, category: category, searchQuery: 'frieren'),
        ));
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        final field = find.byType(TextFormField);
        // With the keyboard, one letter at a time.
        for (final text in ['frier', 'fr', 'f', '', 'n', 'na', 'naruto']) {
          await tester.enterText(field, text);
          await tester.pump(const Duration(milliseconds: 90));
        }
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        tester.takeException();
        expect(find.text('Found naruto'), findsWidgets);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
        tester.takeException();
      }, () {
        return MockClient((request) async {
          final query = request.url.queryParameters['q'];
          if (query == null || !request.url.path.contains('/anime')) {
            return http.Response('{}', 404);
          }
          return http.Response(
              '{"data":[{"node":{"id":20,"title":"Found $query"}}],"paging":{}}',
              200,
              headers: {'content-type': 'application/json'});
        });
      });
    });
  }
}

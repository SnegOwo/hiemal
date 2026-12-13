import 'dart:convert';

import 'package:dal_commons/commons.dart';
import 'package:dal_commons/dal_commons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/api/auth/authresp.dart';
import 'package:hiemal/screens/generalsearchscreen.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/widgets/customfuture.dart';
import 'package:hiemal/widgets/user/contentlistwidget.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

BaseNode _node(String status, int episodes) => BaseNode(
      content: AnimeDetailed(id: 1, title: 'Naruto', numEpisodes: 12),
      myListStatus: MyAnimeListStatus(
          status: status, numEpisodesWatched: episodes),
    );

Widget _host(Widget child, {bool reduceMotion = false}) => MaterialApp(
      localizationsDelegates: const [S.delegate],
      supportedLocales: S.delegate.supportedLocales,
      home: Scaffold(
        body: reduceMotion
            ? MediaQuery(
                data: const MediaQueryData(disableAnimations: true),
                child: child,
              )
            : child,
      ),
    );

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    dotenv.testLoad(
      fileInput: 'MAL_CLIENT_ID=test\nAPP_CONFIG_URL=https://config.test',
    );
    await S.load(const Locale('en'));
    user = User.fromJson({});
    user.status = AuthStatus.AUTHENTICATED;
    user.authResponse = AuthResponse(
      accessToken: 'test-token',
      tokenType: 'Bearer',
      expiresIn: 3600,
      createdTime: DateTime.now(),
    );
  });

  final mockClient = MockClient((request) async {
    if (request.method == 'PUT') {
      return http.Response(
          jsonEncode({'status': 'watching', 'num_episodes_watched': 4}), 200);
    }
    return http.Response('{}', 404);
  });

  testWidgets('episode + tap slides the new count up into place',
      (tester) async {
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      previous?.call(details);
    };
    addTearDown(() => FlutterError.onError = previous);

    await http.runWithClient(() async {
      await tester.pumpWidget(_host(buildBaseNodePageItem(
        'anime',
        PageItem<BaseNode>([_node('watching', 3)]),
        0,
        DisplayType.list_vert,
        gridAxisCount: 1,
        gridHeight: 200,
      )));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('3 Eps'), findsOneWidget);
      expect(find.byType(AnimatedSwitcher), findsWidgets);

      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();

      expect(find.text('4 Eps'), findsOneWidget);
      final incoming = tester.widget<SlideTransition>(find
          .ancestor(
              of: find.text('4 Eps'), matching: find.byType(SlideTransition))
          .first);
      expect(incoming.position.value.dy, greaterThan(0),
          reason: 'an increase enters from below');

      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('3 Eps'), findsNothing);
      expect(find.text('4 Eps'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }, () => mockClient);
  });

  testWidgets('status chip pops on a status change', (tester) async {
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      previous?.call(details);
    };
    addTearDown(() => FlutterError.onError = previous);

    var node = _node('watching', 3);
    late StateSetter rebuild;
    await http.runWithClient(() async {
      await tester.pumpWidget(_host(StatefulBuilder(builder: (context, setState) {
        rebuild = setState;
        return buildBaseNodePageItem(
          'anime',
          PageItem<BaseNode>([node]),
          0,
          DisplayType.list_vert,
          gridAxisCount: 1,
          gridHeight: 200,
        );
      })));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('CW'), findsOneWidget);

      rebuild(() => node = _node('completed', 3));
      await tester.pump();

      final scaleFinder = find.ancestor(
          of: find.text('CMP'), matching: find.byType(ScaleTransition));
      expect(scaleFinder, findsWidgets);
      expect(tester.widget<ScaleTransition>(scaleFinder.first).scale.value,
          lessThan(1),
          reason: 'the chip starts shrunk and pops back to 1');

      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.widget<ScaleTransition>(scaleFinder.first).scale.value,
          closeTo(1, 0.01));

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }, () => mockClient);
  });

  testWidgets('reduce-motion: no chip pop, count still updates',
      (tester) async {
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exceptionAsString().contains('overflowed')) return;
      previous?.call(details);
    };
    addTearDown(() => FlutterError.onError = previous);

    var node = _node('watching', 3);
    late StateSetter rebuild;
    await http.runWithClient(() async {
      await tester.pumpWidget(_host(
        StatefulBuilder(builder: (context, setState) {
          rebuild = setState;
          return buildBaseNodePageItem(
            'anime',
            PageItem<BaseNode>([node]),
            0,
            DisplayType.list_vert,
            gridAxisCount: 1,
            gridHeight: 200,
          );
        }),
        reduceMotion: true,
      ));
      await tester.pump(const Duration(milliseconds: 200));

      rebuild(() => node = _node('completed', 4));
      await tester.pump();
      expect(
          find.ancestor(
              of: find.text('CMP'), matching: find.byType(ScaleTransition)),
          findsNothing);
      expect(find.text('4 Eps'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }, () => mockClient);
  });
}

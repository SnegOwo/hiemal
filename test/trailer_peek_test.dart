import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/api/anilist/anilist_user.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/user/userpref.dart';
import 'package:hiemal/widgets/home/trailer_peek.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  setUp(() async {
    await S.load(const Locale('en'));
    user = User.fromJson({});
  });

  Future<String?> ask(Object? trailer) => http.runWithClient(
      () => AniListUser.trailerOf(5),
      () => MockClient((_) async => http.Response(
          jsonEncode({
            'data': {
              'Media': {'trailer': trailer}
            }
          }),
          200)));

  test('only a real YouTube id gets into the player', () async {
    expect(await ask({'id': '4AoFA19gbLo', 'site': 'youtube'}), '4AoFA19gbLo');
    expect(await ask({'id': 'x123', 'site': 'dailymotion'}), isNull);
    expect(await ask({'id': '"><script>', 'site': 'youtube'}), isNull);
    expect(await ask(null), isNull);
  });

  test('is off until somebody turns it on, and stays on after', () {
    expect(user.pref.trailerPeek, isFalse);
    user.pref.trailerPeek = true;
    final json = jsonDecode(jsonEncode(user.pref)) as Map<String, dynamic>;
    expect(UserPreferences.fromJson(json).trailerPeek, isTrue);
  });

  testWidgets('says so without a trailer, and can still open the page',
      (tester) async {
    var opened = false;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => TrailerPeek(
              node: Node(id: 1, title: 'A show'),
              find: (_) async => null,
              onOpen: () => opened = true,
            ),
          ),
          child: const Text('hold'),
        ),
      ),
    ));
    await tester.tap(find.text('hold'));
    await tester.pumpAndSettle();
    expect(find.text('no trailer for this one.'), findsOneWidget);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(opened, isTrue);
    expect(find.byType(TrailerPeek), findsNothing);
  });
}

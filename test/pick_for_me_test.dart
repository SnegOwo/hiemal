import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/screens/pick_for_me_screen.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal_commons/hiemal_commons.dart';

void main() {
  Future<void> open(WidgetTester tester, int planned) async {
    await S.load(const Locale('en'));
    user = User.fromJson({});
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: PickForMeScreen(
        category: 'anime',
        random: Random(1),
        load: () async => [
          for (var i = 1; i <= planned; i++)
            BaseNode(content: AnimeDetailed(id: i, title: 'Planned number $i')),
        ],
      ),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  String landed(WidgetTester tester) => tester
      .widgetList<Text>(find.textContaining('Planned number'))
      .single
      .data!;

  testWidgets('spins by itself, lands on one, and lands on another next time',
      (tester) async {
    await open(tester, 7);
    expect(tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity).first)
        .opacity, 0);
    await tester.pumpAndSettle();
    final first = landed(tester);
    await tester.tap(find.text('spin'));
    await tester.pumpAndSettle();
    expect(landed(tester), isNot(first));
    expect(tester.takeException(), isNull);
  });

  testWidgets('one title has nothing to spin', (tester) async {
    await open(tester, 1);
    await tester.pumpAndSettle();
    expect(landed(tester), 'Planned number 1');
    await tester.tap(find.text('spin'));
    await tester.pumpAndSettle();
    expect(landed(tester), 'Planned number 1');
  });

  testWidgets('says so when nothing is planned', (tester) async {
    await open(tester, 0);
    expect(find.text('nothing planned yet.'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/widgets/hiemal/character_name.dart';
import 'package:hiemal/widgets/hiemal/hanabi.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    user = User.fromJson({});
  });

  Future<BuildContext> app(WidgetTester tester, Widget body,
      {bool still = false}) async {
    late BuildContext inside;
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: still),
        child: child!,
      ),
      home: Scaffold(body: Center(child: Builder(builder: (context) {
        inside = context;
        return body;
      }))),
    ));
    return inside;
  }

  final january = DateTime(2027, 1, 1, 0, 5);

  testWidgets('fireworks come once a year and never block the app',
      (tester) async {
    var taps = 0;
    final context = await app(tester,
        TextButton(onPressed: () => taps++, child: const Text('underneath')));
    await maybeCelebrateNewYear(context, now: DateTime(2026, 12, 31));
    await tester.pump();
    expect(find.byType(NewYearSky), findsNothing);

    await maybeCelebrateNewYear(context, now: january);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    expect(find.byType(NewYearSky), findsOneWidget);

    // The touch does what it always does, and the sky clears.
    await tester.tap(find.text('underneath'));
    expect(taps, 1);
    await tester.pumpAndSettle();
    expect(find.byType(NewYearSky), findsNothing);

    await maybeCelebrateNewYear(context, now: january);
    await tester.pump();
    expect(find.byType(NewYearSky), findsNothing);
  });

  testWidgets('left alone, they end by themselves', (tester) async {
    final context = await app(tester, const SizedBox());
    await maybeCelebrateNewYear(context, now: january);
    await tester.pumpAndSettle();
    expect(find.byType(NewYearSky), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no fireworks with reduced motion', (tester) async {
    final context = await app(tester, const SizedBox(), still: true);
    await maybeCelebrateNewYear(context, now: january);
    await tester.pump();
    expect(find.byType(NewYearSky), findsNothing);
  });

  const style = TextStyle(fontSize: 36);

  testWidgets('most characters are just their name', (tester) async {
    await app(tester, const CharacterName('Denji Hayakawa', style: style));
    expect(find.byType(GestureDetector), findsNothing);
    expect(find.text('Denji Hayakawa'), findsOneWidget);
  });

  for (final name in [
    'Denji',
    'Koyomi Araragi',
    'Araragi, Koyomi',
    'Subaru Natsuki',
    'Makoto Edamura',
    'Frieren',
    'Mai Sakurajima',
    'Rem',
    'Emilia',
    'Saitama',
    'Thorfinn Karlsefni',
    'Anya Forger',
    'Kaguya Shinomiya',
    'Spike Spiegel',
    'Violet Evergarden',
    'Light Yagami',
    'Naruto Uzumaki',
    'Luffy Monkey D.',
    'Edward Elric',
    'Lawliet, L',
    'Rintarou Okabe',
    'Megumin',
    'Satoru Gojou',
    'Hitori Gotou',
    'Levi',
  ]) {
    testWidgets('$name answers, and is $name again after', (tester) async {
      await app(tester, CharacterName(name, style: style));
      await tester.tap(find.byType(GestureDetector));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 120));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpAndSettle();
      expect(find.text(name), findsWidgets);
      expect(find.bySemanticsLabel(name), findsOneWidget);
    });
  }

  testWidgets('Subaru remembers how many times', (tester) async {
    const name = 'Subaru Natsuki';
    await app(tester, const CharacterName(name, style: style));
    expect(find.textContaining('attempt'), findsNothing);
    await tester.tap(find.byType(GestureDetector));
    await tester.pumpAndSettle();
    expect(find.text('attempt 2'), findsOneWidget);

    // Another day, another page: he does not start again from one.
    await app(tester, const SizedBox());
    await app(tester, const CharacterName(name, style: style));
    await tester.pump();
    expect(find.text('attempt 2'), findsOneWidget);
  });

  testWidgets('and stays plain with reduced motion', (tester) async {
    await app(tester, const CharacterName('Denji', style: style), still: true);
    expect(find.byType(GestureDetector), findsNothing);
  });
}

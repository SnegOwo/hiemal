import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/screens/intro/introscreen.dart';
import 'package:hiemal/user/user.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // Snow loops forever here, so no pumpAndSettle.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
  }

  for (final (width, scale) in [(320.0, 1.0), (360.0, 1.4)]) {
    testWidgets('onboarding can be walked through at $width, text x$scale',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      user = User.fromJson({});
      await S.load(const Locale('en'));
      tester.view.physicalSize = Size(width, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const IntroScreen(),
      ));
      await settle(tester);
      expect(find.text('wipe the ice'), findsOneWidget);

      await tester.tap(find.text("let's go"));
      await settle(tester);
      expect(find.text('25 / 28'), findsOneWidget);
      for (final count in ['26 / 28', '27 / 28', '28 / 28']) {
        await tester.ensureVisible(find.text('+1'));
        await tester.tap(find.text('+1'));
        await settle(tester);
        expect(find.text(count), findsOneWidget);
      }
      expect(find.text('+1'), findsNothing);
      expect(find.textContaining('ten years'), findsOneWidget);

      await tester.tap(find.text('continue'));
      await settle(tester);
      expect(find.text('connect myanimelist'), findsOneWidget);
      await tester.ensureVisible(find.text('AniList'));
      await tester.tap(find.text('AniList'));
      await settle(tester);
      expect(find.text('Connect to AniList'), findsOneWidget);
      await tester.ensureVisible(find.text('local profile'));
      await tester.tap(find.text('local profile'));
      await settle(tester);
      expect(find.text('create my profile'), findsOneWidget);
      await tester.ensureVisible(find.text('MyAnimeList'));
      await tester.tap(find.text('MyAnimeList'));
      await settle(tester);

      await tester.tap(find.text('skip for now'));
      await settle(tester);
      Color ground() =>
          tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor!;
      final dark = ground();
      await tester.ensureVisible(find.text('light'));
      await tester.tap(find.text('light'));
      await settle(tester);
      expect(ground().computeLuminance(), greaterThan(dark.computeLuminance()));

      await tester.tap(find.text('next'));
      await settle(tester);
      expect(find.text('start'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

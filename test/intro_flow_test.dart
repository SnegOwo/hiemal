import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/screens/intro/intro_ice.dart';
import 'package:hiemal/screens/intro/introscreen.dart';
import 'package:hiemal/user/user.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // Snow loops forever here, so no pumpAndSettle.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 600));
    }
  }

  Future<void> open(WidgetTester tester, double width, double scale,
      {bool still = false}) async {
    SharedPreferences.setMockInitialValues({});
    user = User.fromJson({});
    await S.load(const Locale('en'));
    tester.view.physicalSize = Size(width, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale), disableAnimations: still),
        child: child!,
      ),
      home: const IntroScreen(),
    ));
    await tester.pump();
  }

  for (final (width, scale) in [(320.0, 1.0), (360.0, 1.4)]) {
    testWidgets('onboarding can be walked through at $width, text x$scale',
        (tester) async {
      await open(tester, width, scale);
      expect(find.byType(IntroIce), findsOneWidget);
      expect(find.text('myanimelist'), findsNothing);

      // Before it has even finished freezing.
      await tester.tap(find.text("let's go"));
      await settle(tester);
      expect(find.byType(IntroIce), findsNothing);
      expect(find.text('myanimelist').hitTestable(), findsOneWidget);
      expect(find.text('anilist'), findsOneWidget);

      await tester.ensureVisible(find.text('local profile'));
      await tester.tap(find.text('local profile'));
      await settle(tester);
      expect(find.text('create my profile'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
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

  testWidgets('the ice breaks wherever it is touched', (tester) async {
    await open(tester, 360, 1);
    await tester.tapAt(const Offset(12, 90));
    await settle(tester);
    expect(find.byType(IntroIce), findsNothing);
    expect(find.text('myanimelist'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no ice with reduced motion', (tester) async {
    await open(tester, 360, 1, still: true);
    expect(find.byType(IntroIce), findsNothing);
    expect(find.text('myanimelist').hitTestable(), findsOneWidget);
  });
}

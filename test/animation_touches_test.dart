import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/pages/settings/about.dart';
import 'package:hiemal/screens/intro/introscreen.dart';
import 'package:hiemal/user/user.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  setUp(() {
    user = User.fromJson({});
  });

  testWidgets('ready page celebration settles on the picture + start button',
      (tester) async {
    await S.load(const Locale('en'));
    await tester.pumpWidget(const MaterialApp(home: IntroScreen(index: 1)));
    await tester.pump();

    await tester.tap(find.text('skip'));
    await tester.pump();
    // Mid-burst: the picture is already in the tree.
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.byType(CircleAvatar), findsOneWidget);

    // After the 900ms one-shot + switch, everything rests at final state.
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.byType(CircleAvatar), findsOneWidget);
    expect(find.text(S.current.intro_ready_title), findsOneWidget);
    expect(find.text(S.current.intro_start), findsOneWidget);
  });

  testWidgets('ready page under reduce-motion shows the picture without animating',
      (tester) async {
    await S.load(const Locale('en'));
    await tester.pumpWidget(MaterialApp(
      home: const IntroScreen(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
    ));
    await tester.pump();

    await tester.tap(find.text('skip'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(CircleAvatar), findsOneWidget);
    expect(find.text(S.current.intro_ready_title), findsOneWidget);
  });

  testWidgets('about hero renders with version and sparkle painters',
      (tester) async {
    PackageInfo.setMockInitialValues(
      appName: 'test',
      packageName: 'test',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    await S.load(const Locale('en'));
    await tester.pumpWidget(const MaterialApp(home: AboutPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('About app'), findsOneWidget);
    expect(find.textContaining('hiemal |'), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/constant.dart';
import 'package:hiemal/widgets/hiemal/ice_block.dart';
import 'package:hiemal/widgets/hiemal/star_prompt.dart';

void main() {
  testWidgets('support prompt shows the star/report choices once', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navigatorKey,
      theme: hiemalThemeData(hiemalColorScheme(Brightness.dark)),
      home: const Scaffold(body: Center(child: Text('home'))),
    ));
    final result = StarPrompt.showNow(navigatorKey.currentContext!);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('Enjoying Hiemal?'), findsOneWidget);
    expect(find.text('Star the repo'), findsOneWidget);
    expect(find.text('Report an issue'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('get away evil pop-up!!'));
    await tester.pumpAndSettle();
    expect(await result, 'close');
    expect(find.text('Enjoying Hiemal?'), findsNothing);
  });

  testWidgets('three taps break the ice, and the choices never wait for it',
      (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navigatorKey,
      theme: hiemalThemeData(hiemalColorScheme(Brightness.dark)),
      home: const Scaffold(),
    ));
    final result = StarPrompt.showNow(navigatorKey.currentContext!);
    // The ice keeps asking until it is tapped, so nothing settles yet.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('tap to break the ice').hitTestable(), findsOneWidget);
    for (final line in ['again!', 'one more!']) {
      await tester.tap(find.byType(HiemalIceBlock));
      await tester.pumpAndSettle();
      expect(find.text(line), findsOneWidget);
    }
    await tester.tap(find.byType(HiemalIceBlock));
    await tester.pumpAndSettle();
    expect(find.textContaining('free!'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Star the repo'));
    await tester.tap(find.text('Star the repo'));
    await tester.pumpAndSettle();
    expect(await result, 'star');
  });
}

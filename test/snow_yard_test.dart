import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/widgets/hiemal/snow_yard.dart';

void main() {
  Widget host({bool reduce = false, VoidCallback? onTap}) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
              size: const Size(400, 800), disableAnimations: reduce),
          child: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: HiemalSnowYard(
                child: GestureDetector(
                    onTap: onTap, child: const Text('Made with Flutter')),
              ),
            ),
          ),
        ),
      );
  final scene = find.descendant(
      of: find.byType(HiemalSnowYard), matching: find.byType(CustomPaint));

  testWidgets('snow lands, a snowman rises, and then the yard rests',
      (tester) async {
    var links = 0;
    await tester.pumpWidget(host(onTap: () => links++));
    await tester.pumpAndSettle();
    expect(scene, isNot(paints..circle()));

    for (var i = 0; i < 8; i++) {
      await tester.tapAt(const Offset(120, 60));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(scene, paints..circle());
    await tester.pumpAndSettle();
    // No flake is left in the air: these circles are the snowman.
    expect(
        scene,
        paints
          ..circle(radius: 27)
          ..circle(radius: 19));

    await tester.tap(find.text('Made with Flutter'));
    expect(links, 1);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion shows the finished yard, still', (tester) async {
    await tester.pumpWidget(host(reduce: true));
    expect(scene, paints..circle(radius: 27));
    expect(tester.hasRunningAnimations, isFalse);
  });
}

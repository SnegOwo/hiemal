import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/widgets/hiemal/frost_pane.dart';
import 'package:hiemal/widgets/hiemal/setting_tile.dart';

final _wiped = paints
  ..something((method, _) => method == #drawAtlas);

void main() {
  Widget host(Widget child, {bool reduce = false}) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: Scaffold(
            body: Center(child: SizedBox(width: 300, child: child)),
          ),
        ),
      );
  final ice = find.descendant(
      of: find.byType(HiemalFrostPane), matching: find.byType(CustomPaint));

  testWidgets('a finger wipes the ice, which freezes back and then rests',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(host(GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => taps++,
      child: const HiemalFrostPane(child: SizedBox(height: 180)),
    )));
    // The welcome swipe ends by itself, and no frames are left running.
    await tester.pumpAndSettle();
    expect(ice, isNot(_wiped));

    await tester.drag(find.byType(HiemalFrostPane), const Offset(90, 0));
    await tester.pump(const Duration(milliseconds: 16));
    expect(ice, _wiped);
    expect(taps, 0);

    await tester.pumpAndSettle();
    expect(ice, isNot(_wiped));
    await tester.tap(find.byType(HiemalFrostPane));
    expect(taps, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion shows the version with no ice', (tester) async {
    await tester.pumpWidget(host(
        const HiemalFrostPane(child: SizedBox(height: 180)),
        reduce: true));
    expect(ice, findsNothing);
    expect(tester.hasRunningAnimations, isFalse);
  });

  for (final art in SettingArt.values) {
    testWidgets('${art.name} tile plays on touch, settles and opens',
        (tester) async {
      var opened = 0;
      await tester.pumpWidget(host(IntrinsicHeight(
        child: SettingTile(art: art, label: 'Tile', onTap: () => opened++),
      )));
      await tester.pumpAndSettle();

      final finger =
          await tester.startGesture(tester.getCenter(find.text('Tile')));
      await tester.pump();
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pump(const Duration(milliseconds: 120));
      await finger.up();
      await tester.pumpAndSettle();
      expect(opened, 1);
      expect(tester.takeException(), isNull);
    });
  }
}

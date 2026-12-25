import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/widgets/hiemal/frost_in.dart';

void main() {
  Widget host({required bool play, bool reduce = false}) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: Align(
            alignment: Alignment.topLeft,
            child: HiemalFrostIn(
              play: play,
              child: const SizedBox(width: 50, height: 50),
            ),
          ),
        ),
      );
  final box = find.byWidgetPredicate((w) => w is SizedBox && w.width == 50);
  double opacity(WidgetTester t) => t
      .widget<Opacity>(find.descendant(
          of: find.byType(HiemalFrostIn), matching: find.byType(Opacity)))
      .opacity;
  bool blurred(WidgetTester t) => t
      .widget<ImageFiltered>(find.descendant(
          of: find.byType(HiemalFrostIn), matching: find.byType(ImageFiltered)))
      .enabled;

  testWidgets('thaws in, then leaves no blur layer behind', (tester) async {
    await tester.pumpWidget(host(play: true));
    expect(opacity(tester), 0);
    expect(blurred(tester), isTrue);
    expect(tester.getTopLeft(box).dy, 12);

    // A rebuild halfway must not cut the entrance short.
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pumpWidget(host(play: false));
    expect(opacity(tester), lessThan(1));

    await tester.pumpAndSettle();
    expect(opacity(tester), 1);
    expect(blurred(tester), isFalse);
    expect(tester.getTopLeft(box).dy, 0);
  });

  testWidgets('already seen content is just there', (tester) async {
    await tester.pumpWidget(host(play: false));
    expect(opacity(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('reduced motion fades without blur or movement', (tester) async {
    await tester.pumpWidget(host(play: true, reduce: true));
    expect(find.byType(ImageFiltered), findsNothing);
    expect(tester.getTopLeft(box).dy, 0);
    await tester.pumpAndSettle();
    expect(opacity(tester), 1);
  });
}

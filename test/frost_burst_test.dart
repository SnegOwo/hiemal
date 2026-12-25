import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/widgets/hiemal/frost_burst.dart';
import 'package:hiemal/widgets/home/animecard.dart';

void main() {
  Widget host(Widget child, {bool reduce = false}) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: Center(child: child),
        ),
      );
  Widget card(bool completed) => HiemalFrostBurst(
        completed: completed,
        child: const SizedBox(width: 120, height: 180),
      );
  final paint = find.descendant(
      of: find.byType(HiemalFrostBurst), matching: find.byType(CustomPaint));

  testWidgets('finishing a series grows a crystal once', (tester) async {
    await tester.pumpWidget(host(card(false)));
    expect(paint, paintsNothing);

    await tester.pumpWidget(host(card(true)));
    await tester.pump(const Duration(milliseconds: 200));
    expect(paint, paints..line());

    await tester.pumpAndSettle();
    expect(paint, paintsNothing);
    await tester.pumpWidget(host(card(true)));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a title that was already finished stays quiet', (tester) async {
    await tester.pumpWidget(host(card(true)));
    expect(tester.hasRunningAnimations, isFalse);
    expect(paint, paintsNothing);
  });

  testWidgets('reduced motion skips the crystal', (tester) async {
    await tester.pumpWidget(host(card(false), reduce: true));
    await tester.pumpWidget(host(card(true), reduce: true));
    await tester.pump(const Duration(milliseconds: 200));
    expect(paint, paintsNothing);
  });

  testWidgets('episode progress fills instead of jumping', (tester) async {
    Widget bar(double f) => host(SizedBox(
        width: 140,
        height: 200,
        child: Stack(children: [EpisodeWatchProgressBar(fraction: f)])));
    double value() => tester
        .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
        .value!;
    await tester.pumpWidget(bar(.25));
    expect(value(), .25);
    await tester.pumpWidget(bar(.5));
    await tester.pump(const Duration(milliseconds: 160));
    expect(value(), allOf(greaterThan(.25), lessThan(.5)));
    await tester.pumpAndSettle();
    expect(value(), .5);
  });
}
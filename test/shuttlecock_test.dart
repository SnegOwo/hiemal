import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/widgets/hiemal/shuttlecock.dart';

void main() {
  testWidgets('the shuttlecock counts a rally and forgets it on the floor',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: Center(child: HiemalShuttlecock()))));
    final area = tester.getRect(find.byType(HiemalShuttlecock));
    final lying = Offset(area.center.dx, area.bottom - 24);

    // Too far away is a miss.
    await tester.tapAt(area.topLeft + const Offset(20, 20));
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.tapAt(lying);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(find.text('1'), findsNothing);
    await tester.tapAt(lying - const Offset(0, 12));
    await tester.pump();
    expect(find.text('2'), findsOneWidget);

    await tester.pumpAndSettle(const Duration(milliseconds: 16));
    expect(find.text('2'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
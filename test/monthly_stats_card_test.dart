import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/util/monthly_stats.dart';
import 'package:hiemal/widgets/user/monthly_stats_card.dart';

void main() {
  testWidgets('monthly card fits a phone width and scrubs between months',
      (tester) async {
    final data = MonthlyWatchStats.empty(
      category: 'anime',
      now: DateTime(2026, 12),
      count: 3,
    );
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.dark),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 320, child: MonthlyStatsCard(data: data)),
        ),
      ),
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('DECEMBER 2026'), findsOneWidget);
    expect(find.text('THIS MONTH'), findsOneWidget);

    final timeline = find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.label == 'Month timeline');
    final rect = tester.getRect(timeline);
    await tester.tapAt(Offset(rect.left + rect.width / 6, rect.center.dy));
    await tester.pumpAndSettle();
    expect(find.text('OCTOBER 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('older years are one tap away', (tester) async {
    final data = MonthlyWatchStats.empty(now: DateTime(2026, 12), count: 24);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: Brightness.dark),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 296, child: MonthlyStatsCard(data: data)),
        ),
      ),
    ));
    await tester.tap(find.byTooltip('a year back'));
    await tester.pumpAndSettle();
    expect(find.text('DECEMBER 2025'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // There is nothing further back.
    await tester.tap(find.byTooltip('a year back'));
    await tester.pumpAndSettle();
    expect(find.text('DECEMBER 2025'), findsOneWidget);
    await tester.tap(find.byTooltip('a year on'));
    await tester.pumpAndSettle();
    expect(find.text('THIS MONTH'), findsOneWidget);
  });
}

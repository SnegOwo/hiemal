import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/pages/userpage.dart';
import 'package:hiemal/user/user.dart';

void main() {
  late List<String> picks;

  Future<void> show(WidgetTester tester, {bool still = false}) async {
    picks = [];
    await S.load(const Locale('en'));
    user = User.fromJson({});
    var category = 'anime';
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: still),
        child: child!,
      ),
      home: Scaffold(
        body: Center(
          child: StatefulBuilder(
            builder: (context, setState) => AnimeMangaChangeWidget(
              category: category,
              onCategoryChange: (value) {
                picks.add(value);
                setState(() => category = value);
              },
            ),
          ),
        ),
      ),
    ));
  }

  testWidgets('a tap slides over, then switches once', (tester) async {
    await show(tester);
    await tester.tap(find.text('manga'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(picks, isEmpty);
    await tester.pumpAndSettle();
    expect(picks, ['manga']);
  });

  testWidgets('changing your mind midway does not switch', (tester) async {
    await show(tester);
    await tester.tap(find.text('manga'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tap(find.text('anime'));
    await tester.pumpAndSettle();
    expect(picks, isEmpty);
  });

  testWidgets('it can be dragged', (tester) async {
    await show(tester);
    await tester.drag(find.text('anime'), const Offset(90, 0));
    await tester.pumpAndSettle();
    expect(picks, ['manga']);
  });

  testWidgets('switches at once with reduced motion', (tester) async {
    await show(tester, still: true);
    await tester.tap(find.text('manga'));
    await tester.pump();
    expect(picks, ['manga']);
  });
}

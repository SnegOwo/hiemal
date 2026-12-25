import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/util/scroll_to_top.dart';

void main() {
  final root = GlobalKey();
  Widget list(ScrollController c) => ListView.builder(
        controller: c,
        itemCount: 500,
        itemBuilder: (_, i) => SizedBox(height: 100, child: Text('row $i')),
      );
  Widget host(Widget child, {bool reduce = false}) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: Scaffold(body: SizedBox(key: root, child: child)),
        ),
      );

  testWidgets('glides the visible page up and leaves hidden tabs alone',
      (tester) async {
    final shown = ScrollController(), hidden = ScrollController();
    addTearDown(shown.dispose);
    addTearDown(hidden.dispose);
    await tester.pumpWidget(host(Stack(children: [
      Offstage(offstage: true, child: list(hidden)),
      Offstage(offstage: false, child: list(shown)),
    ])));
    shown.jumpTo(20000);
    hidden.jumpTo(300);
    await tester.pump();

    scrollToTop(root.currentContext!);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(shown.offset, allOf(greaterThan(0), lessThan(1000)));
    await tester.pumpAndSettle();
    expect(shown.offset, 0);
    expect(hidden.offset, 300);
  });

  testWidgets('brings a nested header and its list back', (tester) async {
    await tester.pumpWidget(host(NestedScrollView(
      headerSliverBuilder: (_, __) => [
        const SliverToBoxAdapter(
            child: SizedBox(height: 200, child: Text('head')))
      ],
      body: ListView.builder(
        itemCount: 100,
        itemBuilder: (_, i) => SizedBox(height: 100, child: Text('row $i')),
      ),
    )));
    await tester.drag(find.byType(NestedScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('row 0').hitTestable(), findsNothing);
    scrollToTop(root.currentContext!);
    await tester.pumpAndSettle();
    expect(find.text('head').hitTestable(), findsOneWidget);
    expect(find.text('row 0').hitTestable(), findsOneWidget);
  });

  testWidgets('reduced motion jumps', (tester) async {
    final c = ScrollController();
    addTearDown(c.dispose);
    await tester.pumpWidget(host(list(c), reduce: true));
    c.jumpTo(900);
    await tester.pump();
    scrollToTop(root.currentContext!);
    expect(c.offset, 0);
  });
}

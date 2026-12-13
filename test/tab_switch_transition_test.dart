import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/widgets/tab_switch_transition.dart';

/// Minimal stand-in for HomeScreen's tab bar: same `_selectTab` direction
/// logic, driving the real [TabSwitchTransition] around an [IndexedStack].
class _Harness extends StatefulWidget {
  const _Harness({this.reduceMotion = false});
  final bool reduceMotion;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  int index = 0;
  int direction = 0;

  void _select(int value) {
    direction = value > index ? 1 : (value < index ? -1 : 0);
    setState(() => index = value);
  }

  @override
  Widget build(BuildContext context) {
    final body = Column(
      children: [
        Expanded(
          child: TabSwitchTransition(
            tabIndex: index,
            direction: direction,
            child: IndexedStack(
              index: index,
              children: [
                for (var i = 0; i < 5; i++) Center(child: Text('Tab $i')),
              ],
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            for (var i = 0; i < 5; i++)
              TextButton(
                key: ValueKey('nav$i'),
                onPressed: () => _select(i),
                child: Text('nav$i'),
              ),
          ],
        ),
      ],
    );
    return MaterialApp(
      home: Scaffold(
        body: widget.reduceMotion
            ? MediaQuery(
                data: const MediaQueryData(disableAnimations: true),
                child: body,
              )
            : body,
      ),
    );
  }
}

// During the outgoing phase two slots exist (hidden incoming first,
// visible outgoing last); the visible animation values are the last ones.
double _dx(WidgetTester tester) {
  final t = tester
      .widgetList<Transform>(find.descendant(
          of: find.byType(TabSwitchTransition),
          matching: find.byType(Transform)))
      .last;
  return t.transform.getTranslation().x;
}

double _opacity(WidgetTester tester) {
  return tester
      .widgetList<Opacity>(find.descendant(
          of: find.byType(TabSwitchTransition),
          matching: find.byType(Opacity)))
      .last
      .opacity;
}

List<int> _stackIndices(WidgetTester tester) => tester
    .widgetList<IndexedStack>(find.byType(IndexedStack))
    .map((s) => s.index!)
    .toList();

void main() {
  testWidgets('higher tab slides in from the right, lower from the left',
      (tester) async {
    await tester.pumpWidget(const _Harness());
    expect(find.byType(TabSwitchTransition), findsOneWidget);
    expect(find.byType(IndexedStack), findsOneWidget);
    expect(_dx(tester), 0);

    // 0 -> 4. Outgoing phase (~90ms): old tab still shown, fading out
    // while swishing opposite the travel direction (-x for dir +1).
    await tester.tap(find.byKey(const ValueKey('nav4')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    var transition =
        tester.widget<TabSwitchTransition>(find.byType(TabSwitchTransition));
    expect(transition.direction, 1);
    expect(_stackIndices(tester), containsAllInOrder([4, 0]));
    expect(_dx(tester), lessThan(0));
    expect(_dx(tester), greaterThanOrEqualTo(-12));
    expect(_opacity(tester), lessThan(1));
    expect(_opacity(tester), greaterThan(0));

    // Incoming phase: new tab slides in from the right (+x), fading in.
    await tester.pump(const Duration(milliseconds: 60));
    expect(_stackIndices(tester), [4]);
    expect(find.text('Tab 4'), findsOneWidget);
    expect(_dx(tester), greaterThan(0));
    expect(_dx(tester), lessThanOrEqualTo(24));
    expect(_opacity(tester), lessThan(1));

    await tester.pump(const Duration(milliseconds: 210));
    expect(_dx(tester), 0);
    expect(_opacity(tester), 1);
    // IndexedStack was never unmounted, so tab state survives the switch.
    expect(find.byType(IndexedStack), findsOneWidget);

    // 4 -> 0: reverse. Outgoing swishes right (+x), incoming from left.
    await tester.tap(find.byKey(const ValueKey('nav0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    transition =
        tester.widget<TabSwitchTransition>(find.byType(TabSwitchTransition));
    expect(transition.direction, -1);
    expect(_stackIndices(tester), containsAllInOrder([0, 4]));
    expect(_dx(tester), greaterThan(0));
    expect(_dx(tester), lessThanOrEqualTo(12));
    expect(_opacity(tester), lessThan(1));

    await tester.pump(const Duration(milliseconds: 60));
    expect(_stackIndices(tester), [0]);
    expect(find.text('Tab 0'), findsOneWidget);
    expect(_dx(tester), lessThan(0));
    expect(_dx(tester), greaterThanOrEqualTo(-24));
    expect(_opacity(tester), lessThan(1));

    await tester.pump(const Duration(milliseconds: 210));
    expect(_dx(tester), 0);
    expect(_opacity(tester), 1);
  });

  testWidgets('reduce motion is a plain 120ms fade with no slide',
      (tester) async {
    await tester.pumpWidget(const _Harness(reduceMotion: true));
    await tester.tap(find.byKey(const ValueKey('nav4')));
    await tester.pump();
    // Instant swap, plain fade: no outgoing hold, no translation ever.
    expect(_stackIndices(tester), [4]);
    expect(_dx(tester), 0);
    expect(_opacity(tester), lessThan(1));

    await tester.pump(const Duration(milliseconds: 120));
    expect(_dx(tester), 0);
    expect(_opacity(tester), 1);
  });
}

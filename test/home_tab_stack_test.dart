import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/widgets/home_tab_stack.dart';

class _Probe extends StatefulWidget {
  const _Probe(this.label, this.onMount);
  final String label;
  final VoidCallback onMount;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  Widget build(BuildContext context) => Text('Page ${widget.label}');
}

class _Harness extends StatefulWidget {
  const _Harness({required this.pages});
  final Map<int, Widget> pages;

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  int index = 0;

  void select(int value) => setState(() => index = value);

  @override
  Widget build(BuildContext context) => MaterialApp(
        home: Scaffold(
          body: HomeTabStack(index: index, children: widget.pages),
        ),
      );
}

Finder _inPage(int index, Type type) => find.descendant(
      of: find.byKey(ValueKey('homeTabTicker-$index'), skipOffstage: false),
      matching: find.byType(type),
      skipOffstage: false,
    );

double _opacity(WidgetTester tester, int index) =>
    tester.widget<Opacity>(_inPage(index, Opacity).first).opacity;

double _dx(WidgetTester tester, int index) => tester
    .widget<Transform>(_inPage(index, Transform).first)
    .transform
    .getTranslation()
    .x;

void main() {
  testWidgets('switch keeps one mounted page per tab and pauses hidden tickers',
      (tester) async {
    var mounts0 = 0;
    var mounts1 = 0;
    var mounts2 = 0;
    await tester.pumpWidget(_Harness(pages: {
      0: _Probe('0', () => mounts0++),
      1: _Probe('1', () => mounts1++),
      2: _Probe('2', () => mounts2++),
    }));

    expect(mounts0, 1);
    expect(mounts1, 1);
    expect(mounts2, 1);
    Offstage stage(int index) => tester.widget<Offstage>(
        find.byKey(ValueKey('homeTabOffstage-$index'), skipOffstage: false));
    TickerMode ticker(int index) => tester.widget<TickerMode>(
        find.byKey(ValueKey('homeTabTicker-$index'), skipOffstage: false));
    expect(stage(0).offstage, false);
    expect(stage(1).offstage, true);
    expect(ticker(0).enabled, true);
    expect(ticker(1).enabled, false);

    final state = tester.state<_HarnessState>(find.byType(_Harness));
    state.select(1);
    await tester.pump();
    // The clock starts a frame later, once the new page is built.
    expect(_opacity(tester, 0), 1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    // The old page stays mounted once; it is faded, swished, and both
    // visible pages are blurred.
    expect(mounts0, 1);
    expect(mounts1, 1);
    expect(mounts2, 1);
    expect(_dx(tester, 0), lessThan(0));
    expect(_dx(tester, 1), greaterThan(0));
    expect(_opacity(tester, 0), lessThan(1));
    expect(_opacity(tester, 1), greaterThan(0));
    expect(_opacity(tester, 1), lessThan(1));
    expect(ticker(0).enabled, false);
    // Tickers freeze while the two pages are composited, so their blur
    // layers stay reusable.
    expect(ticker(1).enabled, false);
    expect(
        tester
            .widgetList<ImageFiltered>(find.byType(ImageFiltered))
            .where((f) => f.enabled),
        isNotEmpty);

    await tester.pump(const Duration(milliseconds: 480));
    await tester.pump();

    expect(mounts0, 1);
    expect(stage(0).offstage, true);
    expect(stage(1).offstage, false);
    expect(_dx(tester, 1), 0);
    expect(_opacity(tester, 1), 1);
    expect(ticker(1).enabled, true);
    expect(
        tester
            .widgetList<ImageFiltered>(find.byType(ImageFiltered))
            .where((f) => f.enabled),
        isEmpty);
  });

  testWidgets('rapid taps settle on the last tab without remounting',
      (tester) async {
    final mounts = <int, int>{0: 0, 1: 0, 2: 0};
    await tester.pumpWidget(_Harness(pages: {
      for (final i in mounts.keys)
        i: _Probe('$i', () => mounts[i] = mounts[i]! + 1),
    }));
    final state = tester.state<_HarnessState>(find.byType(_Harness));

    state.select(2);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 70));
    state.select(1);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 70));
    state.select(2);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 480));
    await tester.pump();

    expect(mounts, {0: 1, 1: 1, 2: 1});
    expect(
        tester
            .widget<Offstage>(find.byKey(const ValueKey('homeTabOffstage-2'),
                skipOffstage: false))
            .offstage,
        false);
    expect(_opacity(tester, 2), 1);
    expect(afterSettledIndex(tester), 2);
  });
}

int? afterSettledIndex(WidgetTester tester) =>
    tester.widget<HomeTabStack>(find.byType(HomeTabStack)).index;

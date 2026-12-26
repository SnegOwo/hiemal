import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/widgets/hiemal/profile_switch_transition.dart';

void main() {
  for (final still in const [false, true]) {
    testWidgets('one name turns into the other, still: $still', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final key = GlobalKey<ProfileSwitchCurtainState>();
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: child!),
        home: Stack(children: [
          const Text('the page'),
          ProfileSwitchCurtain(key: key, from: 'MyAnimeList', to: 'AniList'),
        ]),
      ));
      expect(find.text('AniList'), findsNothing);
      var closed = false;
      key.currentState!.close().then((_) => closed = true);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 120));
        expect(tester.takeException(), isNull);
      }
      expect(closed, isTrue);
      expect(find.text('AniList'), findsOneWidget);
      expect(find.text('MyAnimeList'), findsNothing);
      key.currentState!.open();
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      expect(find.text('AniList'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}

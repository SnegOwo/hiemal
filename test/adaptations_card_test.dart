import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/pages/animedetailed/adaptations.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal_commons/hiemal_commons.dart';

void main() {
  const long =
      'Futsutsuka na Akujo dewa Gozaimasu ga: Suuguu Chouso Torikae Den';

  for (final scale in [1.0, 1.6]) {
    testWidgets('a long adaptation title stays clear of its kind (x$scale)',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await S.load(const Locale('en'));
      user = User.fromJson({});
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: AdaptationsWidget(nodes: [
            Node(id: 1, title: long, nodeCategory: 'light_novel'),
            Node(id: 2, title: 'Short', nodeCategory: 'manga'),
          ]),
        ),
      ));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final title = tester.getRect(find.text(long));
      final kind = tester.getRect(find.text('light novel'));
      expect(title.bottom, lessThanOrEqualTo(kind.top));
      expect(title.height, greaterThan(15));
    });
  }
}

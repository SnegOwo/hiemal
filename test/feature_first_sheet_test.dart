import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/widgets/home/feature_first.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    dotenv.testLoad(
      fileInput: 'MAL_CLIENT_ID=test\nAPP_CONFIG_URL=https://config.test',
    );
    await S.load(const Locale('en'));
    user = User.fromJson({});
  });

  for (final height in [568.0, 640.0, 900.0]) {
    testWidgets('new features sheet fits 320x$height without scrolling',
        (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = Size(320, height);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: const [S.delegate],
        supportedLocales: S.delegate.supportedLocales,
        home: const Scaffold(body: FeatureShowCase()),
      ));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(find.byType(ListView), findsNothing);
      // Every page has to fit, down to the choices at the end.
      while (find.text('next').evaluate().isNotEmpty) {
        await tester.tap(find.text('next'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('next').evaluate().length +
            find.text('got it').evaluate().length, 1);
      }
      expect(find.text('got it').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('shows once per version, for old and new users', (tester) async {
    expect(await shouldShowWhatsNew(), isTrue);
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(
      navigatorKey: key,
      localizationsDelegates: const [S.delegate],
      home: const Scaffold(),
    ));
    key.currentState!.push(
        MaterialPageRoute<void>(builder: (_) => const FeatureShowCase()));
    await tester.pumpAndSettle();
    key.currentState!.pop();
    await tester.pumpAndSettle();
    expect(await shouldShowWhatsNew(), isFalse);

    SharedPreferences.setMockInitialValues({'whats_new_seen': '0.1.4-alpha'});
    expect(await shouldShowWhatsNew(), isTrue);
  });
}

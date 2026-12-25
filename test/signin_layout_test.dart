import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/widgets/user/signinpage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final (size, scale) in [
    (const Size(640, 320), 1.0),
    (const Size(320, 568), 2.0),
  ]) {
    testWidgets('sign-in fits $size at text scale $scale', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      dotenv.testLoad(
          fileInput: 'MAL_CLIENT_ID=test\nAPP_CONFIG_URL=https://config.test');
      await S.load(const Locale('en'));
      user = User.fromJson({});
      await tester.pumpWidget(MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const Scaffold(body: SigninWidget()),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('sign in with anilist'));
      await tester.pumpAndSettle();
      expect(find.text('sign in with anilist').hitTestable(), findsOneWidget);
    });
  }
}
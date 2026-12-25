import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/pages/userpage.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/widgets/hiemal/profile_switch_button.dart';
import 'package:hiemal/widgets/homeappbar.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  // A Galaxy M32 is 360 to 411dp wide, depending on its screen zoom.
  for (final (width, scale) in [(360.0, 1.0), (360.0, 1.3), (411.0, 1.0)]) {
    testWidgets('anime/manga keeps its shape at ${width}dp, text x$scale',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      await S.load(const Locale('en'));
      user = User.fromJson({});
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: const [S.delegate],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: AppBarHome(
            titleWidget: Flexible(
              flex: 100,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: AnimeMangaChangeWidget(
                    category: 'anime', onCategoryChange: (_) {}),
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(ProfileSwitchButton), findsOneWidget);

      final toggle = tester.getRect(find.byType(AnimeMangaChangeWidget));
      // It is 144 wide on its own; the account button needs about 54 more.
      expect(toggle.width, greaterThan(140));
      final search = tester.getRect(find.byIcon(Icons.search));
      expect(search.left - toggle.right, greaterThan(54));
      // The last icon sits at the edge, not somewhere in the middle.
      final settings = tester.getRect(find.byIcon(Icons.settings_outlined));
      expect(width - settings.right, lessThan(28));
    });
  }
}

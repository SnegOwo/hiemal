import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/screens/local_profile_screen.dart';
import 'package:hiemal/util/local_profile_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    dotenv.testLoad(
      fileInput: 'MAL_CLIENT_ID=test\nAPP_CONFIG_URL=https://config.test',
    );
    await S.load(const Locale('en'));
  });

  testWidgets('local list reloads when the library changes, and has a poster mode',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      final tmp = await Directory.systemTemp.createTemp('hiemal_local_live_');
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (_) async => tmp.path,
      );
      await LocalProfileService.i.createProfile(name: 'live');
      await LocalProfileService.i.recordWatched(
        1,
        'Live Show',
        episodes: 3,
        status: 'watching',
        score: 8,
      );
    });

    await tester.pumpWidget(const MaterialApp(
      home: LocalProfileScreen(listOnly: true),
    ));
    await tester.pump();
    expect(find.text('Live Show'), findsOneWidget);
    expect(find.textContaining('3 eps'), findsOneWidget);

    // A write from another screen (detail edit, quick +1) notifies the list.
    await tester.runAsync(() async {
      await LocalProfileService.i.recordWatched(
        1,
        'Live Show',
        episodes: 4,
        status: 'watching',
        score: 8,
      );
    });
    await tester.pump();
    expect(find.textContaining('4 eps'), findsOneWidget);

    // The list tab now owns the same 2-column cover mode as the MAL list.
    await tester.tap(find.byIcon(Icons.grid_view_rounded));
    await tester.pump();
    expect(find.text('EP 4'), findsOneWidget);
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    expect(find.byIcon(Icons.remove_rounded), findsOneWidget);
  });
}

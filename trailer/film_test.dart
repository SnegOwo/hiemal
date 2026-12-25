import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/screens/year_recap_screen.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/util/year_recap.dart';
import 'package:hiemal/widgets/hiemal/poster_flock.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Films the real screens, one exact frame at a time.
/// FILM_POSTERS: a folder with list.json. FILM_OUT: where the frames go.
final posters = Platform.environment['FILM_POSTERS'] ?? '';
final out = Platform.environment['FILM_OUT'] ?? '';
final fps = int.parse(Platform.environment['FILM_FPS'] ?? '4');
final count = int.parse(Platform.environment['FILM_COUNT'] ?? '64');
final size = () {
  final parts = (Platform.environment['FILM_SIZE'] ?? '412x915').split('x');
  return Size(double.parse(parts[0]), double.parse(parts[1]));
}();
final ratio = double.parse(Platform.environment['FILM_RATIO'] ?? '1');

Future<void> loadFonts() async {
  for (final (family, files) in [
    ('Geist', ['assets/fonts/Geist-Variable.ttf']),
    ('Poppins', ['assets/fonts/Poppins-Bold.ttf']),
    ('PressStart2P', ['assets/fonts/PressStart2P-Regular.ttf']),
    ('MaterialIcons', ['fonts/MaterialIcons-Regular.otf']),
  ]) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(rootBundle.load(file));
    }
    await loader.load();
  }
}

List<BaseNode> year() {
  final all = (jsonDecode(File('$posters/list.json').readAsStringSync()) as List)
      .cast<Map<String, dynamic>>();
  return [
    for (final (i, it) in all.take(count).indexed)
      BaseNode(
        content: AnimeDetailed(
          id: it['id'],
          title: it['title'],
          mean: (it['mean'] as num).toDouble(),
          averageEpisodeDuration: it['duration'],
          mainPicture: Picture(large: it['file'], medium: it['file']),
          myListStatus: MyAnimeListStatus(
            status: 'completed',
            score: const [10, 9, 8, 10, 7, 9, 8, 10, 6, 8, 9, 5, 7, 8, 10, 4][
                (i * 7) % 16],
            numEpisodesWatched: (it['episodes'] as int).clamp(1, 26),
            finishDate: DateTime(2026, 1 + i % 12, 1 + (i * 5) % 27),
          ),
        ),
      ),
  ];
}

void main() {
  testWidgets('the year', (tester) async {
    await tester.runAsync(loadFonts);
    SharedPreferences.setMockInitialValues({});
    await S.load(const Locale('en'));
    user = User.fromJson({});
    PosterImages.open = (url) => FileImage(File(url));
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 28, bottom: 16);
    addTearDown(tester.view.reset);
    final screen = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: screen,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: YearRecapScreen(
            recap: YearRecap.from(year(), 2026)!, name: 'sneg'),
      ),
    ));
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
      await tester.pump(Duration.zero);
    }
    var frame = 0;
    Future<void> film(double seconds, [void Function(double t)? act]) async {
      final frames = (seconds * fps).round();
      for (var i = 0; i < frames; i++) {
        act?.call(i / frames);
        await tester.pump(Duration(microseconds: 1000000 ~/ fps));
        await tester.runAsync(() async {
          final box = screen.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final image = await box.toImage(pixelRatio: ratio);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          File('$out/${'${frame++}'.padLeft(5, '0')}.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }
    }

    Future<void> next() =>
        tester.tapAt(Offset(size.width * .85, size.height * .3));
    await film(3);
    for (var page = 0; page < 6; page++) {
      await next();
      await film(3.5);
    }
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(minutes: 30)), skip: out.isEmpty);
}

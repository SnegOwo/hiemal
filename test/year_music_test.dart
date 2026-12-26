import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hiemal/util/year_music.dart';
import 'package:hiemal/util/year_song.dart';

void main() {
  test('a song is composed once and kept', () async {
    final song = YearSong.of([80, 90, 70, 60, 95],
        seed: 11, poster: (show, time) => show);
    final file = File(await YearMusic.fileOf(song));
    final frames = (YearSong.length * YearSong.rate).round();
    expect(file.lengthSync(), frames * 8);
    final made = file.lastModifiedSync();
    expect(await YearMusic.fileOf(song), file.path);
    expect(file.lastModifiedSync(), made);
    expect(File('${file.path}.part').existsSync(), isFalse);
  });
}

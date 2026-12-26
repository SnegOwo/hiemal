import 'dart:io';

import 'package:flutter/foundation.dart' show compute;
import 'package:hiemal/util/year_recap.dart';
import 'package:hiemal/util/year_song.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The song of a year, composed once and kept until the year changes.
class YearMusic {
  YearMusic._();

  static const _key = 'recap_music';
  static final _files = <String, Future<String>>{};

  static Future<bool> get wanted async =>
      (await SharedPreferences.getInstance()).getBool(_key) ?? true;

  static Future<void> want(bool on) async =>
      (await SharedPreferences.getInstance()).setBool(_key, on);

  static int posters(YearRecap recap) => recap.titles.length.clamp(91, 140);

  static int seed(YearRecap recap) =>
      recap.titles.fold(0, (sum, title) => sum + title.id);

  static YearSong songOf(YearRecap recap) {
    final cast = recap.cast;
    final count = posters(recap);
    // As far as there are posters, in the order they were watched.
    final playing = [
      for (final title in recap.titles)
        if (cast.indexOf(title) < count) title,
    ];
    return YearSong.of(
      [for (final title in playing) title.mine * 10 + title.mean],
      seed: seed(recap),
      // A short list has every poster more than once: they take turns.
      poster: (show, time) {
        final first = cast.indexOf(playing[show]);
        final turns = (count - 1 - first) ~/ cast.length + 1;
        return first + cast.length * (time % turns);
      },
    );
  }

  /// Where the sound is: the calm part, then the song. A slow phone needs a few
  /// seconds for it, so this is asked for before anyone listens.
  static Future<String> fileOf(YearSong song) {
    final name = song.name;
    return _files[name] ??= _compose(song, name).onError((error, stack) {
      _files.remove(name);
      Error.throwWithStackTrace(error!, stack);
    });
  }

  static Future<String> _compose(YearSong song, String name) async {
    final folder = Directory('${Directory.systemTemp.path}/year_song');
    final file = File('${folder.path}/$name.pcm');
    if (!await file.exists()) {
      if (await folder.exists()) await folder.delete(recursive: true);
      await folder.create(recursive: true);
      await compute(_write, (song, file.path));
    }
    return file.path;
  }

  static void _write((YearSong, String) job) {
    final (song, path) = job;
    final parts = song.render();
    // Under its own name only once it is all there.
    File('$path.part')
      ..writeAsBytesSync(parts.calm)
      ..writeAsBytesSync(parts.song, mode: FileMode.append)
      ..renameSync(path);
  }
}

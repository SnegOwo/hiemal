import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:hiemal/util/year_recap.dart';
import 'package:hiemal/util/year_song.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Soft, loud and bright, in that order.
enum YearMood { snow, fire, dawn }

/// A song that comes with the app. What it is, is written in
/// assets/music/songs.json; how to change one, in the README next to it.
class YearTune {
  const YearTune({
    required this.asset,
    required this.icon,
    required this.title,
    required this.artist,
    required this.link,
    required this.bpm,
    required this.chorus,
  });

  final String asset;

  /// White on nothing; the app gives it its colour.
  final String icon;
  final String title;
  final String artist;
  final String link;
  final double bpm;

  /// Seconds into the file, on a beat.
  final double chorus;
}

/// The music of a year: which song suits it, and how the posters play it.
class YearMusic {
  YearMusic._();

  static const _key = 'recap_music';
  static const _moodKey = 'recap_mood';

  static Future<bool> get wanted async =>
      (await SharedPreferences.getInstance()).getBool(_key) ?? true;

  static Future<void> want(bool on) async =>
      (await SharedPreferences.getInstance()).setBool(_key, on);

  static Future<Map<YearMood, YearTune>> tunes() async {
    final json = jsonDecode(
        await rootBundle.loadString('assets/music/songs.json', cache: false));
    return {
      for (final mood in YearMood.values)
        if (json[mood.name] case final Map song)
          mood: YearTune(
            asset: 'assets/music/${song['file']}',
            icon: 'assets/music/${song['icon']}',
            title: '${song['title'] ?? ''}',
            artist: '${song['artist'] ?? ''}',
            link: '${song['link'] ?? ''}',
            bpm: (song['bpm'] as num).toDouble(),
            chorus: (song['chorus'] as num).toDouble(),
          ),
    };
  }

  /// What was picked by hand for this year, or what suits it.
  static Future<YearMood> moodOf(YearRecap recap) async {
    final prefs = await SharedPreferences.getInstance();
    final kept = prefs.getString('${_moodKey}_${recap.year}');
    return YearMood.values.asNameMap()[kept] ?? guess(recap);
  }

  static Future<void> pick(YearRecap recap, YearMood mood) async =>
      (await SharedPreferences.getInstance())
          .setString('${_moodKey}_${recap.year}', mood.name);

  static const _sounds = {
    YearMood.snow: {
      'romance', 'drama', 'slice of life', 'iyashikei', 'love polygon', //
      'girls love', 'boys love', 'romantic subtext',
    },
    YearMood.dawn: {
      'comedy', 'adventure', 'fantasy', 'school', 'gag humor', 'isekai', //
      'music', 'sports', 'cgdct', 'mahou shoujo',
    },
    YearMood.fire: {
      'action', 'horror', 'suspense', 'thriller', 'gore', 'psychological', //
      'military', 'mecha', 'survival', 'combat sports', 'super power',
    },
  };

  /// How many of all anime have one of those. Nearly everything is a comedy or
  /// an adventure, so that says less about somebody.
  static const _usual = {
    YearMood.snow: .42,
    YearMood.dawn: .8,
    YearMood.fire: .5,
  };

  static YearMood guess(YearRecap recap) {
    var best = YearMood.dawn;
    var most = -1.0;
    for (final mood in YearMood.values) {
      var sum = 0.0, all = 0.0;
      for (final title in recap.titles) {
        // A favourite says more than something that was only finished.
        final weight = title.mine > 0 ? title.mine * title.mine / 50 : 1.0;
        all += weight;
        if (title.genres.any(_sounds[mood]!.contains)) sum += weight;
      }
      final share = sum / all / _usual[mood]!;
      if (share > most) (best, most) = (mood, share);
    }
    return most <= 0 ? YearMood.dawn : best;
  }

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
}

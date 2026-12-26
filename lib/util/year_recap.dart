import 'package:hiemal/util/list_status.dart';
import 'package:hiemal_commons/hiemal_commons.dart';

/// One anime finished during the year.
class RecapTitle {
  const RecapTitle({
    required this.id,
    required this.title,
    required this.finished,
    this.poster,
    this.mine = 0,
    this.mean = 0,
    this.episodes = 0,
    this.minutes = 0,
    this.started,
    this.aired,
    this.genres = const [],
  });

  final int id;
  final String title;
  final DateTime finished;
  final String? poster;
  final int mine;
  final double mean;
  final int episodes;
  final double minutes;
  final DateTime? started;

  /// The year it came out.
  final int? aired;

  /// In small letters: 'romance'.
  final List<String> genres;

  int? get days {
    final from = started;
    if (from == null || from.isAfter(finished)) return null;
    // Calendar days, whatever the clocks did in between.
    return DateTime.utc(finished.year, finished.month, finished.day)
            .difference(DateTime.utc(from.year, from.month, from.day))
            .inDays +
        1;
  }
}

/// A year of finished anime, worked out on the device from the list alone.
class YearRecap {
  YearRecap._(this.year, this.titles);

  final int year;

  /// In the order they were finished.
  final List<RecapTitle> titles;

  /// With fewer than this there is no story to tell.
  static const least = 5;

  /// The year to look back on, or null when it isn't the season for it.
  static int? yearFor(DateTime now) {
    if (now.month == 12 && now.day >= 10) return now.year;
    return now.month == 1 ? now.year - 1 : null;
  }

  static YearRecap? from(Iterable<BaseNode> nodes, int year) {
    final titles = <RecapTitle>[];
    for (final node in nodes) {
      final anime = node.content;
      final status = listStatusOf(node);
      if (anime is! AnimeDetailed || status == null) continue;
      if (status.status != 'completed' || anime.id == null) continue;
      // Without a finish date, the last change is the best guess there is.
      final date = status.finished ?? status.changed?.toLocal();
      if (date == null || date.year != year) continue;
      final episodes = status.watched;
      titles.add(RecapTitle(
        id: anime.id!,
        title: anime.title ?? '',
        finished: date,
        poster: anime.mainPicture?.large ?? anime.mainPicture?.medium,
        mine: status.score,
        mean: anime.mean ?? 0,
        episodes: episodes,
        minutes: episodes * (anime.averageEpisodeDuration ?? 24 * 60) / 60,
        started: status.started,
        aired: DateTime.tryParse('${anime.startDate ?? ''}')?.year,
        genres: [
          for (final genre in anime.genres ?? const [])
            '${genre.name ?? ''}'.toLowerCase(),
        ],
      ));
    }
    // Nobody finishes five anime in a day. A pile like that is a list being
    // filled in, imported or synced, and its dates say nothing. What was
    // started or came out this year was still watched this year.
    final perDay = <String, int>{};
    String day(RecapTitle t) => '${t.finished.month}-${t.finished.day}';
    for (final title in titles) {
      perDay.update(day(title), (n) => n + 1, ifAbsent: () => 1);
    }
    bool thisYear(RecapTitle t) =>
        t.aired == year || (t.started?.year == year && (t.days ?? 1) > 1);
    titles
      ..removeWhere((title) => perDay[day(title)]! > 4 && !thisYear(title))
      ..sort((a, b) => a.finished.compareTo(b.finished));
    return titles.length < least ? null : YearRecap._(year, titles);
  }

  late final int episodes = titles.fold(0, (sum, t) => sum + t.episodes);
  late final double hours = titles.fold(0.0, (sum, t) => sum + t.minutes) / 60;

  /// Best first: your score, then what everyone thought.
  late final List<RecapTitle> scored = titles.where((t) => t.mine > 0).toList()
    ..sort((a, b) =>
        a.mine != b.mine ? b.mine.compareTo(a.mine) : b.mean.compareTo(a.mean));

  /// Everybody, the ones you loved in front.
  late final List<RecapTitle> cast = [
    ...scored,
    ...titles.where((t) => t.mine == 0),
  ];

  int withScore(int score) => scored.where((t) => t.mine == score).length;

  /// The score you gave the most, the higher one when it's a tie.
  late final int usual = [for (var s = 10; s > 0; s--) s]
      .reduce((a, b) => withScore(b) > withScore(a) ? b : a);

  /// What you gave on average, and what everyone else gave the same titles.
  late final (double, double)? averages = () {
    final both = scored.where((t) => t.mean > 0).toList();
    if (both.length < least) return null;
    double mean(num Function(RecapTitle) of) =>
        both.fold(0.0, (sum, t) => sum + of(t)) / both.length;
    return (mean((t) => t.mine), mean((t) => t.mean));
  }();

  /// Where you and everyone else disagree the most.
  late final RecapTitle? disagreement = () {
    RecapTitle? found;
    double gap(RecapTitle t) => (t.mine - t.mean).abs();
    for (final t in titles) {
      if (t.mine == 0 || t.mean == 0 || gap(t) < 1.5) continue;
      if (found == null || gap(t) > gap(found)) found = t;
    }
    return found;
  }();
}

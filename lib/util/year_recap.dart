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
        genres: [
          for (final genre in anime.genres ?? const <MalGenre>[])
            if (genre.name != null) genre.name!,
        ],
      ));
    }
    // A pile finished on one day, with nothing to say it was started earlier,
    // is somebody filling in their list and not a marathon. Leave it out.
    final perDay = <String, int>{};
    String day(RecapTitle t) => '${t.finished.month}-${t.finished.day}';
    bool logged(RecapTitle t) => (t.days ?? 1) <= 1;
    for (final title in titles.where(logged)) {
      perDay.update(day(title), (n) => n + 1, ifAbsent: () => 1);
    }
    titles
      ..removeWhere((title) => logged(title) && perDay[day(title)]! > 4)
      ..sort((a, b) => a.finished.compareTo(b.finished));
    return titles.length < least ? null : YearRecap._(year, titles);
  }

  late final int episodes = titles.fold(0, (sum, t) => sum + t.episodes);
  late final double hours = titles.fold(0.0, (sum, t) => sum + t.minutes) / 60;

  /// January first.
  late final List<List<RecapTitle>> months = [
    for (var month = 1; month <= 12; month++)
      titles.where((t) => t.finished.month == month).toList(),
  ];

  /// 0 for January, or null when no month stands out.
  late final int? busiest = () {
    var best = 0;
    for (var i = 1; i < 12; i++) {
      if (months[i].length > months[best].length) best = i;
    }
    final most = months[best].length;
    final ties = months.where((month) => month.length == most).length;
    return most < 2 || ties > 1 ? null : best;
  }();

  /// Best first: your score, then what everyone thought.
  late final List<RecapTitle> favourites = () {
    final scored = titles.where((t) => t.mine > 0).toList()
      ..sort((a, b) => a.mine != b.mine
          ? b.mine.compareTo(a.mine)
          : b.mean.compareTo(a.mean));
    return scored.take(6).toList();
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

  /// The most watched per day, as long as a person could have done it.
  late final RecapTitle? binge = () {
    RecapTitle? found;
    double pace(RecapTitle t) => t.episodes / t.days!;
    for (final t in titles) {
      final days = t.days;
      if (days == null || days > 4 || t.episodes < 10) continue;
      if (t.minutes / days > 16 * 60) continue;
      if (found == null || pace(t) > pace(found)) found = t;
    }
    return found;
  }();

  late final List<String> genres = () {
    final counts = <String, int>{};
    for (final t in titles) {
      for (final genre in t.genres) {
        counts.update(genre, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    final names = counts.keys.toList()
      ..sort((a, b) => counts[a] != counts[b]
          ? counts[b]!.compareTo(counts[a]!)
          : a.compareTo(b));
    return names.take(3).toList();
  }();
}

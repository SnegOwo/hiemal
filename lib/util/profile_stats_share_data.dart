import 'dart:math' show max;

import 'package:hiemal/util/insight_service.dart';
import 'package:hiemal/util/monthly_stats.dart';
import 'package:hiemal_commons/hiemal_commons.dart';

/// One labelled count on the profile share card.
class StatsShareBar {
  const StatsShareBar(this.label, this.count);
  final String label;
  final int count;
}

/// One scored title in the "I liked it, they hated it" strip.
class StatsSharePick {
  const StatsSharePick({
    required this.title,
    this.posterUrl,
    this.personalScore,
    this.communityScore,
  });
  final String title;
  final String? posterUrl;
  final int? personalScore;
  final double? communityScore;
}

class StatsShareMonth {
  const StatsShareMonth(this.label, this.total);
  final String label;
  final int total;
}

class StatsShareMonthly {
  const StatsShareMonthly({
    required this.months,
    this.favoriteTitle,
    this.favoritePicture,
  });
  final List<StatsShareMonth> months;
  final String? favoriteTitle;
  final String? favoritePicture;
}

/// Everything the profile share card can choose to include. The screen maps
/// each field to a toggle, mirroring the anime/manga details share card.
class ProfileStatsShareData {
  const ProfileStatsShareData({
    required this.name,
    required this.avatarUrl,
    required this.category,
    required this.providerLabel,
    required this.headlineValue,
    required this.headlineLabel,
    required this.entries,
    required this.meanScore,
    required this.days,
    required this.statuses,
    required this.formats,
    required this.genres,
    required this.studios,
    required this.sources,
    required this.scoreCounts,
    required this.likedHated,
    required this.monthly,
  });

  final String name;
  final String? avatarUrl;
  final String category; // anime | manga
  final String providerLabel; // MAL | AniList
  final String? headlineValue;
  final String? headlineLabel;
  final String? entries;
  final String? meanScore;
  final String? days;
  final List<StatsShareBar> statuses;
  final List<StatsShareBar> formats;
  final List<StatsShareBar> genres;
  final List<StatsShareBar> studios;
  final List<StatsShareBar> sources;

  /// Index 0 is score 10, index 9 is score 1.
  final List<int> scoreCounts;
  final List<StatsSharePick> likedHated;
  final StatsShareMonthly? monthly;

  bool get hasScores => scoreCounts.any((count) => count > 0);
}

const _monthAbbr = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Builds the card payload from the same [UserInsights] the profile charts
/// use. Text fields are passed in from [UserStatsScreen] so the card agrees
/// with the hero (including external/MAL fallbacks).
ProfileStatsShareData buildProfileStatsShareData({
  required String name,
  required String? avatarUrl,
  required String category,
  required String providerLabel,
  required String headlineValue,
  required String headlineLabel,
  required String entries,
  required String meanScore,
  required String days,
  required UserInsights insights,
  MonthlyWatchStats? monthly,
}) {
  String? clean(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty || trimmed == '?' ? null : trimmed;
  }

  final media = _counts(
    insights,
    Distribution.mediaType,
    (key, _) => _prettySource(key),
  );
  final statusTotals = _statusTotals(insights);
  final isAnime = category == 'anime';
  final statusKeys = isAnime
      ? const ['watching', 'completed', 'on_hold', 'dropped', 'plan_to_watch']
      : const ['reading', 'completed', 'on_hold', 'dropped', 'plan_to_read'];
  final statusLabels = isAnime
      ? const ['Watching', 'Completed', 'On Hold', 'Dropped', 'Plan to Watch']
      : const ['Reading', 'Completed', 'On Hold', 'Dropped', 'Plan to Read'];
  final statuses = [
    for (var i = 0; i < statusKeys.length; i++)
      StatsShareBar(statusLabels[i], statusTotals[statusKeys[i]] ?? 0),
  ];
  final formats = _topBars(media);
  final genres = _topBars(_counts(
    insights,
    Distribution.genre,
    (key, _) => key,
  ));
  final studios = _topBars(_counts(
    insights,
    Distribution.studio_author,
    (key, item) {
      if (isAnime) return item.studio?.name;
      return item.author?.author?.firstName;
    },
  ));
  final sources = isAnime
      ? _topBars(_counts(
          insights,
          Distribution.source,
          (key, item) => _prettySource(item.source ?? key),
        ))
      : const <StatsShareBar>[];
  final scores = [
    for (var score = 10; score >= 1; score--)
      (insights.statusScoreDistributionMap[score] ?? const <String, int>{})
          .values
          .fold<int>(0, (a, b) => a + b),
  ];
  final picks = <StatsSharePick>[];
  for (final diff in insights.iLikeItTheyHateIt) {
    if (picks.length >= 3) break;
    final node = diff.baseNode;
    final content = node.content;
    final title = (content?.title ?? '').trim();
    if (title.isEmpty) continue;
    picks.add(StatsSharePick(
      title: title,
      posterUrl: content?.mainPicture?.large ?? content?.mainPicture?.medium,
      personalScore: _listScore(node.myListStatus),
      communityScore: content is AnimeDetailed
          ? content.mean
          : content is MangaDetailed
              ? content.mean
              : null,
    ));
  }
  final monthlyData = _monthly(monthly);

  return ProfileStatsShareData(
    name: name,
    avatarUrl: avatarUrl,
    category: category,
    providerLabel: providerLabel,
    headlineValue: clean(headlineValue),
    headlineLabel: clean(headlineLabel),
    entries: clean(entries),
    meanScore: clean(meanScore),
    days: clean(days),
    statuses: insights.entryCount > 0 ? statuses : const [],
    formats: formats,
    genres: genres,
    studios: studios,
    sources: sources,
    scoreCounts: scores,
    likedHated: picks,
    monthly: monthlyData,
  );
}

Map<String, int> _statusTotals(UserInsights insights) {
  final result = <String, int>{};
  final media = insights.distributionMap[Distribution.mediaType];
  if (media == null) return result;
  media.forEach((status, items) {
    var total = 0;
    for (final item in items.values) {
      total += item.count;
    }
    result[status] = total;
  });
  return result;
}

Map<String, int> _counts(
  UserInsights insights,
  Distribution distribution,
  String? Function(String key, ScoreItem item) labelOf,
) {
  final result = <String, int>{};
  final distributionMap = insights.distributionMap[distribution];
  if (distributionMap == null) return result;
  for (final items in distributionMap.values) {
    items.forEach((key, item) {
      final label = labelOf(key, item)?.trim();
      if (label == null || label.isEmpty) return;
      result[label] = (result[label] ?? 0) + item.count;
    });
  }
  return result;
}

List<StatsShareBar> _topBars(Map<String, int> counts, {int limit = 5}) {
  final entries = counts.entries.where((e) => e.value > 0).toList()
    ..sort((a, b) {
      final byCount = b.value.compareTo(a.value);
      return byCount != 0 ? byCount : a.key.compareTo(b.key);
    });
  if (entries.isEmpty) return const [];
  final top = entries.take(limit).map((e) => StatsShareBar(e.key, e.value));
  final rest = entries.skip(limit).fold<int>(0, (a, e) => a + e.value);
  return [
    ...top,
    if (rest > 0) StatsShareBar('Others', rest),
  ];
}

String _prettySource(String raw) {
  final value = raw.replaceAll('_', ' ').trim();
  if (value.isEmpty) return raw;
  return value[0].toUpperCase() + value.substring(1);
}

int? _listScore(MyListStatus? status) {
  if (status is MyAnimeListStatus) return status.score;
  if (status is MyMangaListStatus) return status.score;
  return null;
}

StatsShareMonthly? _monthly(MonthlyWatchStats? monthly) {
  if (monthly == null || monthly.months.isEmpty) return null;
  // The card has room for one year.
  final year =
      monthly.months.sublist(max(0, monthly.months.length - 12));
  if (year.every((month) => month.total == 0)) return null;
  final months = [
    for (final month in year)
      StatsShareMonth(
        _monthAbbr[month.month.month - 1],
        month.total,
      ),
  ];
  final current = year.last;
  return StatsShareMonthly(
    months: months,
    favoriteTitle: current.favoriteTitle,
    favoritePicture: current.favoritePicture,
  );
}

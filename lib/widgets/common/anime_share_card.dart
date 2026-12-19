import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:hiemal_commons/hiemal_commons.dart';

/// Field switches for the generated details card.
class AnimeShareOptions {
  const AnimeShareOptions({
    this.malScore = true,
    this.rank = true,
    this.popularity = true,
    this.members = false,
    this.episodes = true,
    this.genres = true,
    this.studios = true,
    this.synopsis = false,
    this.myScore = true,
    this.myStatus = true,
    this.myProgress = true,
  });

  final bool malScore;
  final bool rank;
  final bool popularity;
  final bool members;
  final bool episodes;
  final bool genres;
  final bool studios;
  final bool synopsis;
  final bool myScore;
  final bool myStatus;
  final bool myProgress;

  AnimeShareOptions copyWith({
    bool? malScore,
    bool? rank,
    bool? popularity,
    bool? members,
    bool? episodes,
    bool? genres,
    bool? studios,
    bool? synopsis,
    bool? myScore,
    bool? myStatus,
    bool? myProgress,
  }) {
    return AnimeShareOptions(
      malScore: malScore ?? this.malScore,
      rank: rank ?? this.rank,
      popularity: popularity ?? this.popularity,
      members: members ?? this.members,
      episodes: episodes ?? this.episodes,
      genres: genres ?? this.genres,
      studios: studios ?? this.studios,
      synopsis: synopsis ?? this.synopsis,
      myScore: myScore ?? this.myScore,
      myStatus: myStatus ?? this.myStatus,
      myProgress: myProgress ?? this.myProgress,
    );
  }
}

/// Everything the card needs, flattened from an anime/manga detail model.
class AnimeShareCardData {
  const AnimeShareCardData({
    required this.title,
    required this.category,
    this.posterUrl,
    this.mediaType,
    this.airStatus,
    this.startYear,
    this.malScore,
    this.malScoreCount,
    this.rank,
    this.popularity,
    this.members,
    this.totalEpisodes,
    this.totalChapters,
    this.totalVolumes,
    this.genres = const [],
    this.studios = const [],
    this.authors = const [],
    this.synopsis,
    this.myScore,
    this.myStatus,
    this.myProgress,
    this.username,
  });

  final String title;
  final String category;
  final String? posterUrl;
  final String? mediaType;
  final String? airStatus;
  final int? startYear;
  final double? malScore;
  final int? malScoreCount;
  final int? rank;
  final int? popularity;
  final int? members;
  final int? totalEpisodes;
  final int? totalChapters;
  final int? totalVolumes;
  final List<String> genres;
  final List<String> studios;
  final List<String> authors;
  final String? synopsis;
  final int? myScore;
  final String? myStatus;
  final int? myProgress;
  final String? username;

  bool get isAnime => category == 'anime';

  int? get myTotal => isAnime ? totalEpisodes : totalChapters;

  bool get hasAnyPersonal =>
      myScore != null || myStatus != null || myProgress != null;

  bool get hasAnyMalStat =>
      malScore != null || rank != null || popularity != null || members != null;

  /// Flattens an [AnimeDetailed] / [MangaDetailed] plus an optional list status.
  ///
  /// [listStatus] wins over the node's own status so local-profile entries
  /// (which have no MAL my_list_status) can still show personal score/progress.
  factory AnimeShareCardData.fromContent(
    dynamic content, {
    required String category,
    required String title,
    dynamic listStatus,
    String? username,
  }) {
    final isAnime = category == 'anime';
    final status =
        listStatus ?? (content is Node ? content.myListStatus : null);
    final score = (status?.score as num?)?.toInt();
    final progress = isAnime
        ? (status?.numEpisodesWatched as num?)?.toInt()
        : (status?.numChaptersRead as num?)?.toInt();
    final rawStatus = status?.status as String?;
    final List<MalGenre> rawGenres = content is AnimeDetailed
        ? (content.genres ?? const <MalGenre>[])
        : content is MangaDetailed
            ? (content.genres ?? const <MalGenre>[])
            : const <MalGenre>[];
    final genres = <String>[];
    for (final genre in rawGenres) {
      final name = genre.name;
      if (name != null && name.trim().isNotEmpty) genres.add(name);
    }
    final studios = <String>[];
    final List<AnimeStudio> rawStudios = content is AnimeDetailed
        ? (content.studios ?? const <AnimeStudio>[])
        : const <AnimeStudio>[];
    for (final studio in rawStudios) {
      final name = studio.name;
      if (name != null && name.trim().isNotEmpty) studios.add(name);
    }
    final authors = <String>[];
    final List<MangaAuthors> rawAuthors = content is MangaDetailed
        ? (content.authors ?? const <MangaAuthors>[])
        : const <MangaAuthors>[];
    for (final entry in rawAuthors) {
      final author = entry.author;
      final name = [author?.firstName, author?.lastName]
          .whereType<String>()
          .where((e) => e.trim().isNotEmpty)
          .join(' ');
      if (name.isNotEmpty) authors.add(name);
    }
    final mediaType = content is AnimeDetailed
        ? content.mediaType
        : content is MangaDetailed
            ? content.mediaType
            : null;
    final synopsis = content is AnimeDetailed
        ? content.synopsis
        : content is MangaDetailed
            ? content.synopsis
            : null;
    final airStatus = content is AnimeDetailed
        ? content.status
        : content is MangaDetailed
            ? content.status
            : content is Node
                ? content.status
                : null;
    final startDate = content is AnimeDetailed
        ? content.startDate
        : content is MangaDetailed
            ? content.startDate
            : null;
    final posterUrl = content is Node
        ? content.mainPicture?.large ?? content.mainPicture?.medium
        : null;
    return AnimeShareCardData(
      title: title,
      category: category,
      posterUrl: posterUrl,
      mediaType: mediaType,
      airStatus: airStatus,
      startYear: startDate?.year,
      malScore: content is AnimeDetailed
          ? content.mean
          : content is MangaDetailed
              ? content.mean
              : null,
      malScoreCount: content is AnimeDetailed
          ? content.numScoringUsers
          : content is MangaDetailed
              ? content.numScoringUsers
              : null,
      rank: content is AnimeDetailed
          ? content.rank
          : content is MangaDetailed
              ? content.rank
              : null,
      popularity: content is AnimeDetailed
          ? content.popularity
          : content is MangaDetailed
              ? content.popularity
              : null,
      members: content is AnimeDetailed
          ? content.numListUsers
          : content is MangaDetailed
              ? content.numListUsers
              : null,
      totalEpisodes: content is AnimeDetailed ? content.numEpisodes : null,
      totalChapters: content is MangaDetailed ? content.numChapters : null,
      totalVolumes: content is MangaDetailed ? content.numVolumes : null,
      genres: genres,
      studios: studios,
      authors: authors,
      synopsis: synopsis?.trim().isEmpty ?? true ? null : synopsis,
      myScore: score != null && score > 0 ? score : null,
      myStatus: rawStatus,
      myProgress: progress,
      username: username,
    );
  }
}

const _cardInk = Color(0xFFF5F5F5);
const _cardMuted = Color(0xFF9B9B9B);
const _cardLine = Color(0x24FFFFFF);

String shareStatusLabel(String? status) {
  switch (status) {
    case 'watching':
      return 'WATCHING';
    case 'reading':
      return 'READING';
    case 'completed':
      return 'COMPLETED';
    case 'on_hold':
      return 'ON HOLD';
    case 'dropped':
      return 'DROPPED';
    case 'plan_to_watch':
      return 'PLAN TO WATCH';
    case 'plan_to_read':
      return 'PLAN TO READ';
    default:
      return (status ?? '').replaceAll('_', ' ').toUpperCase();
  }
}

String _airStatusLabel(String? status) {
  switch (status) {
    case 'currently_airing':
      return 'AIRING NOW';
    case 'finished_airing':
      return 'FINISHED AIRING';
    case 'not_yet_aired':
      return 'UPCOMING';
    default:
      return (status ?? '').replaceAll('_', ' ').toUpperCase();
  }
}

String _compactNumber(int? value) {
  if (value == null) return '?';
  if (value >= 1000000) {
    final v = value / 1000000;
    return '${v.toStringAsFixed(v >= 10 ? 0 : 1)}M';
  }
  if (value >= 1000) {
    final v = value / 1000;
    return '${v.toStringAsFixed(v >= 10 ? 0 : 1)}K';
  }
  return '$value';
}

/// Share card: 360 logical px wide, with a height that follows the selected
/// fields so toggling something off does not leave an empty band behind.
class HiemalAnimeShareCard extends StatelessWidget {
  const HiemalAnimeShareCard({
    super.key,
    required this.data,
    this.options = const AnimeShareOptions(),
  });

  static const double width = 360;

  final AnimeShareCardData data;
  final AnimeShareOptions options;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: ClipRect(
        child: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF030303),
                      Color(0xFF0D0D0D),
                      Color(0xFF171717),
                      Color(0xFF070707),
                    ],
                    stops: [0.0, 0.38, 0.74, 1.0],
                  ),
                ),
              ),
            ),
            const Positioned.fill(
              child: CustomPaint(painter: _ShareFrostPainter()),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _header(),
                  const SizedBox(height: 8),
                  _posterAndTitle(),
                  const SizedBox(height: 8),
                  _metaLine(),
                  if (_visibleStats.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _statsRow(),
                  ],
                  if (_showPersonalRow) ...[
                    const SizedBox(height: 8),
                    _personalRow(),
                  ],
                  if (options.genres && data.genres.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _genres(),
                  ],
                  if (options.studios && _creditText != null) ...[
                    const SizedBox(height: 6),
                    _creditLine(),
                  ],
                  if (options.synopsis && data.synopsis != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      data.synopsis!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 9,
                        height: 1.35,
                        color: _cardMuted,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  _footer(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        Image.asset(
          'assets/images/hiemal_logo.png',
          width: 16,
          height: 16,
          filterQuality: FilterQuality.high,
        ),
        const SizedBox(width: 7),
        const Text(
          'HIEMAL',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.2,
            color: _cardInk,
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: _cardLine),
            color: const Color(0x0DFFFFFF),
          ),
          child: Text(
            data.isAnime ? 'ANIME' : 'MANGA',
            style: const TextStyle(
              fontFamily: 'Geist',
              fontSize: 7,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.3,
              color: _cardMuted,
            ),
          ),
        ),
      ],
    );
  }

  Widget _posterAndTitle() {
    final poster = _PosterImage(url: data.posterUrl);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 176,
                height: 264,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0x33FFFFFF)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x99000000),
                      blurRadius: 30,
                      offset: Offset(0, 16),
                    ),
                    BoxShadow(
                      color: Color(0x1FFFFFFF),
                      blurRadius: 34,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(19),
                  child: poster,
                ),
              ),
              if (options.myScore && data.myScore != null)
                Positioned(
                  top: -10,
                  right: -10,
                  child: _MyScoreBadge(score: data.myScore!),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          data.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 20,
            fontWeight: FontWeight.w700,
            height: 1.05,
            letterSpacing: -0.5,
            color: _cardInk,
          ),
        ),
      ],
    );
  }

  String get _meta {
    final parts = <String>[];
    if (data.mediaType != null && data.mediaType!.trim().isNotEmpty) {
      parts.add(data.mediaType!.toUpperCase());
    }
    final air = _airStatusLabel(data.airStatus);
    if (air.isNotEmpty) parts.add(air);
    if (options.episodes) {
      if (data.isAnime && data.totalEpisodes != null) {
        parts.add('${data.totalEpisodes} EPISODES');
      } else if (!data.isAnime && data.totalChapters != null) {
        parts.add('${data.totalChapters} CHAPTERS');
      }
    }
    if (data.startYear != null) parts.add('${data.startYear}');
    return parts.join('  ·  ');
  }

  Widget _metaLine() {
    final text = _meta;
    if (text.isEmpty) return const SizedBox(height: 0);
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontFamily: 'Geist',
        fontSize: 8,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.0,
        color: _cardMuted,
      ),
    );
  }

  List<Widget> get _visibleStats {
    final stats = <Widget>[];
    if (options.malScore && data.malScore != null) {
      stats.add(_ShareStat(
        value: data.malScore!.toStringAsFixed(2),
        label: 'MAL SCORE',
      ));
    }
    if (options.rank && data.rank != null) {
      stats.add(_ShareStat(value: '#${data.rank}', label: 'RANK'));
    }
    if (options.popularity && data.popularity != null) {
      stats.add(_ShareStat(value: '#${data.popularity}', label: 'POPULARITY'));
    }
    if (options.members && data.members != null) {
      stats.add(_ShareStat(
        value: _compactNumber(data.members),
        label: 'MEMBERS',
      ));
    }
    return stats;
  }

  Widget _statsRow() {
    final stats = _visibleStats;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: _cardLine),
          bottom: BorderSide(color: _cardLine),
        ),
      ),
      child: Row(
        children: [
          for (final stat in stats) Expanded(child: stat),
        ],
      ),
    );
  }

  bool get _showPersonalRow {
    final scoreOnly = options.myScore && data.myScore != null;
    final status = options.myStatus && data.myStatus != null;
    final progress = options.myProgress && data.myProgress != null;
    return status || progress || (scoreOnly && _visibleStats.isEmpty);
  }

  Widget _personalRow() {
    final status = options.myStatus && data.myStatus != null;
    final progress = options.myProgress && data.myProgress != null;
    final total = data.myTotal;
    final unit = data.isAnime ? 'EP' : 'CH';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (status) ...[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: _cardInk,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  shareStatusLabel(data.myStatus),
                  style: const TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 7,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: Color(0xFF080808),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            if (progress)
              Text(
                total != null && total > 0
                    ? '${data.myProgress} / $total $unit'
                    : '${data.myProgress} $unit',
                style: const TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                  color: _cardInk,
                ),
              ),
          ],
        ),
        if (progress && total != null && total > 0) ...[
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              minHeight: 3,
              value: (data.myProgress! / total).clamp(0.0, 1.0),
              backgroundColor: const Color(0x1FFFFFFF),
              valueColor: const AlwaysStoppedAnimation<Color>(_cardInk),
            ),
          ),
        ],
      ],
    );
  }

  Widget _genres() {
    final shown = data.genres.take(4).toList();
    return Wrap(
      spacing: 5,
      runSpacing: 4,
      children: [
        for (final genre in shown)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: _cardLine),
              color: const Color(0x0AFFFFFF),
            ),
            child: Text(
              genre.toUpperCase(),
              style: const TextStyle(
                fontFamily: 'Geist',
                fontSize: 7,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
                color: _cardMuted,
              ),
            ),
          ),
      ],
    );
  }

  String? get _creditText {
    if (data.isAnime && data.studios.isNotEmpty) {
      return data.studios.take(2).join(' / ');
    }
    if (!data.isAnime && data.authors.isNotEmpty) {
      return data.authors.take(2).join(' / ');
    }
    return null;
  }

  Widget _creditLine() {
    return Row(
      children: [
        Text(
          data.isAnime ? 'STUDIO' : 'AUTHOR',
          style: const TextStyle(
            fontFamily: 'Geist',
            fontSize: 7,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.1,
            color: _cardMuted,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            _creditText!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Geist',
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: _cardInk,
            ),
          ),
        ),
      ],
    );
  }

  Widget _footer() {
    final now = DateTime.now();
    final date =
        '${now.year}.${now.month.toString().padLeft(2, '0')}.${now.day.toString().padLeft(2, '0')}';
    return Row(
      children: [
        const Expanded(
          child: Text(
            'posters carry the colour',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Geist',
              fontSize: 8,
              fontStyle: FontStyle.italic,
              color: _cardMuted,
            ),
          ),
        ),
        if (data.username != null && data.username!.isNotEmpty) ...[
          Text(
            '@${data.username}',
            style: const TextStyle(
              fontFamily: 'Geist',
              fontSize: 8,
              fontWeight: FontWeight.w600,
              color: _cardInk,
            ),
          ),
          const SizedBox(width: 8),
        ],
        Text(
          date,
          style: const TextStyle(
            fontFamily: 'Geist',
            fontSize: 8,
            color: _cardMuted,
          ),
        ),
      ],
    );
  }
}

class _PosterImage extends StatelessWidget {
  const _PosterImage({this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    if (url == null || url!.isEmpty) return const _PosterPlaceholder();
    return Image(
      image: CachedNetworkImageProvider(url!),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, __, ___) => const _PosterPlaceholder(),
    );
  }
}

class _PosterPlaceholder extends StatelessWidget {
  const _PosterPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF2B2B2B),
            Color(0xFF171717),
            Color(0xFF0B0B0B),
          ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.image_outlined,
          size: 36,
          color: _cardMuted,
        ),
      ),
    );
  }
}

class _MyScoreBadge extends StatelessWidget {
  const _MyScoreBadge({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _cardInk,
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$score',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 20,
              fontWeight: FontWeight.w800,
              height: 1.0,
              color: Color(0xFF080808),
            ),
          ),
          const Text(
            'MY SCORE',
            style: TextStyle(
              fontFamily: 'Geist',
              fontSize: 5.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
              color: Color(0xFF080808),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShareStat extends StatelessWidget {
  const _ShareStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              height: 1.05,
              color: _cardInk,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'Geist',
            fontSize: 6.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.9,
            color: _cardMuted,
          ),
        ),
      ],
    );
  }
}

class _ShareFrostPainter extends CustomPainter {
  const _ShareFrostPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: 0.13),
          Colors.white.withValues(alpha: 0.03),
          Colors.transparent,
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(
        center: Offset(size.width * 0.8, size.height * 0.16),
        radius: size.width * 0.7,
      ));
    canvas.drawRect(Offset.zero & size, glow);

    final lowGlow = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: 0.06),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(
        center: Offset(size.width * 0.08, size.height * 0.9),
        radius: size.width * 0.8,
      ));
    canvas.drawRect(Offset.zero & size, lowGlow);

    // Long, barely-there ice blades leaning across the canvas.
    final blade = Paint()
      ..color = Colors.white.withValues(alpha: 0.045)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;
    for (var i = 0; i < 5; i++) {
      final x = size.width * (0.08 + i * 0.19);
      canvas.drawLine(
        Offset(x, -20),
        Offset(x + size.height * 0.42, size.height + 20),
        blade,
      );
    }

    // Deterministic snow grain.
    final random = math.Random(7);
    final snow = Paint();
    for (var i = 0; i < 110; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final r = 0.35 + random.nextDouble() * 1.15;
      snow.color = Colors.white.withValues(alpha: 0.04 + random.nextDouble() * 0.13);
      canvas.drawCircle(Offset(x, y), r, snow);
    }

    // A faint ring near the top-right echoes the app's frost crystals.
    final ring = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    canvas.drawCircle(
      Offset(size.width * 0.93, size.height * 0.1),
      size.width * 0.22,
      ring,
    );
    canvas.drawCircle(
      Offset(size.width * 0.93, size.height * 0.1),
      size.width * 0.33,
      ring,
    );
  }

  @override
  bool shouldRepaint(covariant _ShareFrostPainter oldDelegate) => false;
}

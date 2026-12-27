import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/dither.dart';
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
    this.favourite = false,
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

  /// The one with the crown.
  final bool favourite;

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
    bool? favourite,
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
      favourite: favourite ?? this.favourite,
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
            const Positioned.fill(child: ColoredBox(color: Colors.black)),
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
                  SizedBox(height: options.favourite ? 46 : 8),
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
                        fontSize: 11.5,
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
          'hiemal',
          style: TextStyle(
            fontFamily: 'Poppins',
            fontSize: 17,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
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
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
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
                width: 208,
                height: 312,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0x33FFFFFF)),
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
              if (options.favourite)
                const Positioned(top: -42, left: -34, child: _Crown()),
            ],
          ),
        ),
        SizedBox(height: options.favourite ? 14 : 10),
        if (options.favourite) ...[
          Text(
            data.isAnime ? 'my favourite anime' : 'my favourite manga',
            style: const TextStyle(
              fontFamily: 'Geist',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _cardMuted,
            ),
          ),
          const SizedBox(height: 3),
        ],
        Text(
          data.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 25,
            fontWeight: FontWeight.w700,
            height: 1.08,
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
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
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
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: _cardInk,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  shareStatusLabel(data.myStatus),
                  style: const TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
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
                  fontSize: 12.5,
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
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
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
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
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
              fontSize: 12,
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
            'hiemal.vercel.app',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Geist',
              fontSize: 10.5,
              color: _cardMuted,
            ),
          ),
        ),
        if (data.username != null && data.username!.isNotEmpty) ...[
          Text(
            '@${data.username}',
            style: const TextStyle(
              fontFamily: 'Geist',
              fontSize: 10.5,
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
            fontSize: 10.5,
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
      width: 68,
      height: 68,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: _cardInk,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$score',
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 26,
              fontWeight: FontWeight.w800,
              height: 1.0,
              color: Color(0xFF080808),
            ),
          ),
          const Text(
            'MY SCORE',
            style: TextStyle(
              fontFamily: 'Geist',
              fontSize: 7,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
              color: Color(0xFF080808),
            ),
          ),
        ],
      ),
    );
  }
}

/// Drops onto the corner of the poster and wobbles a little.
class _Crown extends StatelessWidget {
  const _Crown();

  @override
  Widget build(BuildContext context) {
    const crown = CustomPaint(size: Size(104, 80), painter: _CrownPainter());
    if (HiemalMotion.reduceMotion(context)) {
      return Transform.rotate(angle: -.3, child: crown);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 720),
      builder: (context, t, child) {
        final fall = Curves.bounceOut.transform(t);
        return Opacity(
          opacity: (t * 5).clamp(0, 1),
          child: Transform.translate(
            offset: Offset(0, (fall - 1) * 60),
            child: Transform.rotate(
                angle: -.3 - (1 - Curves.elasticOut.transform(t)) * .35,
                child: child),
          ),
        );
      },
      child: crown,
    );
  }
}

class _CrownPainter extends CustomPainter {
  const _CrownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 104, size.height / 80);
    final shape = Path()
      ..moveTo(20, 68)
      ..lineTo(11, 29)
      ..quadraticBezierTo(24, 45, 35, 41)
      ..quadraticBezierTo(47, 34, 52, 13)
      ..quadraticBezierTo(57, 34, 69, 41)
      ..quadraticBezierTo(80, 45, 93, 29)
      ..lineTo(84, 68)
      ..quadraticBezierTo(52, 76, 20, 68)
      ..close();
    for (final (x, y, r) in const [(10.0, 25.0, 6.0), (52.0, 11.0, 7.0), (94.0, 25.0, 6.0)]) {
      shape.addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
    }
    // A black edge, so it stands out on every poster.
    canvas
      ..drawPath(
          shape,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 8
            ..strokeJoin = StrokeJoin.round)
      ..drawPath(shape, Paint()..color = _cardInk);
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF080808);
    canvas.drawPath(
        Path()
          ..moveTo(23, 57)
          ..quadraticBezierTo(52, 65, 81, 57),
        ink);
    final gem = Paint()..color = const Color(0xFF080808);
    for (final (x, y) in const [(34.0, 50.0), (52.0, 47.0), (70.0, 50.0)]) {
      canvas.drawPath(
          Path()
            ..moveTo(x, y - 4.6)
            ..lineTo(x + 3.8, y)
            ..lineTo(x, y + 4.6)
            ..lineTo(x - 3.8, y)
            ..close(),
          gem);
    }
  }

  @override
  bool shouldRepaint(_CrownPainter old) => false;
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
              fontSize: 20,
              fontWeight: FontWeight.w700,
              height: 1.05,
              color: _cardInk,
            ),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Geist',
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
              color: _cardMuted,
            ),
          ),
        ),
      ],
    );
  }
}

class _ShareFrostPainter extends CustomPainter {
  const _ShareFrostPainter();

  @override
  void paint(Canvas canvas, Size size) => paintDither(canvas, size,
      color: const Color(0xFF353535),
      cell: 4,
      dot: 2,
      light: (x, y) =>
          .6 *
          (1 -
              (Offset(x * size.width, y * size.height) - const Offset(180, 210))
                      .distance /
                  330));

  @override
  bool shouldRepaint(_ShareFrostPainter old) => false;
}

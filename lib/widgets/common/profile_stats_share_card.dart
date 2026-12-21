import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:hiemal/util/profile_stats_share_data.dart';

const _statsInk = Color(0xFFF5F5F5);
const _statsMuted = Color(0xFF9B9B9B);
const _statsLine = Color(0x24FFFFFF);
const _statsPanel = Color(0x0AFFFFFF);

/// Field switches for the generated profile stats card.
class ProfileStatsShareOptions {
  const ProfileStatsShareOptions({
    this.identity = true,
    this.headline = true,
    this.entries = true,
    this.meanScore = true,
    this.days = true,
    this.statuses = true,
    this.formats = true,
    this.scores = true,
    this.genres = true,
    this.studios = true,
    this.sources = true,
    this.likedHated = true,
    this.monthly = true,
  });

  final bool identity;
  final bool headline;
  final bool entries;
  final bool meanScore;
  final bool days;
  final bool statuses;
  final bool formats;
  final bool scores;
  final bool genres;
  final bool studios;
  final bool sources;
  final bool likedHated;
  final bool monthly;

  ProfileStatsShareOptions copyWith({
    bool? identity,
    bool? headline,
    bool? entries,
    bool? meanScore,
    bool? days,
    bool? statuses,
    bool? formats,
    bool? scores,
    bool? genres,
    bool? studios,
    bool? sources,
    bool? likedHated,
    bool? monthly,
  }) {
    return ProfileStatsShareOptions(
      identity: identity ?? this.identity,
      headline: headline ?? this.headline,
      entries: entries ?? this.entries,
      meanScore: meanScore ?? this.meanScore,
      days: days ?? this.days,
      statuses: statuses ?? this.statuses,
      formats: formats ?? this.formats,
      scores: scores ?? this.scores,
      genres: genres ?? this.genres,
      studios: studios ?? this.studios,
      sources: sources ?? this.sources,
      likedHated: likedHated ?? this.likedHated,
      monthly: monthly ?? this.monthly,
    );
  }
}

class ProfileStatsShareCard extends StatelessWidget {
  const ProfileStatsShareCard({
    super.key,
    required this.data,
    this.options = const ProfileStatsShareOptions(),
  });

  static const double width = 360;

  final ProfileStatsShareData data;
  final ProfileStatsShareOptions options;

  @override
  Widget build(BuildContext context) {
    final sofar = options.headline && data.headlineValue != null;
    final statItems = <(String, String)>[
      if (options.entries && data.entries != null)
        ('ENTRIES', data.entries!),
      if (options.meanScore && data.meanScore != null)
        ('MEAN SCORE', data.meanScore!),
      if (options.days && data.days != null) ('DAYS', data.days!),
    ];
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
              child: CustomPaint(painter: _StatsShareFrostPainter()),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _header(),
                  if (options.identity) ...[
                    const SizedBox(height: 14),
                    _identity(),
                  ],
                  if (sofar) ...[
                    const SizedBox(height: 14),
                    _headline(),
                  ],
                  if (statItems.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _statRow(statItems),
                  ],
                  if (options.statuses && data.statuses.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _statuses(),
                  ],
                  if (options.formats && data.formats.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _distributionBlock('FORMATS', data.formats),
                  ],
                  if (options.scores && data.hasScores) ...[
                    const SizedBox(height: 14),
                    _scores(),
                  ],
                  if (options.genres && data.genres.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _distributionBlock('TOP GENRES', data.genres),
                  ],
                  if (options.studios && data.studios.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _distributionBlock(
                      data.category == 'anime' ? 'TOP STUDIOS' : 'TOP AUTHORS',
                      data.studios,
                    ),
                  ],
                  if (options.sources && data.sources.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _distributionBlock('TOP SOURCES', data.sources),
                  ],
                  if (options.likedHated && data.likedHated.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _likedHated(),
                  ],
                  if (options.monthly && data.monthly != null) ...[
                    const SizedBox(height: 16),
                    _monthly(data.monthly!),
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
            fontFamily: 'Geist',
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.7,
            color: _statsInk,
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: _statsLine),
            color: const Color(0x0DFFFFFF),
          ),
          child: Text(
            data.category == 'anime' ? 'ANIME STATS' : 'MANGA STATS',
            style: const TextStyle(
              fontFamily: 'Geist',
              fontSize: 7,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: _statsMuted,
            ),
          ),
        ),
      ],
    );
  }

  Widget _identity() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        ClipOval(
          child: SizedBox(
            width: 54,
            height: 54,
            child: _image(data.avatarUrl) ??
                const ColoredBox(
                  color: Color(0xFF1B1B1B),
                  child: Icon(Icons.person_rounded, color: _statsMuted, size: 26),
                ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                data.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 25,
                  fontWeight: FontWeight.w700,
                  height: 1.05,
                  letterSpacing: -0.8,
                  color: _statsInk,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                data.providerLabel.toUpperCase(),
                style: const TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 7.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                  color: _statsMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _headline() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'SO FAR',
          style: TextStyle(
            fontFamily: 'Geist',
            fontSize: 7.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
            color: _statsMuted,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              flex: 3,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  data.headlineValue!,
                  style: const TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 46,
                    fontWeight: FontWeight.w800,
                    height: 1,
                    letterSpacing: -1.6,
                    color: _statsInk,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: Text(
                data.headlineLabel ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 10,
                  height: 1.2,
                  color: _statsMuted,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _statRow(List<(String, String)> items) {
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: _statBox(items[i].$1, items[i].$2)),
        ],
      ],
    );
  }

  Widget _statBox(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: _statsPanel,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _statsLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Geist',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _statsInk,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Geist',
              fontSize: 6.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
              color: _statsMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statuses() {
    final total = data.statuses.fold<int>(0, (a, b) => a + b.count);
    if (total <= 0) return const SizedBox.shrink();
    final shades = [
      const Color(0xFFF5F5F5),
      const Color(0xFFCFCFCF),
      const Color(0xFF9E9E9E),
      const Color(0xFF676767),
      const Color(0xFF424242),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'STATUS BREAKDOWN',
          style: TextStyle(
            fontFamily: 'Geist',
            fontSize: 7.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
            color: _statsMuted,
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: SizedBox(
            height: 5,
            child: Row(
              children: [
                for (var i = 0; i < data.statuses.length; i++)
                  if (data.statuses[i].count > 0)
                    Expanded(
                      flex: data.statuses[i].count,
                      child: ColoredBox(color: shades[i % shades.length]),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < data.statuses.length; i++)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _comma(data.statuses[i].count),
                      style: const TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _statsInk,
                      ),
                    ),
                    Text(
                      data.statuses[i].label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 6.5,
                        color: _statsMuted,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _distributionBlock(String title, List<StatsShareBar> bars) {
    final total = bars.fold<int>(0, (a, b) => a + b.count);
    final max = bars.fold<int>(1, (a, b) => math.max(a, b.count));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'Geist',
            fontSize: 7.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
            color: _statsMuted,
          ),
        ),
        const SizedBox(height: 6),
        for (final bar in bars)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Row(
              children: [
                SizedBox(
                  width: 100,
                  child: Text(
                    bar.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 8.5,
                      color: _statsInk,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: SizedBox(
                      height: 5,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const ColoredBox(color: Color(0x18FFFFFF)),
                          FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: (bar.count / max).clamp(0.0, 1.0),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFFE6E6E6),
                                    Color(0xFF8A8A8A),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: 56,
                  child: Text(
                    '${_comma(bar.count)} · ${total > 0 ? ((bar.count / total) * 100).round() : 0}%',
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 7,
                      color: _statsMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _scores() {
    final max = data.scoreCounts.fold<int>(1, (a, b) => math.max(a, b));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'SCORE DISTRIBUTION',
          style: TextStyle(
            fontFamily: 'Geist',
            fontSize: 7.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
            color: _statsMuted,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 72,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < data.scoreCounts.length; i++)
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _comma(data.scoreCounts[i]),
                        style: const TextStyle(
                          fontFamily: 'Geist',
                          fontSize: 6.5,
                          color: _statsMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        height: data.scoreCounts[i] == 0
                            ? 2
                            : math.max(2.0, (data.scoreCounts[i] / max) * 42),
                        width: 9,
                        decoration: BoxDecoration(
                          color: data.scoreCounts[i] == 0
                              ? const Color(0x22FFFFFF)
                              : const Color(0xCCF5F5F5),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${10 - i}',
                        style: const TextStyle(
                          fontFamily: 'Geist',
                          fontSize: 6.5,
                          color: _statsMuted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _likedHated() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'I LIKED IT, THEY HATED IT',
          style: TextStyle(
            fontFamily: 'Geist',
            fontSize: 7.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
            color: _statsMuted,
          ),
        ),
        const SizedBox(height: 7),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: i < data.likedHated.length
                    ? _pick(data.likedHated[i])
                    : const SizedBox.shrink(),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _pick(StatsSharePick pick) {
    final score = pick.personalScore;
    final mean = pick.communityScore;
    final scoreLine = [
      if (score != null) 'You $score',
      if (mean != null) 'avg ${mean.toStringAsFixed(1)}',
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 1 / 1.4,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: _image(pick.posterUrl) ??
                const ColoredBox(
                  color: Color(0xFF1B1B1B),
                  child: Icon(Icons.movie_creation_outlined,
                      color: _statsMuted, size: 20),
                ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          pick.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'Geist',
            fontSize: 7.5,
            fontWeight: FontWeight.w600,
            height: 1.25,
            color: _statsInk,
          ),
        ),
        if (scoreLine.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            scoreLine,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Geist',
              fontSize: 6.5,
              color: _statsMuted,
            ),
          ),
        ],
      ],
    );
  }

  Widget _monthly(StatsShareMonthly monthly) {
    final max = monthly.months.fold<int>(1, (a, b) => math.max(a, b.total));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'MONTHLY ACTIVITY',
          style: TextStyle(
            fontFamily: 'Geist',
            fontSize: 7.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
            color: _statsMuted,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 60,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final month in monthly.months)
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        height: math.max(1.5, (month.total / max) * 38),
                        width: 11,
                        decoration: BoxDecoration(
                          color: const Color(0xCCF5F5F5),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        month.label,
                        style: const TextStyle(
                          fontFamily: 'Geist',
                          fontSize: 5.5,
                          color: _statsMuted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (monthly.favoriteTitle != null ||
            monthly.favoritePicture != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  width: 26,
                  height: 36,
                  child: _image(monthly.favoritePicture) ??
                      const ColoredBox(
                        color: Color(0xFF1B1B1B),
                        child: Icon(Icons.star_rounded,
                            size: 14, color: _statsMuted),
                      ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TOP TITLE THIS MONTH',
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 6,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.1,
                        color: _statsMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      monthly.favoriteTitle ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 8.5,
                        fontWeight: FontWeight.w600,
                        color: _statsInk,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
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
              color: _statsMuted,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          date,
          style: const TextStyle(
            fontFamily: 'Geist',
            fontSize: 8,
            color: _statsMuted,
          ),
        ),
      ],
    );
  }

  Widget? _image(String? url) {
    if (url == null || url.isEmpty) return null;
    return Image(
      image: CachedNetworkImageProvider(url),
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => const ColoredBox(
        color: Color(0xFF1B1B1B),
        child: Icon(Icons.image_not_supported_outlined,
            color: _statsMuted, size: 18),
      ),
    );
  }
}

String _comma(int value) {
  final raw = value.toString();
  final out = StringBuffer();
  for (var i = 0; i < raw.length; i++) {
    if (i > 0 && (raw.length - i) % 3 == 0) out.write(',');
    out.write(raw[i]);
  }
  return out.toString();
}

class _StatsShareFrostPainter extends CustomPainter {
  const _StatsShareFrostPainter();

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

    final random = math.Random(7);
    final snow = Paint();
    for (var i = 0; i < 110; i++) {
      final x = random.nextDouble() * size.width;
      final y = random.nextDouble() * size.height;
      final r = 0.35 + random.nextDouble() * 1.15;
      snow.color = Colors.white.withValues(alpha: 0.04 + random.nextDouble() * 0.13);
      canvas.drawCircle(Offset(x, y), r, snow);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

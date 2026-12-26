import 'dart:math' show min;
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/util/monthly_stats.dart';
import 'package:hiemal/widgets/loading/skeleton.dart';

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String _monthName(DateTime month, {bool short = false}) {
  final name = _monthNames[month.month - 1];
  return short ? name.substring(0, 3) : name;
}

/// Monthly watch summary focused on the current month, with a compact
/// horizontal month scrubber underneath to look back without a wall of bars.
class MonthlyStatsCard extends StatefulWidget {
  const MonthlyStatsCard({super.key, required this.data});

  final MonthlyWatchStats data;

  @override
  State<MonthlyStatsCard> createState() => _MonthlyStatsCardState();
}

class _MonthlyStatsCardState extends State<MonthlyStatsCard> {
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.data.currentIndex;
  }

  @override
  void didUpdateWidget(covariant MonthlyStatsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data.category != widget.data.category ||
        _index >= widget.data.months.length) {
      _index = widget.data.currentIndex;
    }
  }

  void _select(int index, {bool haptic = true}) {
    final next = index.clamp(0, widget.data.months.length - 1);
    if (next == _index) return;
    if (haptic) HapticFeedback.selectionClick();
    setState(() => _index = next);
  }

  Widget _yearStep(HiemalPalette p, IconData icon, String label, int? by) =>
      IconButton(
        tooltip: label,
        visualDensity: VisualDensity.compact,
        onPressed: by == null ? null : () => _select(_index + by),
        icon: Icon(icon, size: 20),
        color: p.glacier,
        disabledColor: p.rimeStrong,
      );

  @override
  Widget build(BuildContext context) {
    final months = widget.data.months;
    if (months.isEmpty) return const SizedBox.shrink();
    final p = HiemalPalette.of(context);
    final reduce = HiemalMotion.reduceMotion(context);
    final stat = months[_index.clamp(0, months.length - 1)];
    final isManga = widget.data.category == 'manga';
    final unit = isManga ? 'chapters' : 'episodes';
    final isCurrent = _index == widget.data.currentIndex;
    // Twelve at a time; the arrows go to another year.
    final years = (months.length / 12).ceil();
    final year = _index ~/ 12;
    final from = year * 12;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: BoxDecoration(
        color: p.drift,
        borderRadius: HiemalShape.card,
        border: Border.all(color: p.rime),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_graph_rounded, size: 16, color: p.flurry),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'MONTHLY',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: p.flurry,
                  ),
                ),
              ),
              if (years > 1)
                _yearStep(p, Icons.chevron_left_rounded, 'a year back',
                    year > 0 ? -12 : null),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: isCurrent ? p.snowbank : Colors.transparent,
                  borderRadius: HiemalShape.pill,
                  border: isCurrent ? null : Border.all(color: p.rime),
                ),
                child: Text(
                  isCurrent
                      ? 'THIS MONTH'
                      : '${_monthName(stat.month, short: true).toUpperCase()} '
                          '${stat.month.year}',
                  style: TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                    color: isCurrent ? p.glacier : p.flurry,
                  ),
                ),
              ),
              if (years > 1)
                _yearStep(p, Icons.chevron_right_rounded, 'a year on',
                    year < years - 1 ? 12 : null),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 112,
            child: _MonthDetailAppear(
              key: ValueKey(
                  '${stat.month.year}-${stat.month.month}-${widget.data.category}'),
              stat: stat,
              unit: unit,
              palette: p,
              isCurrent: isCurrent,
              reduceMotion: reduce,
            ),
          ),
          const SizedBox(height: 4),
          _MonthTimelineScrubber(
            months: months.sublist(from, min(from + 12, months.length)),
            selected: _index - from,
            currentIndex: widget.data.currentIndex - from,
            onChanged: (index) => _select(from + index),
            palette: p,
          ),
        ],
      ),
    );
  }
}

/// One-child appear animation: the previous month disappears immediately, so
/// rapid taps can never leave two numbers/titles stacked on top of each other.
class _MonthDetailAppear extends StatelessWidget {
  const _MonthDetailAppear({
    super.key,
    required this.stat,
    required this.unit,
    required this.palette,
    required this.isCurrent,
    required this.reduceMotion,
  });

  final MonthlyWatchStat stat;
  final String unit;
  final HiemalPalette palette;
  final bool isCurrent;
  final bool reduceMotion;

  static final ui.ImageFilter _noBlur =
      ui.ImageFilter.blur(sigmaX: 0, sigmaY: 0);

  @override
  Widget build(BuildContext context) {
    final detail = _MonthDetail(
      stat: stat,
      unit: unit,
      palette: palette,
      isCurrent: isCurrent,
    );
    if (reduceMotion) return detail;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: HiemalMotion.reveal,
      curve: HiemalMotion.enter,
      builder: (context, t, child) {
        final v = t.clamp(0.0, 1.0);
        final sigma = 1.8 * (1 - v);
        return Opacity(
          opacity: v,
          child: ImageFiltered(
            enabled: sigma > 0.01,
            imageFilter: sigma > 0.01
                ? ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma)
                : _noBlur,
            child: Transform.scale(
              scale: 0.985 + 0.015 * v,
              child: child,
            ),
          ),
        );
      },
      child: detail,
    );
  }
}

class _MonthDetail extends StatelessWidget {
  const _MonthDetail({
    super.key,
    required this.stat,
    required this.unit,
    required this.palette,
    required this.isCurrent,
  });

  final MonthlyWatchStat stat;
  final String unit;
  final HiemalPalette palette;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final poster = stat.favoritePicture;
    final monthLabel =
        '${_monthName(stat.month)} ${stat.month.year}'.toUpperCase();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          monthLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: 'Geist',
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
            color: p.flurry,
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 112,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${stat.guessed ? '~' : ''}${stat.total}',
                        style: TextStyle(
                          fontFamily: 'Geist',
                          fontSize: 48,
                          height: 1.0,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.8,
                          color: p.glacier,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          unit,
                          style: TextStyle(
                            fontFamily: 'Geist',
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: p.flurry,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(width: 1, height: 54, color: p.rime),
              const SizedBox(width: 12),
              Expanded(
                child: stat.favoriteTitle == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isCurrent
                                ? 'Nothing logged yet this month'
                                : 'Nothing logged this month',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Geist',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: p.glacier,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$unit you track will show up here',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Geist',
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: p.flurry,
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          if (poster != null && poster.isNotEmpty) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: CachedNetworkImage(
                                imageUrl: poster,
                                memCacheWidth: 160,
                                fadeInDuration: Duration.zero,
                                fadeOutDuration: Duration.zero,
                                width: 40,
                                height: 56,
                                fit: BoxFit.cover,
                                placeholder: (_, __) =>
                                    ColoredBox(color: p.snowbank),
                                errorWidget: (_, __, ___) => ColoredBox(
                                  color: p.snowbank,
                                  child: Icon(Icons.movie_outlined,
                                      size: 18, color: p.flurry),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  stat.favoriteTitle!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Geist',
                                    fontSize: 14,
                                    height: 1.12,
                                    fontWeight: FontWeight.w700,
                                    color: p.glacier,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'favorite of the month'
                                  '${stat.favoriteTotal > 0 ? ' · ${stat.favoriteTotal}' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Geist',
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w500,
                                    color: p.flurry,
                                  ),
                                ),
                              ],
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
}

/// Draggable timeline: one tick per month, selected dot follows the finger.
class _MonthTimelineScrubber extends StatelessWidget {
  const _MonthTimelineScrubber({
    required this.months,
    required this.selected,
    required this.currentIndex,
    required this.onChanged,
    required this.palette,
  });

  final List<MonthlyWatchStat> months;
  final int selected;
  final int currentIndex;
  final void Function(int) onChanged;
  final HiemalPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final count = months.length;
        final slot = width / count;

        void selectAt(double dx) {
          final index = (dx / slot).floor().clamp(0, count - 1);
          if (index != selected) onChanged(index);
        }

        return Semantics(
          slider: true,
          label: 'Month timeline',
          value:
              '${_monthName(months[selected].month)} ${months[selected].month.year}',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => selectAt(d.localPosition.dx),
            onHorizontalDragUpdate: (d) => selectAt(d.localPosition.dx),
            child: SizedBox(
              height: 54,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: slot / 2,
                    right: slot / 2,
                    top: 18,
                    child: Container(height: 2, color: p.rime),
                  ),
                  for (var i = 0; i < count; i++)
                    Positioned(
                      left: slot * i + slot / 2 - 3,
                      top: 17,
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: i == selected
                              ? p.glacier
                              : (months[i].total > 0 ? p.flurry : p.rimeStrong),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  Positioned(
                    left: slot * selected + slot / 2 - 8,
                    top: 10,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: p.glacier,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.drift, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: .25),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                  for (var i = 0; i < count; i++)
                    Positioned(
                      left: slot * i,
                      width: slot,
                      top: 34,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _monthName(months[i].month, short: true),
                          maxLines: 1,
                          style: TextStyle(
                            fontFamily: 'Geist',
                            fontSize: 9,
                            fontWeight: i == selected || i == currentIndex
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: i == selected
                                ? p.glacier
                                : (i == currentIndex ? p.flurry : p.rimeStrong),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Matching placeholder so the stats page can load straight into the card.
class MonthlyStatsSkeleton extends StatelessWidget {
  const MonthlyStatsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    return SkeletonShimmer(
      Container(
        height: 236,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        decoration: BoxDecoration(
          color: p.drift,
          borderRadius: HiemalShape.card,
          border: Border.all(color: p.rime),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const SkeletonBox(width: 84, height: 12, radius: 6),
                const Spacer(),
                const SkeletonBox(width: 84, height: 22, radius: 11),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 78, height: 10, radius: 5),
                    SizedBox(height: 8),
                    SkeletonBox(width: 86, height: 48, radius: 10),
                  ],
                ),
                const SizedBox(width: 16),
                const SkeletonBox(width: 1, height: 54, radius: 1),
                const SizedBox(width: 12),
                const SkeletonBox(width: 40, height: 56, radius: 8),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(height: 13, radius: 6),
                      SizedBox(height: 8),
                      SkeletonBox(width: 96, height: 10, radius: 5),
                    ],
                  ),
                ),
              ],
            ),
            const Spacer(),
            const SkeletonBox(height: 2, radius: 1),
            const SizedBox(height: 10),
            Row(
              children: [
                for (var i = 0; i < 12; i++)
                  const Expanded(
                    child: Center(
                      child: SkeletonBox(width: 14, height: 8, radius: 4),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

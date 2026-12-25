import 'dart:math';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:hiemal/constant.dart'
    show hiemalColorScheme, hiemalThemeData;
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/util/share_image.dart';
import 'package:hiemal/util/year_recap.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:intl/intl.dart';

const _monthNames = [
  'january', 'february', 'march', 'april', 'may', 'june', //
  'july', 'august', 'september', 'october', 'november', 'december',
];

String _count(num value) => NumberFormat.decimalPattern('en').format(value);

String _time(double hours) {
  if (hours < 48) return '${hours.round()} hours';
  final days = hours / 24;
  return '${days < 10 ? days.toStringAsFixed(1) : days.round()} days';
}

/// The year in anime, told with the posters themselves. Tap to go on, tap the
/// left edge to go back. Always dark, like a cinema.
class YearRecapScreen extends StatefulWidget {
  const YearRecapScreen({super.key, required this.recap, required this.name});

  final YearRecap recap;
  final String name;

  @override
  State<YearRecapScreen> createState() => _YearRecapScreenState();
}

class _YearRecapScreenState extends State<YearRecapScreen>
    with TickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1900));
  late final AnimationController _wall =
      AnimationController(vsync: this, duration: const Duration(minutes: 2));
  final _card = GlobalKey();
  int _page = 0;
  bool _busy = false;

  YearRecap get _year => widget.recap;

  late final List<Widget Function(HiemalPalette)> _pages = [
    _cover,
    _finished,
    if (_year.busiest != null) _months,
    if (_year.favourites.isNotEmpty) _favourite,
    if (_year.disagreement != null) _disagreement,
    if (_year.binge != null) _binge,
    _share,
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (HiemalMotion.reduceMotion(context)) {
      _enter.value = 1;
      _wall.stop();
    } else {
      if (_enter.isDismissed) _enter.forward();
      if (!_wall.isAnimating && _page == 0) _wall.repeat();
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    _wall.dispose();
    super.dispose();
  }

  void _go(int by) {
    final next = _page + by;
    if (next < 0 || next >= _pages.length) return;
    HiemalHaptics.select();
    setState(() => _page = next);
    if (HiemalMotion.reduceMotion(context)) return;
    _enter.forward(from: 0);
    // Only the cover needs the wall to move.
    next == 0 ? _wall.repeat() : _wall.stop();
  }

  @override
  Widget build(BuildContext context) {
    final still = HiemalMotion.reduceMotion(context);
    return Theme(
      data: hiemalThemeData(hiemalColorScheme(Brightness.dark)),
      child: Builder(builder: (context) {
        final p = HiemalPalette.of(context);
        return Scaffold(
          backgroundColor: p.frost,
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (details) => _go(details.globalPosition.dx <
                    MediaQuery.sizeOf(context).width * .3
                ? -1
                : 1),
            onHorizontalDragEnd: (details) {
              final speed = details.primaryVelocity ?? 0;
              if (speed.abs() > 120) _go(speed < 0 ? 1 : -1);
            },
            child: Stack(fit: StackFit.expand, children: [
              AnimatedSwitcher(
                duration: still ? Duration.zero : HiemalMotion.tabSwitch,
                transitionBuilder: (child, animation) => AnimatedBuilder(
                  animation: animation,
                  child: child,
                  builder: (context, child) {
                    final t = HiemalMotion.air.transform(animation.value);
                    final sigma = HiemalMotion.blurLarge * (1 - t);
                    return Opacity(
                      opacity: t,
                      child: Transform.scale(
                        scale: 1.04 - .04 * t,
                        child: ImageFiltered(
                          enabled: sigma > .1,
                          imageFilter: ui.ImageFilter.blur(
                              sigmaX: sigma, sigmaY: sigma),
                          child: child,
                        ),
                      ),
                    );
                  },
                ),
                layoutBuilder: (current, previous) => Stack(
                    fit: StackFit.expand,
                    children: [...previous, if (current != null) current]),
                child: KeyedSubtree(
                    key: ValueKey(_page), child: _pages[_page](p)),
              ),
              SafeArea(
                child: Align(alignment: Alignment.topCenter, child: _bar(p)),
              ),
            ]),
          ),
        );
      }),
    );
  }

  Widget _bar(HiemalPalette p) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 8, 0),
        child: Row(children: [
          for (var i = 0; i < _pages.length; i++)
            Expanded(
              child: AnimatedContainer(
                duration: HiemalMotion.standard,
                height: 3,
                margin: const EdgeInsets.only(right: 5),
                decoration: BoxDecoration(
                  color: i <= _page ? p.glacier : p.rimeStrong,
                  borderRadius: HiemalShape.pill,
                ),
              ),
            ),
          IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(Icons.close_rounded, color: p.glacier),
          ),
        ]),
      );

  // --- pieces ---------------------------------------------------------------

  /// 0..1 while the page's own time runs from [from] to [to].
  double _at(double from, double to, [Curve curve = HiemalMotion.enter]) =>
      curve.transform(((_enter.value - from) / (to - from)).clamp(0.0, 1.0));

  Widget _rise(Widget child, double from) => AnimatedBuilder(
        animation: _enter,
        child: child,
        builder: (context, child) {
          final t = _at(from, from + .35);
          return Opacity(
            opacity: t,
            child: Transform.translate(
                offset: Offset(0, 26 * (1 - t)), child: child),
          );
        },
      );

  Widget _title(String text, HiemalPalette p, {double size = 46}) => Text(
        text,
        style: TextStyle(
          fontFamily: 'Poppins',
          fontSize: size,
          height: 1.05,
          fontWeight: FontWeight.w700,
          letterSpacing: -size * .035,
          color: p.glacier,
        ),
      );

  Widget _text(String text, HiemalPalette p,
          {double size = 17, bool strong = false, int? lines}) =>
      Text(
        text,
        maxLines: lines,
        overflow: lines == null ? null : TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'Geist',
          fontSize: size,
          height: 1.35,
          fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
          color: strong ? p.glacier : p.flurry,
        ),
      );

  Widget _body(List<Widget> children,
          {MainAxisAlignment align = MainAxisAlignment.center}) =>
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 64, 24, 28),
          child: Column(
            mainAxisAlignment: align,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      );

  // --- pages ----------------------------------------------------------------

  Widget _cover(HiemalPalette p) => Stack(fit: StackFit.expand, children: [
        _PosterWall(titles: _year.titles, drift: _wall),
        // The posters sink into the dark, so the words keep a plain ground.
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                p.frost.withValues(alpha: .35),
                p.frost.withValues(alpha: .55),
                p.frost,
              ],
              stops: const [0, .45, .82],
            ),
          ),
        ),
        _body(align: MainAxisAlignment.end, [
          _rise(
              FittedBox(
                  fit: BoxFit.fitWidth,
                  child: _title('${_year.year}', p, size: 150)),
              .05),
          _rise(_title('your year in anime.', p, size: 28), .2),
          const SizedBox(height: 10),
          _rise(_text('tap to go on', p), .5),
        ]),
      ]);

  Widget _finished(HiemalPalette p) {
    final shown = _year.titles.take(70).toList();
    return _body([
      _rise(_text('you finished', p, size: 20), 0),
      AnimatedBuilder(
        animation: _enter,
        builder: (context, _) => FittedBox(
          fit: BoxFit.scaleDown,
          child: _title(
              _count((_year.titles.length * _at(.05, .7, Curves.easeOutCubic))
                  .round()),
              p,
              size: 150),
        ),
      ),
      _rise(_title('anime.', p), .15),
      const SizedBox(height: 12),
      _rise(
          _text(
              '${_count(_year.episodes)} episodes. '
              '${_time(_year.hours)} of your life.',
              p),
          .35),
      const SizedBox(height: 26),
      Flexible(
        child: LayoutBuilder(builder: (context, box) {
          // The largest posters that still all fit.
          var columns = 5;
          double cell() => (box.maxWidth - (columns - 1) * 5) / columns;
          while (columns < 14 &&
              (shown.length / columns).ceil() * (cell() * 1.5 + 5) >
                  box.maxHeight) {
            columns++;
          }
          return ClipRect(
            child: Wrap(spacing: 5, runSpacing: 5, children: [
              for (final (i, title) in shown.indexed)
                AnimatedBuilder(
                  animation: _enter,
                  child: _Poster(title.poster,
                      width: cell(), height: cell() * 1.5, radius: 7),
                  builder: (context, child) {
                    final from = .25 + .55 * i / shown.length;
                    final t = _at(from, from + .2, Curves.easeOutBack);
                    return Opacity(
                      opacity: t.clamp(0.0, 1.0),
                      child: Transform.scale(scale: t, child: child),
                    );
                  },
                ),
            ]),
          );
        }),
      ),
    ]);
  }

  /// A bar chart whose bars are the posters of that month.
  Widget _months(HiemalPalette p) {
    final best = _year.busiest!;
    final most = _year.months[best].length;
    return _body([
      _rise(_title('mostly ${_monthNames[best]}.', p), 0),
      const SizedBox(height: 10),
      _rise(_text('$most finished in one month.', p), .12),
      const SizedBox(height: 30),
      Flexible(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 420),
          child: LayoutBuilder(builder: (context, box) {
            final width = (box.maxWidth - 11 * 5) / 12;
            // Tall months stand for more than one title per poster.
            final rows = min(most, 14);
            int shown(int month) =>
                (_year.months[month].length * rows / most).ceil();
            final height = min(width * 1.5, (box.maxHeight - 26) / rows - 3);
            return Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var month = 0; month < 12; month++) ...[
                  if (month > 0) const SizedBox(width: 5),
                  SizedBox(
                    width: width,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final (i, title)
                            in _year.months[month]
                                .take(shown(month))
                                .toList()
                                .reversed
                                .indexed)
                          AnimatedBuilder(
                            animation: _enter,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: _Poster(title.poster,
                                  width: width, height: height, radius: 5),
                            ),
                            builder: (context, child) {
                              final row = shown(month) - 1 - i;
                              final from =
                                  .15 + month * .025 + row * .4 / rows;
                              final t = _at(from, from + .22);
                              return Opacity(
                                opacity: t *
                                    (month == best
                                        ? 1
                                        : 1 - .55 * _at(.7, 1)),
                                child: Transform.translate(
                                    offset: Offset(0, -60 * (1 - t)),
                                    child: child),
                              );
                            },
                          ),
                        const SizedBox(height: 5),
                        SizedBox(
                          height: 18,
                          child: _text(_monthNames[month][0], p,
                              size: 13, strong: month == best),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            );
          }),
        ),
      ),
    ]);
  }

  Widget _favourite(HiemalPalette p) {
    final best = _year.favourites.first;
    final rest = _year.favourites.skip(1).take(4).toList();
    return _body([
      _rise(_title('nothing beat this.', p, size: 40), 0),
      const SizedBox(height: 22),
      Flexible(
        child: _rise(
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 360),
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: _Poster(best.poster, radius: HiemalShape.radiusPoster),
              ),
            ),
            .1),
      ),
      const SizedBox(height: 16),
      _rise(
          Row(children: [
            Expanded(
              child: Text(best.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 19,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                      color: p.glacier)),
            ),
            const SizedBox(width: 16),
            _title('${best.mine}', p, size: 44),
          ]),
          .25),
      if (rest.isNotEmpty) ...[
        const SizedBox(height: 20),
        _rise(_text('close behind', p, size: 14), .4),
        const SizedBox(height: 8),
        Row(children: [
          for (final (i, title) in rest.indexed)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: _rise(
                  _Poster(title.poster, width: 58, height: 87, radius: 12),
                  .42 + i * .06),
            ),
        ]),
      ],
    ]);
  }

  Widget _disagreement(HiemalPalette p) {
    final it = _year.disagreement!;
    final loved = it.mine > it.mean;
    Widget score(String who, String value, double size, double from) => _rise(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _text(who, p, size: 14),
          _title(value, p, size: size),
        ]),
        from);
    return _body([
      _rise(
          _title(
              loved ? 'you saw something\nthey didn\'t.' : 'everyone else\nliked it.',
              p,
              size: 36),
          0),
      const SizedBox(height: 26),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _rise(
                    _Poster(it.poster,
                        width: 168,
                        height: 252,
                        radius: HiemalShape.radiusPoster),
                    .12),
                const SizedBox(width: 22),
                Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      score('everyone', it.mean.toStringAsFixed(1), 34, .3),
                      const SizedBox(height: 14),
                      score('you', '${it.mine}', 84, .45),
                    ]),
              ]),
        ),
      ),
      const SizedBox(height: 18),
      _rise(_text(it.title, p, strong: true, lines: 2), .3),
    ]);
  }

  Widget _binge(HiemalPalette p) {
    final it = _year.binge!;
    final days = it.days!;
    return _body([
      _rise(_title('${it.episodes} episodes.', p), 0),
      _rise(_title(days == 1 ? 'one day.' : '$days days.', p), .22),
      const SizedBox(height: 26),
      Flexible(
        child: _rise(
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 300),
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: _Poster(it.poster, radius: HiemalShape.radiusPoster),
              ),
            ),
            .38),
      ),
      const SizedBox(height: 18),
      _rise(_text(it.title, p, strong: true, lines: 2), .5),
      _rise(_text('hope you drank some water.', p, size: 15), .62),
    ]);
  }

  Widget _share(HiemalPalette p) => _body([
        Flexible(
          child: Center(
            child: _rise(
                FittedBox(
                  child: ClipRRect(
                    borderRadius: HiemalShape.card,
                    child: RepaintBoundary(
                      key: _card,
                      child: YearRecapCard(recap: _year, name: widget.name),
                    ),
                  ),
                ),
                0),
          ),
        ),
        const SizedBox(height: 20),
        _rise(
            Row(children: [
              Expanded(child: _button(p, 'share', true, () => _export(true))),
              const SizedBox(width: 10),
              Expanded(child: _button(p, 'save', false, () => _export(false))),
            ]),
            .3),
      ]);

  Widget _button(
          HiemalPalette p, String label, bool strong, VoidCallback onTap) =>
      HiemalPressable(
        onTap: _busy ? null : onTap,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: strong ? p.glacier : p.snowbank,
            borderRadius: HiemalShape.pill,
          ),
          child: Text(label,
              style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: strong ? p.frost : p.glacier,
              )),
        ),
      );

  Future<void> _export(bool share) async {
    setState(() => _busy = true);
    await HiemalShareImage.export(_card, name: '${_year.year}', share: share);
    if (mounted) setState(() => _busy = false);
  }
}

/// The picture people keep: 9:16, so it fills a story.
class YearRecapCard extends StatelessWidget {
  const YearRecapCard({super.key, required this.recap, required this.name});

  final YearRecap recap;
  final String name;

  @override
  Widget build(BuildContext context) {
    const p = HiemalPalette.dark;
    TextStyle geist(double size, FontWeight weight, Color color) => TextStyle(
        fontFamily: 'Geist',
        fontSize: size,
        height: 1.3,
        fontWeight: weight,
        color: color);
    TextStyle poppins(double size) => TextStyle(
        fontFamily: 'Poppins',
        fontSize: size,
        height: 1,
        fontWeight: FontWeight.w700,
        letterSpacing: -size * .045,
        color: p.glacier);
    Widget stat(String value, String label) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                  fit: BoxFit.scaleDown, child: Text(value, style: poppins(30))),
              const SizedBox(height: 3),
              Text(label, style: geist(12, FontWeight.w500, p.flurry)),
            ],
          ),
        );
    // Your best ones, or the first ones when nothing was scored.
    final wall = [
      ...recap.favourites,
      ...recap.titles.where((t) => !recap.favourites.contains(t)),
    ].take(6).toList();
    final days = recap.hours / 24;
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: 360,
        height: 640,
        color: p.frost,
        padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${recap.year}', style: poppins(104)),
            const SizedBox(height: 4),
            Text("$name's year in anime",
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: geist(15, FontWeight.w600, p.flurry)),
            const SizedBox(height: 18),
            Expanded(
              child: LayoutBuilder(builder: (context, box) {
                final rows = (wall.length / 3).ceil();
                final width = (box.maxWidth - 16) / 3;
                final height =
                    min(width * 1.5, (box.maxHeight - (rows - 1) * 8) / rows);
                return Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final title in wall)
                    _Poster(title.poster,
                        width: width, height: height, radius: 13),
                ]);
              }),
            ),
            const SizedBox(height: 14),
            Row(children: [
              stat(_count(recap.titles.length), 'anime'),
              stat(_count(recap.episodes), 'episodes'),
              days >= 2
                  ? stat(days.toStringAsFixed(days < 10 ? 1 : 0), 'days')
                  : stat('${recap.hours.round()}', 'hours'),
            ]),
            if (recap.genres.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text('mostly ${recap.genres.join(', ').toLowerCase()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: geist(13, FontWeight.w500, p.glacier)),
            ],
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: Text('hiemal', style: poppins(17))),
              Text('hiemal.vercel.app',
                  style: geist(12, FontWeight.w500, p.flurry)),
            ]),
          ],
        ),
      ),
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster(this.url, {this.width, this.height, this.radius = 10});

  final String? url;
  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final blank = ColoredBox(color: HiemalPalette.dark.snowbank);
    final pixels =
        ((width ?? 240) * MediaQuery.devicePixelRatioOf(context)).ceil();
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: url == null
            ? blank
            : CachedNetworkImage(
                imageUrl: url!,
                memCacheWidth: pixels.clamp(48, 720),
                fit: BoxFit.cover,
                fadeInDuration: HiemalMotion.reveal,
                placeholder: (_, __) => blank,
                errorWidget: (_, __, ___) => blank,
              ),
      ),
    );
  }
}

/// Columns of posters sliding past each other, a little askew.
class _PosterWall extends StatelessWidget {
  const _PosterWall({required this.titles, required this.drift});

  final List<RecapTitle> titles;
  final Animation<double> drift;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          const columns = 4, gap = 10.0;
          final width = box.maxWidth * 1.3 / columns - gap;
          final height = width * 1.5;
          final rows = (box.maxHeight * 1.4 / (height + gap)).ceil();
          final loop = rows * (height + gap);
          return ClipRect(
            child: OverflowBox(
              maxWidth: box.maxWidth * 1.3,
              maxHeight: double.infinity,
              child: Transform.rotate(
                angle: -.12,
                child: SizedBox(
                  height: box.maxHeight * 1.4,
                  child: Row(children: [
                    for (var column = 0; column < columns; column++)
                      Padding(
                        padding: const EdgeInsets.only(right: gap),
                        child: SizedBox(
                          width: width,
                          child: AnimatedBuilder(
                            animation: drift,
                            child: RepaintBoundary(
                              child: Column(children: [
                                for (var i = 0; i < rows * 2; i++)
                                  Padding(
                                    padding:
                                        const EdgeInsets.only(bottom: gap),
                                    child: _Poster(
                                      titles[(column * 5 + i % rows) %
                                              titles.length]
                                          .poster,
                                      width: width,
                                      height: height,
                                      radius: 14,
                                    ),
                                  ),
                              ]),
                            ),
                            builder: (context, child) => OverflowBox(
                              alignment: Alignment.topCenter,
                              maxHeight: double.infinity,
                              child: Transform.translate(
                                offset: Offset(
                                    0,
                                    -loop *
                                        (column.isEven
                                            ? drift.value
                                            : 1 - drift.value)),
                                child: child,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
          );
        },
      );
}

/// The way in, on the profile, around new year.
class YearRecapDoor extends StatelessWidget {
  const YearRecapDoor({super.key, required this.recap, required this.name});

  final YearRecap recap;
  final String name;

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    final posters = [
      ...recap.favourites,
      ...recap.titles.where((t) => !recap.favourites.contains(t)),
    ].take(3).toList().reversed.toList();
    return HiemalPressable(
      borderRadius: HiemalShape.card,
      semanticLabel: 'your ${recap.year}',
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => YearRecapScreen(recap: recap, name: name))),
      child: Container(
        height: 128,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: p.drift,
          borderRadius: HiemalShape.card,
          border: Border.all(color: p.rime),
        ),
        child: Stack(children: [
          for (final (i, title) in posters.indexed)
            PositionedDirectional(
              end: 18.0 + (posters.length - 1 - i) * 44,
              top: 18.0 + (posters.length - 1 - i) * 7,
              child: Transform.rotate(
                angle: .1 - .1 * (posters.length - 1 - i),
                child: _Poster(title.poster, width: 80, height: 120, radius: 12),
              ),
            ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 0, 190, 0),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('your ${recap.year}',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 26,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.9,
                          color: p.glacier,
                        )),
                  ),
                  const SizedBox(height: 4),
                  Text('${recap.titles.length} anime later',
                      maxLines: 2,
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: p.flurry,
                      )),
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

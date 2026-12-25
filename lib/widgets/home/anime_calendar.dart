import 'dart:async';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:hiemal/util/image_decode.dart';
import 'package:hiemal/util/perf_mode.dart';
import 'package:hiemal/api/hiemalapi.dart';
import 'package:hiemal/api/malapi.dart';
import 'package:hiemal/constant.dart';
import 'package:hiemal/util/file_service.dart';
import 'package:hiemal/util/local_profile_service.dart';
import 'package:hiemal/util/upcoming_releases.dart';
import 'dart:io';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/pages/animedetailed/synopsiswidget.dart';
import 'package:hiemal/screens/contentdetailedscreen.dart';
import 'package:hiemal/widgets/custombutton.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal/widgets/hiemal/stagger.dart';
import 'package:hiemal/widgets/slivers.dart';
import 'package:hiemal_commons/commons.dart';
import 'package:flutter/material.dart';
import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../api/maluser.dart';

class SchduledNode {
  final ScheduleData scheduleData;
  final Node anime;

  SchduledNode(this.scheduleData, this.anime);
}

class AnimeCalendarWidget extends StatefulWidget {
  final bool showCloseButton;

  /// Test seam: supplies releases directly, bypassing MAL/LiveChart.
  final Future<List<UpcomingRelease>> Function()? releasesLoader;

  const AnimeCalendarWidget(
      {Key? key, this.showCloseButton = true, this.releasesLoader})
      : super(key: key);

  @override
  State<AnimeCalendarWidget> createState() => _AnimeCalendarWidgetState();
}

class _AnimeCalendarWidgetState extends State<AnimeCalendarWidget> {
  late Future<List<UpcomingRelease>> _releases;

  void onClose() => Navigator.pop(context);

  @override
  void initState() {
    super.initState();
    _setFutures();
  }

  _setFutures([bool fromCache = true]) {
    if (widget.releasesLoader != null) {
      _releases = widget.releasesLoader!();
      return;
    }
    HiemalApi.i.resetScheduleForMalIds();
    _releases = _loadReleases(fromCache);
  }

  // Schedule view, independent of the notification toggle/permission:
  // same release computation as the episode-alert planner (LiveChart
  // preferred, MAL broadcast fallback), from MAL watching + plan-to-watch
  // (plan-to-watch included because it costs one more call on the same
  // fetch and the legacy calendar listed it) plus local-profile entries.
  // No anti-spam shaping: every release in the horizon is listed.
  Future<List<UpcomingRelease>> _loadReleases(bool fromCache) async {
    await LocalProfileService.i.load();
    final localOnly = LocalProfileService.i.useLocal;
    var schedule = <int, ScheduleData>{};
    try {
      schedule = await HiemalApi.i.scheduleForMalIds;
    } catch (e) {
      logHiemal(e);
    }
    final nodeById = <int, Node>{};
    final localIds = <int>{};
    var loadedAny = false;
    if (!localOnly) {
      for (final status in const ['watching', 'plan_to_watch']) {
        try {
          final result = await MalUser.getMyContentList(
              category: 'anime',
              status: status,
              limit: 1000,
              fromCache: fromCache);
          loadedAny = true;
          for (final e in result.data ?? []) {
            final content = e.content;
            if (content is Node && content.id != null) {
              // List nodes can arrive without a status; the sheet's
              // Watching/PTW filter reads it, so backfill the requested one.
              final mls = content.myListStatus;
              final hasStatus =
                  mls is MyAnimeListStatus && mls.status != null;
              nodeById[content.id!] = hasStatus
                  ? content
                  : content.copyWith(
                      myListStatus: MyAnimeListStatus(status: status));
            }
          }
        } catch (e) {
          logHiemal(e);
        }
      }
    }
    if (LocalProfileService.i.hasProfile) loadedAny = true;
    for (final status in const ['watching', 'plan_to_watch']) {
      for (final entry in LocalProfileService.i.entriesByStatus(status)) {
        if (entry['category'] == 'manga') continue;
        final id = int.tryParse('${entry['id']}');
        if (id == null || nodeById.containsKey(id)) continue;
        localIds.add(id);
        nodeById[id] = Node(
          id: id,
          title: entry['title'] as String?,
          nodeCategory: 'anime',
          myListStatus: MyAnimeListStatus(status: status),
          mainPicture: entry['picture'] != null
              ? Picture(large: '${entry['picture']}')
              : null,
        );
      }
    }
    // Every source failed: surface the error/retry state, not empty copy.
    if (!loadedAny && nodeById.isEmpty) {
      throw StateError('watching list unavailable');
    }
    return buildUpcomingReleases(
      nodes: nodeById.values,
      scheduleById: schedule,
      now: DateTime.now(),
      broadcastForMissing: (id) async {
        if (!localIds.contains(id)) return null;
        final detailed = await MalApi.getAnimeDetails(id,
            fields: ['broadcast', 'title'], fromCache: true);
        return detailed.broadcast;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<UpcomingRelease>>(
      future: _releases,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _scaffoldWrapper(
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  title(S.current.Error_Loading_Content, fontSize: 16.0),
                  SB.h20,
                  ShadowButton(
                    onPressed: () => setState(() => _setFutures(false)),
                    child: Text(S.current.refresh),
                  ),
                ],
              ),
            ),
            onClose: onClose,
            onRefesh: () => setState(() => _setFutures(false)),
          );
        }
        if (!snapshot.hasData) return loading;
        return _buildScheduleTree(snapshot.data!);
      },
    );
  }

  Widget get loading {
    return _scaffoldWrapper(
      CustomScrollWrapper(
        [
          SB.lh30,
          SliverWrapper(loadingCenter()),
        ],
      ),
      onClose: onClose,
      onRefesh: null,
    );
  }

  Widget _buildScheduleTree(List<UpcomingRelease> releases) {
    final nodes = [
      for (final r in releases) SchduledNode(r.scheduleData, r.node),
    ]..sort((a, b) => a.scheduleData.timestamp! - b.scheduleData.timestamp!);
    return _scaffoldWrapper(
      nodes.isEmpty
          ? _NothingAiring(label: S.current.No_Scheduled_Notificatons)
          : _AiringWeek(nodes: nodes),
      onClose: onClose,
      onRefesh: () => setState(() => _setFutures(false)),
    );
  }

  Widget _scaffoldWrapper(
    Widget child, {
    VoidCallback? onClose,
    VoidCallback? onRefesh,
  }) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(S.current.AnimeCalendar),
        actions: _actions(
          onClose: onClose,
          onRefesh: onRefesh,
          showCloseButton: widget.showCloseButton,
        ),
      ),
      body: child,
    );
  }

}

List<Widget> _actions({
  VoidCallback? onClose,
  VoidCallback? onRefesh,
  bool showCloseButton = true,
}) {
  return [
    IconButton(
      onPressed: onRefesh,
      icon: Icon(Icons.refresh),
    ),
    if (showCloseButton)
      IconButton(
        onPressed: onClose,
        icon: Icon(Icons.close),
      )
  ];
}

/// The week at a glance: a ribbon of days, the next episode up front, and a
/// timeline of everything airing.
class _AiringWeek extends StatefulWidget {
  const _AiringWeek({required this.nodes});

  /// Sorted by air time.
  final List<SchduledNode> nodes;

  @override
  State<_AiringWeek> createState() => _AiringWeekState();
}

class _AiringWeekState extends State<_AiringWeek> {
  static const _days = 8;
  static const _railX = 66.0;

  // shortcut: every row is built up front so a tap can glide to any day; fine
  // for one week of a watchlist, switch to slivers if the horizon grows.
  final _scroll = ScrollController();
  final _viewport = GlobalKey();
  final _dayKeys = List.generate(_days, (_) => GlobalKey());
  Timer? _clock;
  DateTime _now = DateTime.now();
  String? _status;
  int _day = 0;
  bool _gliding = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_followScroll);
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  DateTime _dateOf(int day) => DateTime(_now.year, _now.month, _now.day + day);

  DateTime _airs(SchduledNode node) => DateTime.fromMillisecondsSinceEpoch(
      node.scheduleData.timestamp! * 1000);

  List<SchduledNode> get _shown => widget.nodes
      .where((n) =>
          _status == null ||
          (n.anime.myListStatus as MyAnimeListStatus?)?.status == _status)
      .toList();

  List<SchduledNode> _on(int day, List<SchduledNode> nodes) {
    final date = _dateOf(day);
    return nodes.where((n) => DateUtils.isSameDay(_airs(n), date)).toList();
  }

  /// The ribbon follows the list: the last day whose title reached the top.
  void _followScroll() {
    if (_gliding) return;
    final view = _viewport.currentContext?.findRenderObject();
    if (view is! RenderBox) return;
    final top = view.localToGlobal(Offset.zero).dy + 120;
    var day = 0;
    for (var i = 0; i < _days; i++) {
      final box = _dayKeys[i].currentContext?.findRenderObject();
      if (box is RenderBox && box.localToGlobal(Offset.zero).dy <= top) day = i;
    }
    if (day != _day) {
      HiemalHaptics.select();
      setState(() => _day = day);
    }
  }

  Future<void> _glideTo(int day) async {
    HiemalHaptics.select();
    setState(() => _day = day);
    _gliding = true;
    if (day == 0) {
      await _scroll.animateTo(0,
          duration: _glide, curve: HiemalMotion.inOut);
    } else {
      final target = _dayKeys[day].currentContext;
      if (target != null) {
        await Scrollable.ensureVisible(target,
            duration: _glide, curve: HiemalMotion.inOut);
      }
    }
    _gliding = false;
  }

  Duration get _glide => HiemalMotion.reduceMotion(context)
      ? const Duration(milliseconds: 1)
      : HiemalMotion.tabSwitch;

  @override
  Widget build(BuildContext context) {
    final nodes = _shown;
    final next = nodes.where((n) => _airs(n).isAfter(_now)).firstOrNull;
    var index = 0;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(children: [
          _ribbon(nodes),
          Expanded(
            child: SingleChildScrollView(
              key: _viewport,
              controller: _scroll,
              padding: EdgeInsets.fromLTRB(
                  0, 8, 0, 40 + MediaQuery.viewPaddingOf(context).bottom),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _filters(),
                  if (next == null && nodes.isEmpty)
                    _NothingAiring(label: S.current.No_Scheduled_Notificatons),
                  if (next != null)
                    HiemalStagger(
                      index: index++,
                      beginScale: .97,
                      child: _hero(next),
                    ),
                  for (var day = 0; day < _days; day++)
                    if (_on(day, nodes) case final airing
                        when airing.isNotEmpty) ...[
                      _dayTitle(day, airing.length),
                      for (final (i, node) in airing.indexed) ...[
                        if (day == 0 &&
                            _airs(node).isAfter(_now) &&
                            (i == 0 || !_airs(airing[i - 1]).isAfter(_now)))
                          _nowLine(),
                        HiemalStagger(index: index++, child: _row(node)),
                      ],
                    ],
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _ribbon(List<SchduledNode> nodes) {
    final p = HiemalPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: SizedBox(
        height: 76,
        child: LayoutBuilder(builder: (context, box) {
          final slot = box.maxWidth / _days;
          return Stack(children: [
            AnimatedPositioned(
              duration: HiemalMotion.reduceMotion(context)
                  ? Duration.zero
                  : HiemalMotion.large,
              curve: HiemalMotion.enter,
              left: slot * _day + 2,
              top: 0,
              bottom: 0,
              width: slot - 4,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: p.glacier,
                  borderRadius: HiemalShape.tile,
                ),
              ),
            ),
            Positioned.fill(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var day = 0; day < _days; day++)
                    Expanded(
                        child: _ribbonDay(day, _on(day, nodes).length, p)),
                ],
              ),
            ),
          ]);
        }),
      ),
    );
  }

  Widget _ribbonDay(int day, int count, HiemalPalette p) {
    final date = _dateOf(day);
    final selected = day == _day;
    final ink = selected
        ? p.frost
        : count == 0
            ? p.rimeStrong
            : p.glacier;
    return Semantics(
      button: true,
      selected: selected,
      label: '${DateFormat.MMMEd().format(date)}, $count',
      excludeSemantics: true,
      child: HiemalPressScale(
        scale: .9,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: count == 0 && day != 0 ? null : () => _glideTo(day),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: AnimatedDefaultTextStyle(
              duration: HiemalMotion.standard,
              style: TextStyle(fontFamily: 'Geist', color: ink),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(DateFormat.E().format(date),
                    style: const TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text('${date.day}',
                    style: const TextStyle(
                        fontSize: 19, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                // One dot per episode, up to three.
                SizedBox(
                  height: 5,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    for (var i = 0; i < count.clamp(0, 3); i++)
                      Container(
                        width: 4,
                        height: 4,
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        decoration:
                            BoxDecoration(color: ink, shape: BoxShape.circle),
                      ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _filters() {
    final p = HiemalPalette.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Row(children: [
        for (final (status, label) in [
          (null, S.current.All),
          ('watching', S.current.Watching),
          ('plan_to_watch', S.current.Plan_To_Watch),
        ])
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: HiemalPressable(
              onTap: () => setState(() => _status = status),
              child: AnimatedContainer(
                duration: HiemalMotion.standard,
                curve: HiemalMotion.air,
                constraints: const BoxConstraints(minHeight: 40),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                decoration: BoxDecoration(
                  color: _status == status ? p.snowbank : Colors.transparent,
                  borderRadius: HiemalShape.pill,
                  border: Border.all(
                      color: _status == status ? p.glacier : p.rime),
                ),
                child: Text(label,
                    style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _status == status ? p.glacier : p.flurry)),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _hero(SchduledNode node) {
    final p = HiemalPalette.of(context);
    final url = _urlOf(node);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: HiemalPressScale(
        tilt: true,
        child: Material(
          color: p.drift,
          shape: RoundedRectangleBorder(
            borderRadius: HiemalShape.card,
            side: BorderSide(color: p.rime),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(children: [
            if (url != null && !PerfMode.potato)
              Positioned.fill(
                child: RepaintBoundary(
                  child: Stack(fit: StackFit.expand, children: [
                    ImageFiltered(
                      imageFilter:
                          ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                      child: CachedNetworkImage(
                        imageUrl: url,
                        memCacheWidth: 160,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                    ColoredBox(color: p.frost.withValues(alpha: .62)),
                  ]),
                ),
              ),
            InkWell(
              onTap: () => _open(node),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CountDownWidget(
                          key: ValueKey(node.scheduleData.timestamp),
                          timestamp: node.scheduleData.timestamp!,
                          customTimer: (t) => _countdown(t, p),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          node.anime.title ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Geist',
                            fontSize: 17,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                            color: p.glacier,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            if (node.scheduleData.episode != null)
                              'Episode ${node.scheduleData.episode}',
                            '${DateFormat.E().format(_airs(node))} ${_time(node)}',
                          ].join('  \u00b7  '),
                          style: _meta(p),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  _poster(node, 96, 144, HiemalShape.tile),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// The two largest units, big, so the wait reads at a glance.
  Widget _countdown(CWTime t, HiemalPalette p) {
    final parts = [
      if (t.days > 0) (t.days, 'd'),
      if (t.days > 0 || t.hours > 0) (t.hours, 'h'),
      if (t.days == 0) (t.minutes, 'm'),
      if (t.days == 0 && t.hours == 0) (t.seconds, 's'),
    ];
    final big = TextStyle(
      fontFamily: 'Poppins',
      fontSize: 42,
      height: 1.05,
      letterSpacing: -1.6,
      fontWeight: FontWeight.w700,
      color: p.glacier,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: t.timerOver
          ? Text('on air', style: big)
          : Text.rich(TextSpan(children: [
              for (final (value, unit) in parts) ...[
                TextSpan(text: '$value', style: big),
                TextSpan(
                    text: '$unit ',
                    style: big.copyWith(
                        fontSize: 20, letterSpacing: 0, color: p.flurry)),
              ],
            ])),
    );
  }

  Widget _dayTitle(int day, int count) {
    final p = HiemalPalette.of(context);
    final date = _dateOf(day);
    final name = DateFormat.EEEE().format(date);
    return Padding(
      key: _dayKeys[day],
      padding: const EdgeInsets.fromLTRB(16, 26, 16, 10),
      child: Row(children: [
        if (day == 0)
          Container(
            key: const ValueKey('animeCalendarTodayPill'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: p.ice,
              borderRadius: HiemalShape.pill,
            ),
            child: Text(name,
                style: TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: p.frost)),
          )
        else
          Text(name,
              style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 22,
                  letterSpacing: -.6,
                  fontWeight: FontWeight.w700,
                  color: p.glacier)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(DateFormat.MMMd().format(date), style: _meta(p)),
        ),
        Text('$count', style: _meta(p)),
      ]),
    );
  }

  Widget _nowLine() {
    final p = HiemalPalette.of(context);
    return SizedBox(
      height: 26,
      child: Row(children: [
        SizedBox(
          width: _railX - 8,
          child: Text(
            DateFormat.Hm().format(_now),
            textAlign: TextAlign.center,
            style: _meta(p).copyWith(
                color: p.glacier, fontWeight: FontWeight.w700),
          ),
        ),
        _NowDot(color: p.ice),
        Expanded(
          child: Container(
            height: 1.5,
            margin: const EdgeInsets.only(right: 16),
            color: p.ice,
          ),
        ),
      ]),
    );
  }

  Widget _row(SchduledNode node) {
    final p = HiemalPalette.of(context);
    final aired = !_airs(node).isAfter(_now);
    return Opacity(
      opacity: aired ? .45 : 1,
      child: CustomPaint(
        painter: _RailPainter(p, x: _railX, aired: aired),
        child: Row(children: [
          SizedBox(
            width: _railX - 8,
            child: Text(
              _time(node),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: p.glacier,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 5, 16, 5),
              child: HiemalPressScale(
                child: Material(
                  color: p.drift,
                  shape: RoundedRectangleBorder(
                    borderRadius: HiemalShape.tile,
                    side: BorderSide(color: p.rime),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _open(node),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(children: [
                        _poster(node, 58, 84,
                            const BorderRadius.all(Radius.circular(15))),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                node.anime.title ?? '',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Geist',
                                  fontSize: 15,
                                  height: 1.2,
                                  fontWeight: FontWeight.w600,
                                  color: p.glacier,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                [
                                  // Unknown for the MAL broadcast fallback.
                                  if (node.scheduleData.episode != null)
                                    'Episode ${node.scheduleData.episode}',
                                  aired ? 'aired' : _wait(node),
                                ].join('  \u00b7  '),
                                style: _meta(p),
                              ),
                            ],
                          ),
                        ),
                        if (!aired)
                          IconButton(
                            tooltip: S.current.Add_To_Calendar_Prompt,
                            icon: Icon(Icons.edit_calendar_outlined,
                                size: 20, color: p.flurry),
                            onPressed: () => _addToCalendar(node),
                          ),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _poster(
      SchduledNode node, double width, double height, BorderRadius radius) {
    final p = HiemalPalette.of(context);
    final url = _urlOf(node);
    return ClipRRect(
      borderRadius: radius,
      child: Container(
        width: width,
        height: height,
        color: p.snowbank,
        child: url == null
            ? Icon(Icons.ac_unit_rounded, size: 20, color: p.rimeStrong)
            : CachedNetworkImage(
                imageUrl: url,
                memCacheWidth: decodeWidthFor(context, width: width),
                fit: BoxFit.cover,
                fadeInDuration: HiemalMotion.standard,
                errorWidget: (_, __, ___) =>
                    Icon(Icons.ac_unit_rounded, size: 20, color: p.rimeStrong),
              ),
      ),
    );
  }

  String? _urlOf(SchduledNode node) {
    final url = node.anime.mainPicture?.large ?? node.anime.mainPicture?.medium;
    return url == null || url.isEmpty ? null : url;
  }

  TextStyle _meta(HiemalPalette p) => TextStyle(
      fontFamily: 'Geist',
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: p.flurry);

  String _time(SchduledNode node) => DateFormat.Hm().format(_airs(node));

  String _wait(SchduledNode node) {
    final left = _airs(node).difference(_now);
    if (left.inDays > 0) return 'in ${left.inDays}d ${left.inHours % 24}h';
    if (left.inHours > 0) return 'in ${left.inHours}h ${left.inMinutes % 60}m';
    return 'in ${left.inMinutes + 1}m';
  }

  void _open(SchduledNode node) => gotoPage(
      context: context, newPage: ContentDetailedScreen(node: node.anime));
  void _addToCalendar(SchduledNode node) {
    _showAddToCalendarSheet(node);
  }

  void _showAddToCalendarSheet(SchduledNode node) {
    final anime = node.anime;
    final schedule = node.scheduleData;
    final startDate =
        DateTime.fromMillisecondsSinceEpoch(schedule.timestamp! * 1000);
    final endDate = startDate.add(Duration(minutes: 25));
    final canRecurring = anime.numEpisodes != null && anime.numEpisodes != 0;

    showCustomSheet(
      context: context,
      child: SafeArea(
        child: StatefulBuilder(
          builder: (context, setSheetState) {
            bool recurring = canRecurring;
            return _AddToCalendarSheetContent(
              animeTitle: anime.title ?? '',
              startDate: startDate,
              endDate: endDate,
              canRecurring: canRecurring,
              initialRecurring: recurring,
              onConfirm: (useRecurring) {
                _createCalendarEvent(node, startDate, endDate,
                    useRecurring: useRecurring);
              },
              onDownloadICS: (useRecurring) => _downloadICS(node, useRecurring),
              onShareICS: Platform.isLinux
                  ? null
                  : (useRecurring) => _shareICS(node, useRecurring),
            );
          },
        ),
      ),
    );
  }

  void _createCalendarEvent(
    SchduledNode node,
    DateTime startDate,
    DateTime endDate, {
    required bool useRecurring,
  }) {
    final anime = node.anime;
    final schedule = node.scheduleData;

    Recurrence? recurrence;
    if (useRecurring && anime.numEpisodes != null && schedule.episode != null) {
      final total = anime.numEpisodes!;
      final nextEp = schedule.episode!;
      int occurrences = total - nextEp + 1;
      if (occurrences < 1) occurrences = 1;
      recurrence = Recurrence(
        frequency: Frequency.weekly,
        ocurrences: occurrences,
      );
    }

    final Event event = Event(
      title: _getCalendarTitle(schedule, anime, recurrence),
      description: _getAnimeDescription(anime, schedule),
      startDate: startDate,
      endDate: endDate,
      iosParams: IOSParams(
        reminder: Duration(minutes: 10),
        url: anime.mainPicture?.large ?? '',
      ),
      androidParams: AndroidParams(
        emailInvites: [],
      ),
      recurrence: recurrence,
    );

    Add2Calendar.addEvent2Cal(event).then((result) {
      if (result) {
        showSnackBar(Text(S.current.Event_Added_To_Calendar));
      } else {
        showSnackBar(Text(S.current.Error_Adding_Event_To_Calendar));
      }
    }).catchError((e) {
      logHiemal('Error adding event to calendar: $e');
      showSnackBar(Text(S.current.Error_Adding_Event_To_Calendar));
    });
  }

  String _getCalendarTitle(
      ScheduleData schedule, Node anime, Recurrence? recurrence,
      [int? episode]) {
    return recurrence != null
        ? '${anime.title} Episode Release Reminder'
        : 'Ep ${episode ?? schedule.episode ?? '?'} - ${anime.title}';
  }

  _getAnimeDescription(Node anime, ScheduleData schedule,
      [int? episode, int? timestamp]) {
    final title =
        '${anime.title} - Episode ${episode ?? schedule.episode ?? '?'}';
    final stamp = timestamp ?? schedule.timestamp;
    final airDate = stamp != null
        ? DateFormat.yMMMd()
            .format(DateTime.fromMillisecondsSinceEpoch(stamp * 1000))
        : '?';
    final relatedLinks = schedule.relatedLinks;
    final linksBuffer = StringBuffer();

    if (relatedLinks != null) {
      void appendLink(String? label, String? url) {
        if (url != null && url.isNotEmpty) {
          linksBuffer.writeln('$label: $url');
        }
      }

      appendLink('Website', relatedLinks.website);
      appendLink('Twitter', relatedLinks.twitter);
      appendLink('AniList', relatedLinks.anilist);
      appendLink('MyAnimeList', relatedLinks.mal);
      appendLink('AniDB', relatedLinks.anidb);
      appendLink('AnimePlanet', relatedLinks.animePlanet);
      appendLink('AniSearch', relatedLinks.anisearch);
      appendLink('Kitsu', relatedLinks.kitsu);
      appendLink('Crunchyroll', relatedLinks.crunchyroll);
      appendLink('Hidive', relatedLinks.hidive);
      appendLink('Netflix', relatedLinks.netflix);
    }

    return '$title\nAir Date: $airDate\n\nLinks:\n${linksBuffer.toString()}\n'
        'This is a reminder for the scheduled episode of $title. \n\n Generated by Hiemal.';
  }

  void _shareICS(SchduledNode node, bool useRecurring) async {
    Navigator.of(context).pop();
    final file = await _generateICSFile(node, useRecurring);
    if (file != null) {
      Share.shareXFiles([XFile(file.path)]);
    }
  }

  void _downloadICS(SchduledNode node, bool useRecurring) async {
    Navigator.of(context).pop();
    final file = await _generateICSFile(node, useRecurring);
    if (file != null) {
      showToast(S.current.File_Saved);
    }
  }

  Future<File?> _generateICSFile(SchduledNode node, bool useRecurring) async {
    final anime = node.anime;
    final schedule = node.scheduleData;
    final startDate =
        DateTime.fromMillisecondsSinceEpoch(schedule.timestamp! * 1000);
    final endDate = startDate.add(Duration(minutes: 25));

    final buffer = StringBuffer();
    buffer.writeln('BEGIN:VCALENDAR');
    buffer.writeln('VERSION:2.0');
    buffer.writeln('PRODID:-//Hiemal//NONSGML v1.0//EN');

    // Check if we should generate a recurring event instead of multiple events
    bool canGenerateRecurring =
        useRecurring && anime.numEpisodes != null && schedule.episode != null;

    if (canGenerateRecurring) {
      // Generate a single recurring event
      final total = anime.numEpisodes!;
      final nextEp = schedule.episode!;
      int occurrences = total - nextEp + 1;
      if (occurrences < 1) occurrences = 1;

      final description = _getAnimeDescription(anime, schedule).toString();
      final title = _getCalendarTitle(schedule, anime, null);

      buffer.write(_generateRecurringEventString(
          title, description, startDate, endDate, occurrences));
    } else {
      // Generate multiple individual events (existing behavior)
      int occurrences = 1;
      if (useRecurring &&
          anime.numEpisodes != null &&
          schedule.episode != null) {
        final total = anime.numEpisodes!;
        final nextEp = schedule.episode!;
        occurrences = total - nextEp + 1;
        if (occurrences < 1) occurrences = 1;
      }

      for (int i = 0; i < occurrences; i++) {
        final ep = (schedule.episode ?? 1) + i;
        final start = startDate.add(Duration(days: 7 * i));
        final end = endDate.add(Duration(days: 7 * i));
        final timestamp = start.millisecondsSinceEpoch ~/ 1000;

        final description =
            _getAnimeDescription(anime, schedule, ep, timestamp).toString();
        final title = _getCalendarTitle(schedule, anime, null, ep);

        buffer.write(_generateEventString(title, description, start, end));
      }
    }

    buffer.writeln('END:VCALENDAR');

    final fileName = '${anime.title ?? "anime"}_calendar.ics'
        .replaceAll(RegExp(r'[^\w\s\.]'), '');

    try {
      return await FileStorage.writeFile(buffer.toString(), fileName);
    } catch (e) {
      logHiemal(e);
      showToast(S.current.Error_Saving_File);
      return null;
    }
  }

  String _generateEventString(
      String title, String description, DateTime start, DateTime end) {
    final dateFormat = DateFormat("yyyyMMdd'T'HHmmss'Z'");
    final buffer = StringBuffer();
    buffer.writeln('BEGIN:VEVENT');
    buffer.writeln(
        'UID:${start.millisecondsSinceEpoch}-${title.hashCode}@hiemal');
    buffer.writeln('DTSTAMP:${dateFormat.format(DateTime.now().toUtc())}');
    buffer.writeln('DTSTART:${dateFormat.format(start.toUtc())}');
    buffer.writeln('DTEND:${dateFormat.format(end.toUtc())}');
    buffer.writeln('SUMMARY:$title');
    buffer.writeln('DESCRIPTION:${description.replaceAll('\n', '\\n')}');
    buffer.writeln('END:VEVENT');
    return buffer.toString();
  }

  String _generateRecurringEventString(String title, String description,
      DateTime start, DateTime end, int occurrences) {
    final dateFormat = DateFormat("yyyyMMdd'T'HHmmss'Z'");
    final buffer = StringBuffer();
    buffer.writeln('BEGIN:VEVENT');
    buffer.writeln(
        'UID:${start.millisecondsSinceEpoch}-${title.hashCode}@hiemal');
    buffer.writeln('DTSTAMP:${dateFormat.format(DateTime.now().toUtc())}');
    buffer.writeln('DTSTART:${dateFormat.format(start.toUtc())}');
    buffer.writeln('DTEND:${dateFormat.format(end.toUtc())}');
    buffer.writeln('SUMMARY:$title');
    buffer.writeln('DESCRIPTION:${description.replaceAll('\n', '\\n')}');
    buffer.writeln('RRULE:FREQ=WEEKLY;COUNT=$occurrences');
    buffer.writeln('END:VEVENT');
    return buffer.toString();
  }
}

/// The vertical line episodes hang on, with a stop per episode.
class _RailPainter extends CustomPainter {
  const _RailPainter(this.palette, {required this.x, required this.aired});

  final HiemalPalette palette;
  final double x;
  final bool aired;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = palette.rime
          ..strokeWidth = 1.5);
    final stop = Offset(x, size.height / 2);
    canvas.drawCircle(stop, 5, Paint()..color = palette.frost);
    canvas.drawCircle(
        stop,
        4,
        Paint()
          ..color = aired ? palette.rimeStrong : palette.glacier
          ..style = aired ? PaintingStyle.fill : PaintingStyle.stroke
          ..strokeWidth = 1.5);
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.palette != palette || old.aired != aired;
}

/// Breathes on the timeline to say "you are here".
class _NowDot extends StatefulWidget {
  const _NowDot({required this.color});

  final Color color;

  @override
  State<_NowDot> createState() => _NowDotState();
}

class _NowDotState extends State<_NowDot> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (HiemalMotion.reduceMotion(context)) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat();
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: SizedBox.square(
          dimension: 16,
          child: Stack(alignment: Alignment.center, children: [
            FadeTransition(
              opacity: Tween<double>(begin: .5, end: 0).animate(_pulse),
              child: ScaleTransition(
                scale: Tween<double>(begin: .4, end: 1.5).animate(
                    CurvedAnimation(parent: _pulse, curve: HiemalMotion.enter)),
                child: _dot(16),
              ),
            ),
            _dot(9),
          ]),
        ),
      );

  Widget _dot(double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      );
}

class _NothingAiring extends StatelessWidget {
  const _NothingAiring({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 72),
      child: Column(children: [
        Icon(Icons.ac_unit_rounded, size: 44, color: p.rimeStrong),
        const SizedBox(height: 16),
        Text(label,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: p.flurry)),
      ]),
    );
  }
}
class _AddToCalendarSheetContent extends StatefulWidget {
  final String animeTitle;
  final DateTime startDate;
  final DateTime endDate;
  final bool canRecurring;
  final bool initialRecurring;
  final ValueChanged<bool> onConfirm;
  final ValueChanged<bool>? onDownloadICS;
  final ValueChanged<bool>? onShareICS;

  const _AddToCalendarSheetContent({
    Key? key,
    required this.animeTitle,
    required this.startDate,
    required this.endDate,
    required this.canRecurring,
    required this.initialRecurring,
    required this.onConfirm,
    this.onDownloadICS,
    this.onShareICS,
  }) : super(key: key);

  @override
  State<_AddToCalendarSheetContent> createState() =>
      _AddToCalendarSheetContentState();
}

class _AddToCalendarSheetContentState
    extends State<_AddToCalendarSheetContent> {
  late bool _recurring;

  @override
  void initState() {
    super.initState();
    _recurring = widget.initialRecurring;
  }

  @override
  Widget build(BuildContext context) {
    final timeStr = DateFormat.yMMMd().add_Hm().format(widget.startDate);
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: 16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.event_available),
              SB.w10,
              Expanded(
                child: title(
                  S.current.Add_To_Calendar_Prompt,
                  fontSize: 22,
                ),
              ),
            ],
          ),
          SB.h30,
          title(
            widget.animeTitle,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
          SB.h10,
          iconAndText(Icons.access_time, timeStr, fontSize: 13),
          if (widget.canRecurring) ...[
            SB.h20,
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(S.current.Add_Recurring_Event),
              subtitle: Text(S.current.Add_Recurring_Event_Desc),
              value: _recurring,
              onChanged: (v) => setState(() => _recurring = v),
            ),
          ],
          SB.h20,
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (widget.onShareICS != null)
                PlainButton(
                  onPressed: () =>
                      widget.onShareICS!(_recurring && widget.canRecurring),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.share, size: 18),
                      SB.w10,
                      Text(S.current.Share_ICS),
                    ],
                  ),
                ),
              if (widget.onDownloadICS != null)
                PlainButton(
                  onPressed: () =>
                      widget.onDownloadICS!(_recurring && widget.canRecurring),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.download, size: 18),
                      SB.w10,
                      Text(S.current.Download_ICS),
                    ],
                  ),
                ),
            ],
          ),
          SB.h20,
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              PlainButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(S.current.Cancel),
              ),
              SB.w10,
              ShadowButton(
                onPressed: () =>
                    widget.onConfirm(_recurring && widget.canRecurring),
                child: Text(S.current.Add),
              ),
            ],
          ),
          SB.h20,
        ],
      ),
    );
  }
}

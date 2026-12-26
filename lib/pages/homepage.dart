import 'package:hiemal/widgets/common/app_refresh_indicator.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:hiemal/api/auth/auth.dart';
import 'package:hiemal/api/malapi.dart';
import 'package:hiemal/constant.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/pages/home/newswidget.dart';
import 'package:hiemal/pages/search/all_genre_widget.dart';
import 'package:hiemal/pages/search/allrankingwidget.dart';
import 'package:hiemal/screens/generalsearchscreen.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/user/hompagepref.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/util/homepageutils.dart';
import 'package:hiemal/util/responsive_helper.dart';
import 'package:hiemal/widgets/forum/forumtopicwidget.dart';
import 'package:hiemal/widgets/hiemal/fade_strip.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal/widgets/hiemal/section_header.dart';
import 'package:hiemal/widgets/homeappbar.dart';
import 'package:hiemal/widgets/loading/skeleton.dart';
import 'package:hiemal/widgets/user/contentlistwidget.dart';
import 'package:hiemal_commons/commons.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    Key? key,
  }) : super(key: key);

  @override
  _HomePageState createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  // Chips strip content height: 6 top pad + 40 row + 7 bottom pad.
  static const double _chipsHeight = 53;
  static const double _tail = HiemalFadeStrip.profileTail;
  static const double _bottomHeight = _chipsHeight + _tail;

  ScrollController scrollController = new ScrollController();
  ScrollController bodyHeaderController = new ScrollController();
  var topHeaders = <String, dynamic>{};
  late String refKey;
  Widget? _cachedAppBar;
  bool? _cachedAppBarScrolled;
  bool? _cachedAppBarTablet;

  @override
  void initState() {
    super.initState();
    setRefKey();
    checkIfMalUnderMaintenance();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      initLangs();
      setState(() {});
      user.addListener(_userListener);
    });
  }

  void _userListener() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    user.removeListener(_userListener);
    scrollController.dispose();
    bodyHeaderController.dispose();
    super.dispose();
  }

  void setRefKey() {
    refKey = MalAuth.codeChallenge(12);
  }

  void _invalidateAppBar() {
    _cachedAppBar = null;
  }

  void checkIfMalUnderMaintenance() async {
    final isUnderMaintenance = await MalApi.isUnderMaintenance();
    if (isUnderMaintenance) {
      showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
                title: Text(S.current.Mal_Under_Maintenance),
                content: Text(S.current.Mal_Under_Maintenance_Desc),
                actions: [
                  CupertinoDialogAction(
                    child: Text(S.current.Ok),
                    onPressed: () {
                      Navigator.pop(context);
                    },
                  )
                ],
              ));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Theme, locale and screen-size changes rebuild the app bar content; a
    // plain scroll only flips its `scrolled` flag, which is cached below.
    _invalidateAppBar();
  }

  initLangs() {
    topHeaders = {
      S.of(context).Categories: AllRankingWidget(
        category: 'anime',
        fullScreen: true,
      ),
      S.of(context).Genres: _showGenresModal,
      S.of(context).top_anime: GeneralSearchScreen(
        searchQuery: "#all",
        autoFocus: false,
        showBackButton: true,
      ),
      S.of(context).top_mange: GeneralSearchScreen(
        searchQuery: "#all@manga",
        autoFocus: false,
        showBackButton: true,
      ),
      S.of(context).top_airing: GeneralSearchScreen(
        searchQuery: "#airing",
        autoFocus: false,
        showBackButton: true,
      ),
      S.of(context).popular_anime: GeneralSearchScreen(
        searchQuery: "#bypopularity",
        autoFocus: false,
        showBackButton: true,
      ),
      S.of(context).popular_manga: GeneralSearchScreen(
        searchQuery: "#bypopularity@manga",
        autoFocus: false,
        showBackButton: true,
      )
    };
    _invalidateAppBar();
  }

  // Modal, not the persistent ScaffoldState.showBottomSheet: a persistent
  // sheet stays tappable-through (bottom nav still switches tabs under it)
  // and its close button's Navigator.pop popped the home route instead.
  _showGenresModal() => showModalBottomSheet<void>(
      context: context,
      builder: (_) => Material(
            child: SizedBox(
              height: 260.0,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(S.of(context).Genres),
                        IconButton(
                          icon: Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        )
                      ],
                    ),
                  ),
                  AllGenreWidget(
                    category: 'anime',
                  ),
                ],
              ),
            ),
          ));

  @override
  Widget build(BuildContext context) {
    // Use isExpandedOrLarger for consistency with homescreen navigation
    final isTablet = ResponsiveHelper.isExpandedOrLarger(context);

    return Padding(
      padding: EdgeInsets.only(left: 0, right: 0, top: 0),
      child: DefaultTabController(
        length: topHeaders.length,
        // One viewport (discovery pattern): the pinned bar's bottom
        // gradient lives in the SliverAppBar itself and fades over
        // content scrolling under it here, so no Stack overlay
        // positioned by computed tops can lag/slit during a fling.
        child: SnowflakeRefreshIndicator(
          edgeOffset: kToolbarHeight + _bottomHeight,
          onRefresh: () async {
            setRefKey();
            if (mounted) setState(() {});
          },
          child: CustomScrollView(
            controller: scrollController,
            slivers: [
              _buildAppBar(isTablet),
              ...newSlivers(isTablet),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> newSlivers(bool isTablet) {
    if (isTablet) {
      return [
        SliverPadding(
          padding: ResponsiveHelper.getContentPadding(context),
          sliver: contentSliverBuilder(),
        ),
        SliverToBoxAdapter(child: SB.h80)
      ];
    }
    return [contentSliverBuilder(), SliverToBoxAdapter(child: SB.h80)];
  }

  Widget _buildAppBar(bool isTablet) {
    return SliverLayoutBuilder(
      builder: (p0, c) {
        final scrolled = c.scrollOffset > 0;
        if (_cachedAppBar != null &&
            _cachedAppBarScrolled == scrolled &&
            _cachedAppBarTablet == isTablet) {
          return _cachedAppBar!;
        }
        _cachedAppBarScrolled = scrolled;
        _cachedAppBarTablet = isTablet;
        _cachedAppBar = SliverAppBar(
          automaticallyImplyLeading: false,
          // Static pinned (no floating): pinned+floating+bottom collapses
          // the toolbar to 0 while scrolling, which moved the bar's bottom
          // edge mid-content.
          pinned: true,
          title: isTablet
              ? SB.z
              : Padding(
                  padding: EdgeInsets.only(bottom: 5.0),
                  child: AppBarHome(
                    onUiChange: () {
                      if (mounted) setState(() {});
                    },
                  ),
                ),
          actions: <Widget>[SB.z],
          titleSpacing: 0.0,
          // Transparent bar background: the frost backdrop below owns the
          // solid top block edge-to-edge (status inset through logo/icons
          // and the chips strip), ending exactly where the bottom strip's
          // gradient tail begins fading over scrolling content in this
          // same viewport (discovery pattern), so no overlay is needed.
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          shadowColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          flexibleSpace: FlexibleSpaceBar(
            background: Stack(children: [
              HiemalTitleRowBackdrop(
                height: MediaQuery.paddingOf(context).top +
                    kToolbarHeight +
                    _chipsHeight,
              ),
            ]),
          ),
          toolbarHeight: kToolbarHeight,
          // A primary app bar includes the top safe inset in its pinned height.
          primary: true,
          bottom: _buildTopHeader(scrolled, isTablet),
        );
        return _cachedAppBar!;
      },
    );
  }

  PreferredSize _buildTopHeader(bool scrolled, bool isTablet) {
    return PreferredSize(
      preferredSize: Size(double.infinity, _bottomHeight),
      child: HiemalFadeStrip.pinnedBar(
        tail: _tail,
        // Pinned bar: frost solid full-width behind the chips (no L/R
        // edge fade ghosting the first/last chip); the vertical tail
        // below the chips fades over content in this same viewport.
        child: Container(
          padding: EdgeInsets.only(
            bottom: 7,
            top: 6.0,
            left: isTablet ? ResponsiveHelper.getHorizontalPadding(context) : 0,
            right:
                isTablet ? ResponsiveHelper.getHorizontalPadding(context) : 0,
          ),
          child: SizedBox(
            height: 40,
            child: Center(
              child: ListView(
                shrinkWrap: true,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                    horizontal: HiemalShape.padScreen - 4),
                children: topHeaders.keys
                    .map((key) => Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: _TopHeaderChip(
                            label: key,
                            active: scrolled,
                            onTap: () {
                              var value = topHeaders[key]!;
                              if (value is Widget) {
                                gotoPage(context: context, newPage: value);
                              } else if (value is Function) {
                                value();
                              }
                            },
                          ),
                        ))
                    .toList(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget contentSliverBuilder() {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (_, index) => ContentHomeWidget(
          refKey: refKey,
          apiPref: user.pref.hpApiPrefList.elementAt(index),
        ),
        childCount: user.pref.hpApiPrefList.length,
      ),
    );
  }
}

class ContentHomeWidget extends StatefulWidget {
  final HomePageApiPref apiPref;
  final String refKey;
  ContentHomeWidget({required this.apiPref, required this.refKey});
  @override
  _ContentHomeWidgetState createState() => _ContentHomeWidgetState();
}

class _ContentHomeWidgetState extends State<ContentHomeWidget>
    with AutomaticKeepAliveClientMixin {
  dynamic content;
  bool _failed = false;
  late HomePageApiPref apiPref;

  @override
  void initState() {
    super.initState();
    apiPref = widget.apiPref;
    getData();
  }

  @override
  void didUpdateWidget(covariant ContentHomeWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final forceUpdate = !oldWidget.refKey.equals(widget.refKey);
    if (widget.apiPref != apiPref && mounted) {
      // A different section is a true first load; the old row no longer applies.
      setState(() {
        content = null;
        _failed = false;
        apiPref = widget.apiPref;
      });
      getData();
    } else if (forceUpdate && mounted) {
      // Refresh keeps the row on screen until the new data arrives.
      apiPref = widget.apiPref;
      getData(true);
    }
  }

  void getData([bool forceUpdate = false]) async {
    try {
      final result = await HomePageUtils().getFuture(apiPref, forceUpdate);
      if (!mounted) return;
      if (_hasNoData(result)) {
        // A failed refresh keeps whatever is already on screen.
        if (content == null) setState(() => _failed = true);
      } else {
        setState(() {
          content = result;
          _failed = false;
        });
      }
    } catch (e) {
      logHiemal(e);
      if (mounted && content == null) setState(() => _failed = true);
    }
  }

  /// A failed request comes back as null or as a result without any data.
  bool _hasNoData(dynamic result) {
    if (result == null) return true;
    try {
      return result.data == null;
    } catch (_) {
      return false;
    }
  }

  void _retry() {
    setState(() {
      _failed = false;
      content = null;
    });
    getData(true);
  }

  Widget get _failedWidget {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(S.current.Error_Loading_Content, textAlign: TextAlign.center),
          TextButton(onPressed: _retry, child: Text(S.current.refresh)),
        ],
      ),
    );
  }

  @override
  // ignore: must_call_super
  Widget build(BuildContext context) {
    if (!apiPref.value.authOnly || user.status == AuthStatus.AUTHENTICATED) {
      // Below, not above: the bar on top already leaves room for the first one.
      return Padding(
        padding: const EdgeInsets.only(bottom: HiemalShape.gapSection),
        child: HiemalLoadSwap(
          loading: !_failed && content == null,
          skeleton: _loadingWidget,
          child: _failed ? _failedWidget : _doneWidget,
        ),
      );
    } else
      return SB.z;
  }

  Widget get _doneWidget {
    switch (apiPref.contentType) {
      case HomePageType.top_manga:
        return _columnWidget;
      case HomePageType.forum:
        return _forumTopics;
      case HomePageType.user_list:
        return _columnWidget;
      case HomePageType.news:
        return content is FeaturedResult ? _buildNewsWidget : _loadingWidget;
      default:
    }
    return _columnWidget;
  }

  Widget get _forumTopics {
    return Column(
      children: [
        HomePageTitleWidget(content, apiPref),
        ForumTopicsList(
          topics: content?.data,
          shimmerItemCount: 3,
          padding: EdgeInsets.zero,
          showMax: 6,
        )
      ],
    );
  }

  Widget get _buildNewsWidget {
    return Column(
      children: [
        HomePageTitleWidget(content, apiPref),
        if (content?.data == null || content.data.isEmpty)
          HomePageNewsWidget(List.generate(6, (index) => FeaturedBaseNode()))
        else
          HomePageNewsWidget(content?.data)
      ],
    );
  }

  Widget get _columnWidget {
    String category =
        apiPref.contentType == HomePageType.top_manga ? 'manga' : 'anime';
    if (apiPref.value.userCategory != null) {
      category = apiPref.value.userCategory!;
    }
    final tile = tileMap.tryAt(user.pref.homePageTileSize)!;
    var height = tile.containerHeight;

    return Column(children: [
      HomePageTitleWidget(content, apiPref),
      (content?.data != null && content.data.isNotEmpty)
          ? horizontalList(
              category: category,
              items: content.data,
            )
          : SkeletonShimmer(
              SizedBox(
                height: height,
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(
                      horizontal: HiemalShape.padScreen),
                  itemCount: 6,
                  scrollDirection: Axis.horizontal,
                  itemBuilder: (context, index) => _rowSkeleton(
                    posterHeight: tile.contentHeight,
                    posterWidth: tile.contentWidth,
                    itemWidth: height / 1.4,
                  ),
                ),
              ),
            ),
    ]);
  }

  /// Poster + two text lines, in the greys and radius of the real row.
  Widget _rowSkeleton({
    required double posterHeight,
    required double posterWidth,
    required double itemWidth,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: SizedBox(
        width: itemWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(
              height: posterHeight,
              width: posterWidth,
              radius: HiemalShape.radiusPoster,
            ),
            const SizedBox(height: 10),
            SkeletonBox(height: 12, width: posterWidth, radius: 6),
            const SizedBox(height: 6),
            SkeletonBox(height: 10, width: posterWidth * 0.6, radius: 5),
          ],
        ),
      ),
    );
  }

  Widget get _loadingWidget {
    switch (apiPref.contentType) {
      case HomePageType.forum:
        return _forumTopics;
      case HomePageType.news:
        return _buildNewsWidget;
      default:
    }
    return _columnWidget;
  }

  @override
  bool get wantKeepAlive => true;
}

class HomePageTitleWidget extends StatelessWidget {
  final content;
  final HomePageApiPref apiPref;
  const HomePageTitleWidget(this.content, this.apiPref, {Key? key})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    String _title = apiPref.value.title;
    _title = HomePageUtils().titleBuilder(apiPref, context, true);
    final hasData = content?.data != null && content.data.isNotEmpty;
    return SectionHeaderReveal(
      child: HiemalSectionHeader(
        title: _title,
        onTap: hasData
            ? () => gotoPage(
                context: context,
                newPage: HomePageUtils().viewAllBuilder(apiPref))
            : null,
      ),
    );
  }
}

/// Category pill. Outline at rest, raised once the header is pinned — the only
/// state this strip has ever had.
class _TopHeaderChip extends StatelessWidget {
  const _TopHeaderChip({
    required this.label,
    required this.active,
    this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = HiemalPalette.of(context);
    return HiemalPressable(
      borderRadius: HiemalShape.pill,
      onTap: onTap,
      child: AnimatedContainer(
        height: 40,
        duration: HiemalMotion.micro,
        curve: HiemalMotion.air,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: active ? palette.snowbank : palette.drift,
          borderRadius: HiemalShape.pill,
          border: Border.all(
            color: active ? palette.ice : palette.rimeStrong,
            width: active ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Geist',
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: active ? palette.glacier : palette.flurry,
          ),
        ),
      ),
    );
  }
}

/// Reveals a section header once, the first time it enters the viewport:
/// fade + 12dp rise over 280ms on [HiemalMotion.enter]; reduced motion
/// fades only. Listens to the enclosing scroll position and drops the
/// listener after triggering, so scrolling back never replays it and
/// only this header rebuilds while it animates.
class SectionHeaderReveal extends StatefulWidget {
  const SectionHeaderReveal({super.key, required this.child});

  final Widget child;

  @override
  State<SectionHeaderReveal> createState() => _SectionHeaderRevealState();
}

class _SectionHeaderRevealState extends State<SectionHeaderReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: HiemalMotion.standard,
  );
  ScrollableState? _scrollable;
  ScrollPosition? _position;
  bool _triggered = false;
  bool _checkScheduled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attach();
    _scheduleCheck();
  }

  void _attach() {
    _scrollable = Scrollable.maybeOf(context);
    final position = _scrollable?.position;
    if (identical(position, _position)) return;
    _position?.removeListener(_scheduleCheck);
    _position = position;
    if (!_triggered) _position?.addListener(_scheduleCheck);
  }

  void _scheduleCheck() {
    if (_triggered || _checkScheduled || !mounted) return;
    _checkScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkScheduled = false;
      if (mounted && !_triggered && _isVisible()) _trigger();
    });
  }

  bool _isVisible() {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return false;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final scrollableBox = _scrollable?.context.findRenderObject() as RenderBox?;
    final viewport = (scrollableBox != null && scrollableBox.hasSize)
        ? scrollableBox.localToGlobal(Offset.zero) & scrollableBox.size
        : Offset.zero & MediaQuery.sizeOf(context);
    return rect.overlaps(viewport);
  }

  void _trigger() {
    _triggered = true;
    _position?.removeListener(_scheduleCheck);
    _position = null;
    _controller.forward();
  }

  @override
  void dispose() {
    _position?.removeListener(_scheduleCheck);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rise = HiemalMotion.reduceMotion(context) ? 0.0 : 12.0;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = HiemalMotion.enter.transform(_controller.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, rise * (1 - t)),
            child: child,
          ),
        );
      },
    );
  }
}

/// Pull-to-refresh with a snowflake instead of the stock spinner. While
/// pulling, rotation and fill track the drag displacement; once armed it
/// pulses, and while refreshing it spins. Sits [edgeOffset] below the top
/// edge — under the pinned app bar and its chips.
class SnowflakeRefreshIndicator extends StatefulWidget {
  const SnowflakeRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
    this.edgeOffset = kToolbarHeight + 53,
  });

  final Future<void> Function() onRefresh;
  final Widget child;
  final double edgeOffset;

  @override
  State<SnowflakeRefreshIndicator> createState() =>
      _SnowflakeRefreshIndicatorState();
}

class _SnowflakeRefreshIndicatorState extends State<SnowflakeRefreshIndicator>
    with TickerProviderStateMixin {
  final ValueNotifier<RefreshIndicatorStatus?> _status = ValueNotifier(null);
  final ValueNotifier<double> _pull = ValueNotifier(0);
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  bool _tracking = false;
  double _dragOffset = 0;

  void _onStatus(RefreshIndicatorStatus? status) {
    _status.value = status;
    switch (status) {
      case RefreshIndicatorStatus.armed:
        if (!HiemalMotion.reduceMotionGlobal) _anim.repeat();
      case RefreshIndicatorStatus.snap:
      case RefreshIndicatorStatus.refresh:
        _pull.value = 1;
        if (!HiemalMotion.reduceMotionGlobal && !_anim.isAnimating) {
          _anim.repeat();
        }
      case RefreshIndicatorStatus.drag:
        break;
      case RefreshIndicatorStatus.done:
      case RefreshIndicatorStatus.canceled:
      case null:
        _anim
          ..stop()
          ..value = 0;
        _pull.value = 0;
    }
  }

  void _updatePull(double viewportDimension) {
    if (viewportDimension > 0) {
      _pull.value = (_dragOffset / (viewportDimension * 0.25)).clamp(0.0, 1.0);
    }
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    final metrics = notification.metrics;
    final atTop = (metrics.axisDirection == AxisDirection.down ||
            metrics.axisDirection == AxisDirection.up) &&
        metrics.extentBefore == 0;
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null &&
        atTop) {
      _tracking = true;
      _dragOffset = 0;
    } else if (_tracking &&
        notification is ScrollUpdateNotification &&
        notification.dragDetails != null) {
      if (metrics.axisDirection == AxisDirection.down) {
        _dragOffset -= notification.scrollDelta!;
      } else if (metrics.axisDirection == AxisDirection.up) {
        _dragOffset += notification.scrollDelta!;
      }
      _updatePull(metrics.viewportDimension);
    } else if (_tracking && notification is OverscrollNotification) {
      if (metrics.axisDirection == AxisDirection.down) {
        _dragOffset -= notification.overscroll;
      } else if (metrics.axisDirection == AxisDirection.up) {
        _dragOffset += notification.overscroll;
      }
      _updatePull(metrics.viewportDimension);
    } else if (notification is ScrollEndNotification) {
      _tracking = false;
      final status = _status.value;
      if (status != RefreshIndicatorStatus.armed &&
          status != RefreshIndicatorStatus.snap &&
          status != RefreshIndicatorStatus.refresh) {
        _pull.value = 0;
      }
    }
    return false;
  }

  @override
  void dispose() {
    _anim.dispose();
    _status.dispose();
    _pull.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!AppRefreshIndicator.usesPullGesture) {
      // Desktop keeps its keyboard (F5) refresh path, untouched.
      return AppRefreshIndicator(
        onRefresh: widget.onRefresh,
        child: widget.child,
      );
    }
    final palette = HiemalPalette.of(context);
    return NotificationListener<ScrollNotification>(
      onNotification: _onScrollNotification,
      child: Stack(
        children: [
          RefreshIndicator.noSpinner(
            onRefresh: widget.onRefresh,
            onStatusChange: _onStatus,
            child: widget.child,
          ),
          Positioned(
            top: widget.edgeOffset,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Align(
                alignment: Alignment.topCenter,
                child: AnimatedBuilder(
                  animation: Listenable.merge([_status, _pull, _anim]),
                  builder: (context, _) {
                    final status = _status.value;
                    final pull = _pull.value;
                    final refreshing = status == RefreshIndicatorStatus.snap ||
                        status == RefreshIndicatorStatus.refresh;
                    final armed = status == RefreshIndicatorStatus.armed;
                    final reduce = HiemalMotion.reduceMotion(context);
                    final angle = reduce
                        ? 0.0
                        : refreshing
                            ? _anim.value * 2 * math.pi
                            : pull * math.pi;
                    final scale = armed
                        ? 1 + 0.12 * math.sin(_anim.value * 2 * math.pi)
                        : 0.75 + 0.25 * pull;
                    return Opacity(
                      opacity: refreshing ? 1 : pull.clamp(0.0, 1.0),
                      child: Transform.rotate(
                        angle: angle,
                        child: Transform.scale(
                          scale: scale,
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: palette.frost,
                              border: Border.all(color: palette.rimeStrong),
                            ),
                            child: Icon(
                              Icons.ac_unit,
                              size: 22,
                              color: Color.lerp(
                                  palette.flurry, palette.glacier, pull),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

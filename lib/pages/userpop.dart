import 'dart:async';
import 'dart:io';
import 'dart:math' show max, min;
import 'dart:ui' show lerpDouble;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:hiemal/widgets/user/signinpage.dart';
import 'package:hiemal/api/account_provider.dart';
import 'package:hiemal/api/auth/auth.dart';
import 'package:hiemal/api/maluser.dart';
import 'package:hiemal/constant.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/pages/settings/userprefsetting.dart';
import 'package:hiemal/pages/settings_page.dart';
import 'package:hiemal/pages/side_bar.dart';
import 'package:hiemal/pages/userpage.dart';
import 'package:hiemal/screens/local_profile_screen.dart';
import 'package:hiemal/screens/user_profile.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/util/local_profile_service.dart';
import 'package:hiemal/util/responsive_helper.dart';
import 'package:hiemal/util/streamutils.dart';
import 'package:hiemal/widgets/avatarwidget.dart';
import 'package:hiemal/widgets/customfuture.dart';
import 'package:hiemal/widgets/hiemal/fade_strip.dart';
import 'package:hiemal/widgets/hiemal/profile_switch_transition.dart';
import 'package:hiemal/widgets/shimmecolor.dart';
import 'package:hiemal/widgets/user/profile_ticker_gate.dart';
import 'package:hiemal_commons/commons.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:flutter/material.dart';

class UserPopSlideOpenPage extends StatefulWidget {
  final VoidCallback? onUiChange;
  final String? username;
  final bool isSelf;

  /// Known from wherever this was opened, for when the profile has none.
  final String? picture;
  const UserPopSlideOpenPage({
    super.key,
    this.onUiChange,
    this.username,
    required this.isSelf,
    this.picture,
  });

  @override
  State<UserPopSlideOpenPage> createState() => _UserPopSlideOpenPageState();
}

class _UserPopSlideOpenPageState extends State<UserPopSlideOpenPage>
    with TickerProviderStateMixin {
  StreamListener<bool> _imageListener = StreamListener(false);
  late String _bgImageRefKey;
  late PageController _pageController;
  late StreamListener<int> _pageListner;
  final ValueNotifier<int> _currentPage = ValueNotifier(0);
  String category = 'anime';
  List<UserProfileType> get _profileHeaders {
    final tabs = user.provider == AccountProvider.anilist
        ? profileHeaders.where((tab) => !tab.malOnly).toList()
        : profileHeaders;
    return [
      if (!isSelf) _userPageType(),
      ...tabs,
    ];
  }
  late bool isSelf;
  late Future<UserProf?> _userProfFuture;
  bool _profileFailed = false;
  bool _localPending = false;
  bool _scrolling = false;
  Future<void>? _localLoad;
  Timer? _profileTimer;
  late UserProf? userProfSync = null;
  final ScrollController _fullScreenScrollController = ScrollController();

  // Inner tab bodies attach their own positions to the shared controller,
  // so their drags never move the outer offset; collapse is driven from
  // their scroll notifications instead (see _customScrollView).
  final ValueNotifier<double> _collapseScroll = ValueNotifier<double>(0);

  // How far each tab was scrolled, so coming back to one opens or folds the
  // header to match it.
  final Map<int, double> _offsets = {};
  double _foldFrom = 0;
  double _foldTo = 0;
  late final AnimationController _fold = AnimationController(
      vsync: this, duration: HiemalMotion.standard)
    ..addListener(() => _collapseScroll.value = lerpDouble(
        _foldFrom, _foldTo, HiemalMotion.air.transform(_fold.value))!);

  void _foldFor(int tab) {
    _foldFrom = _collapseScroll.value;
    _foldTo = (_offsets[tab] ?? 0).clamp(0.0, _collapseDistance);
    if (HiemalMotion.reduceMotion(context)) {
      _collapseScroll.value = _foldTo;
    } else if (_foldFrom != _foldTo) {
      _fold.forward(from: 0);
    }
  }

  /// The header follows the list one to one while both agree. After a change
  /// of list they may not: then it only ever folds going down and only opens
  /// near the top, without jumping.
  void _follow(double pixels, double delta) {
    _fold.stop();
    final at = pixels.clamp(0.0, _collapseDistance);
    final before = (pixels - delta).clamp(0.0, _collapseDistance);
    final now = _collapseScroll.value;
    final double next;
    if ((now - before).abs() < 1.5) {
      // Whole pixels only: the header rebuilds for every change.
      if ((at - now).abs() < 1 && at > 0 && at < _collapseDistance) return;
      next = at;
    } else if (delta > 0) {
      next = max(now, min(at, now + delta));
    } else {
      next = now > at ? max(at, now + 3 * delta) : now;
    }
    _collapseScroll.value = next.clamp(0.0, _collapseDistance);
  }

  // Breathing pulse on the expanded header avatar only (mini stays static):
  // scale 1.0 <-> 1.03, 2.4s easeInOut, repeat-reverse. Transform only.
  late final AnimationController _avatarPulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  late final CurvedAnimation _pulseCurve =
      CurvedAnimation(parent: _avatarPulse, curve: Curves.easeInOut);
  late final Animation<double> _pulseScale =
      Tween<double>(begin: 1.0, end: 1.03).animate(_pulseCurve);

  String get _username {
    return widget.username ?? userProfSync?.name ?? '';
  }

  UserProfileType _userPageType() {
    return UserProfileType(
      S.current.List,
      Icons.list,
      (username, s, c, [identityInHeader]) => UserPage(
        username: username,
        initalPageIndex: 1,
        isSelf: s,
        category: category,
        controller: c,
      ),
      pinnedTop: true,
    );
  }

  @override
  void initState() {
    isSelf = widget.isSelf;
    // Cold start can miss LocalProfileService.load() in main (shared
    // try/catch there); this route is the shared local/MAL gate, so
    // (re)load from disk before falling through to the MAL path.
    if (widget.isSelf && !LocalProfileService.i.useLocal) {
      _localPending = true;
      _localLoad = LocalProfileService.i.load().whenComplete(() {
        _localPending = false;
        if (mounted) setState(() {});
      });
    }
    _startProfileFuture();
    _bgImageRefKey = MalAuth.codeChallenge(10);
    _pageController = PageController(initialPage: 0);
    _pageListner = StreamListener(0);
    super.initState();
    _collapseScroll.addListener(_syncAvatarPulse);
  }

  // The pulse ticker must not run when its avatar is not on screen: an
  // always-ticking repeat() schedules a frame forever (collapsed header,
  // sheet covered by a pushed route), which is the sheet's main jank
  // source. Collapse distance or TickerMode changes re-sync it.
  void _syncAvatarPulse() {
    if (!mounted) return;
    final expandedVisible = _collapseScroll.value < _collapseDistance * 0.4;
    if (HiemalMotion.reduceMotion(context) ||
        _scrolling ||
        !TickerMode.valuesOf(context).enabled ||
        !expandedVisible) {
      if (_avatarPulse.isAnimating) _avatarPulse.stop();
    } else if (!_avatarPulse.isAnimating) {
      _avatarPulse.repeat(reverse: true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAvatarPulse();
  }

  @override
  void dispose() {
    _profileTimer?.cancel();
    _fold.dispose();
    _fullScreenScrollController.dispose();
    _pageController.dispose();
    _pageListner.dispose();
    _currentPage.dispose();
    _collapseScroll.removeListener(_syncAvatarPulse);
    _collapseScroll.dispose();
    _pulseCurve.dispose();
    _avatarPulse.dispose();
    super.dispose();
  }

  void _startProfileFuture() {
    _profileFailed = false;
    _userProfFuture =
        _withProfileTimeout(_getUserProfileFuture()).then((value) {
      userProfSync = value;
      if (mounted) setState(() {});
      return value;
    }).onError((e, _) {
      _profileFailed = true;
      if (mounted) setState(() {});
      return null;
    });
  }

  // Cancellable timeout: Future.timeout's timer cannot be cancelled on
  // dispose, and a pending timer outliving the widget is a leak.
  Future<UserProf?> _withProfileTimeout(Future<UserProf?> future) {
    final completer = Completer<UserProf?>();
    _profileTimer?.cancel();
    _profileTimer = Timer(const Duration(seconds: 30), () {
      if (!completer.isCompleted) {
        completer.completeError(TimeoutException('profile load timed out'));
      }
    });
    future.then((value) {
      _profileTimer?.cancel();
      if (!completer.isCompleted) completer.complete(value);
    }, onError: (Object e, StackTrace st) {
      _profileTimer?.cancel();
      if (!completer.isCompleted) completer.completeError(e, st);
    });
    return completer.future;
  }

  Future<UserProf?> _getUserProfileFuture() async {
    if (widget.isSelf) {
      await _localLoad;
      if (LocalProfileService.i.useLocal) {
        return null;
      }
    }
    if (widget.isSelf) {
      return UserProfService.i.userProf;
    } else {
      return MalUser.getUserInfo(username: _username, fromCache: true);
    }
  }

  void _onSignInChange() {
    if (!mounted) return;
    if (user.status == AuthStatus.AUTHENTICATED) _startProfileFuture();
    setState(() {});
  }

  Future<String?> _getProfileImageUrlFuture(int? id) async {
    if (id == null) {
      return Future.value(null);
    } else {
      return UserProfService.i.getProfileBGDownloadUrl(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isSelf && LocalProfileService.i.useLocal) {
      return const LocalProfileScreen();
    }
    if (_localPending && !_profileFailed) {
      return Scaffold(body: loadingBelowText());
    }
    if (widget.isSelf && user.status != AuthStatus.AUTHENTICATED) {
      return Scaffold(body: SigninWidget(update: _onSignInChange));
    }
    return Scaffold(
        // The home shell paints a chosen picture behind its tabs.
        backgroundColor: widget.isSelf && user.pref.bgPath != null
            ? Colors.transparent
            : null,
        body: _customScrollView(_fullScreenScrollController));
  }

  // Collapsing header geometry: 176dp banner/flexible area + the pinned
  // 50dp tab strip = 226dp expanded; the toolbar collapses to a 64dp bar
  // (small avatar + name) above the always-pinned tabs (114dp painted;
  // the 20dp profileTail fade overlays the body below it, not the bar).
  static const double _collapsedBarHeight = 64;
  static const double _bannerHeight = _collapsedBarHeight + _collapseDistance;
  static const double _fadeDistance = 72;
  static const double _pillFadeDistance = 56;
  static const double _collapseDistance = profileCollapseDistance;

  static double _collapseT(double scroll) =>
      (scroll / _fadeDistance).clamp(0.0, 1.0);

  Widget _customScrollView(ScrollController scrollController) {
    final body = _body(scrollController);
    final tabs = _headerWidget();
    final tabsHeight = tabs.preferredSize.height;
    // Depth>=1 updates come from the tab bodies' own scrollables (they
    // share this controller but keep separate positions, and the outer
    // view has no scroll extent thanks to SliverFillRemaining), so the
    // collapse is driven by shrinking expandedHeight from their offset.
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        // Swiping between tabs scrolls too, but not the page.
        if (notification.metrics.axis != Axis.vertical) return false;
        if (notification is ScrollStartNotification) {
          _scrolling = true;
          _syncAvatarPulse();
        } else if (notification is ScrollEndNotification) {
          _scrolling = false;
          _syncAvatarPulse();
        }
        if (notification.depth >= 1) {
          if (notification is ScrollUpdateNotification) {
            _offsets[_currentPage.value] = notification.metrics.pixels;
            _follow(
                notification.metrics.pixels, notification.scrollDelta ?? 0);
          } else if (notification is OverscrollNotification &&
              notification.overscroll < 0) {
            // Pulling a list that is already at its top opens the header.
            _follow(0, notification.overscroll);
          }
        }
        return false;
      },
      child: Stack(
        children: [
          CustomScrollView(
            controller: scrollController,
            slivers: [
              SliverLayoutBuilder(
                builder: (context, constraints) {
                  return ValueListenableBuilder<double>(
                    valueListenable: _collapseScroll,
                    builder: (context, innerScroll, _) {
                      final outerScroll =
                          constraints.scrollOffset.clamp(0.0, double.infinity);
                      final scroll = max(outerScroll, innerScroll);
                      final shrink = scroll.clamp(0.0, _collapseDistance);
                      final topExtra = MediaQuery.viewPaddingOf(context).top;
                      final bannerHeight = _bannerHeight + topExtra - shrink;
                      final palette = HiemalPalette.of(context);
                      return SliverAppBar(
                        automaticallyImplyLeading: false,
                        primary: false,
                        pinned: true,
                        // One continuous frozen surface: the banner covers the
                        // expanded hero, while the pinned title row and tab
                        // strip stay opaque as content scrolls beneath them.
                        // The below-bar fade still dissolves content under the
                        // bar's lower edge.
                        backgroundColor: palette.frost,
                        foregroundColor: palette.glacier,
                        surfaceTintColor: Colors.transparent,
                        elevation: 0,
                        scrolledUnderElevation: 0,
                        shadowColor: Colors.transparent,
                        toolbarHeight: _collapsedBarHeight + topExtra,
                        expandedHeight: bannerHeight + tabsHeight,
                        flexibleSpace: FlexibleSpaceBar(
                          collapseMode: CollapseMode.parallax,
                          expandedTitleScale: 1.0,
                          titlePadding: EdgeInsets.only(
                            // Folded, the name makes room for the arrow. It
                            // is invisible while it moves over.
                            left: !isSelf && scroll >= _collapseDistance * .5
                                ? 60
                                : 20,
                            bottom: tabsHeight + 12 + 2 * _collapseT(scroll),
                          ),
                          title: _headerTitle(scroll),
                          background: _buildHeader(
                              scroll, bannerHeight, bannerHeight + tabsHeight),
                        ),
                        bottom: tabs,
                      );
                    },
                  );
                },
              ),
              SliverFillRemaining(
                hasScrollBody: true,
                // The tabs keep the size they have under a folded header and
                // start beneath the open one. Were they to grow and move up
                // while it folds, content would run at twice the finger's
                // speed, and lay out again on every frame.
                child: LayoutBuilder(builder: (context, constraints) {
                  final height = constraints.maxHeight +
                      _collapseDistance -
                      _collapseScroll.value.clamp(0.0, _collapseDistance);
                  return OverflowBox(
                    alignment: Alignment.bottomCenter,
                    minHeight: height,
                    maxHeight: height,
                    child: body,
                  );
                }),
              )
            ],
          ),
          // Body is a separate viewport (SliverFillRemaining PageView) that
          // clips at the pinned bottom, so the strip's in-bar tail never
          // overlays scrolled cards; repeat the fade over the body top,
          // tracking the collapsing app-bar height.
          ListenableBuilder(
            listenable: Listenable.merge([_collapseScroll, scrollController]),
            builder: (context, _) {
              final topExtraNow = MediaQuery.viewPaddingOf(context).top;
              // offset asserts a single attached position, but the inner
              // tab bodies share this controller too; read the outer
              // (first-attached) position's pixels instead.
              final outerNow = !scrollController.hasClients
                  ? 0.0
                  : scrollController.positions.length == 1
                      ? scrollController.offset
                      : scrollController.positions.first.pixels;
              final scrollNow = max(outerNow, _collapseScroll.value);
              final shrinkNow = scrollNow.clamp(0.0, _collapseDistance);
              return HiemalBelowBarFade(
                  top: _bannerHeight + topExtraNow - shrinkNow + tabsHeight,
                  height: HiemalFadeStrip.profileTail);
            },
          ),
          // Stays put while the header folds, so there is always a way back.
          if (!isSelf)
            PositionedDirectional(
              top: MediaQuery.viewPaddingOf(context).top + 8,
              start: 8,
              child: BackButton(
                key: const ValueKey('userpop-back'),
                color: HiemalPalette.of(context).glacier,
              ),
            ),
        ],
      ),
    );
  }

  String _headerMeta(UserProf? prof) {
    final joined = DateTime.tryParse(prof?.joinedAt ?? '');
    return [
      if (prof?.id != null) 'USR ${prof!.id}',
      if (joined != null)
        MaterialLocalizations.of(context).formatShortDate(joined),
    ].join(' · ');
  }

  // The single name/morph title: one Text whose size is driven by the
  // collapse distance, so the name is never duplicated at any offset.
  // Opacities are sequenced so the expanded cluster (large avatar + name
  // + meta) is fully gone by 40% collapse and the mini avatar + name fade
  // in only after 50% — never both visible.
  // Geometry is locked, not just sequenced: the mini row is always
  // [32dp avatar, fixed 12dp gap, name], so the name's x never moves left
  // of avatar-right + 12 at any offset. The avatar+gap slot enters the
  // row only once the mini phase starts, while the name's opacity is
  // still 0, so the slot's appearance never translates a visible name
  // across the avatar — the name fades/scales in place at its final x.
  // The expanded avatar sits in the Stack above the name (never under
  // it), its bottom 2dp clear of the name's top.
  Widget _headerTitle(double scroll) {
    final palette = HiemalPalette.of(context);
    final prof = userProfSync;
    final name = prof?.name ?? _username;
    final meta = _headerMeta(prof);
    final morphT = (scroll / _collapseDistance).clamp(0.0, 1.0);
    final expandedFade =
        1 - (scroll / (_collapseDistance * 0.4)).clamp(0.0, 1.0);
    final miniT =
        ((scroll - _collapseDistance * 0.5) / (_collapseDistance * 0.5))
            .clamp(0.0, 1.0);
    final seqFade = scroll < _collapseDistance * 0.5 ? expandedFade : miniT;
    final reduce = HiemalMotion.reduceMotion(context);
    final pic = prof?.picture ?? widget.picture;
    // CachedNetworkImage widget (not a DecorationImage provider): the
    // provider form decoded at full resolution, had no placeholder or
    // error fallback, and silently showed a blank circle on any load
    // failure. Initials are the fallback when there is truly no picture.
    Widget avatarCircle(double size, Key key) {
      final initial = name.isEmpty
          ? '?'
          : String.fromCharCode(name.runes.first).toUpperCase();
      final fallback = Center(
          child: Text(initial,
              style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: size * 0.42,
                  fontWeight: FontWeight.w700,
                  color: palette.glacier)));
      return Container(
        key: key,
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: palette.snowbank,
        ),
        foregroundDecoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: palette.ice, width: 1.5),
        ),
        child: (pic == null || pic.isEmpty)
            ? fallback
            : ClipOval(
                child: CachedNetworkImage(
                  imageUrl: pic,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  memCacheWidth: 160,
                  placeholder: (_, __) => fallback,
                  errorWidget: (_, __, ___) => fallback,
                ),
              ),
      );
    }

    final miniAvatar =
        avatarCircle(32, const ValueKey('userpop-collapsed-avatar'));
    final expandedAvatar =
        avatarCircle(40, const ValueKey('userpop-expanded-avatar'));
    return TweenAnimationBuilder<double>(
      tween: _headerTextTween,
      duration: reduce ? Duration.zero : HiemalMotion.large,
      curve: Curves.easeOutCubic,
      builder: (context, entryT, child) => Opacity(
        opacity: entryT.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, reduce ? 0 : 16 * (1 - entryT)),
          child: Transform.scale(
            scale: reduce ? 1 : 0.98 + 0.02 * entryT,
            child: child,
          ),
        ),
      ),
      // Stack (not a Column child) so the expanded avatar paints above the
      // name without growing the title box — the flexible-space title has
      // only ~84dp above the tabs before it overflows.
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                // Locked slot: full 32dp avatar + fixed 12dp gap, present
                // only in the mini phase (name still invisible at entry).
                if (miniT > 0) ...[
                  Opacity(opacity: miniT, child: miniAvatar),
                  const SizedBox(width: 12),
                ],
                Flexible(
                  child: Opacity(
                    opacity: seqFade,
                    child: Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 24 - 8 * morphT,
                          height: 1.1,
                          fontWeight: FontWeight.w700,
                          color: palette.glacier,
                        )),
                  ),
                ),
              ]),
              SizedBox(height: 4 * expandedFade),
              SizedBox(
                height: 20 * expandedFade,
                child: Opacity(
                  opacity: expandedFade,
                  child: Text(meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: palette.flurry,
                      )),
                ),
              ),
            ],
          ),
          // Expanded avatar above the name: the sheet's one visible avatar
          // while expanded (the banner behind stays a dimmed backdrop).
          // Breathing pulse wraps only this avatar; the crossfade above
          // and the static mini avatar are untouched.
          if (expandedFade > 0)
            Positioned(
              top: -48,
              left: 0,
              child: IgnorePointer(
                child: Opacity(
                  opacity: expandedFade,
                  child: AnimatedBuilder(
                    animation: _avatarPulse,
                    // Cached child behind a RepaintBoundary: pulse frames
                    // only re-transform this tiny subtree's cached layer.
                    child: RepaintBoundary(child: expandedAvatar),
                    builder: (context, child) => Transform.scale(
                      scale: _pulseScale.value,
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  PreferredSizeWidget _headerWidget() {
    return profileHeaderWidget(
      pageController: _pageController,
      pageListner: _pageListner,
      profileHeaders: _profileHeaders,
    );
  }

  Widget _body(ScrollController scrollController) {
    if (_profileFailed) {
      return FutureError(onRetry: () {
        if (mounted) {
          setState(() {
            _startProfileFuture();
          });
        }
      });
    }
    if (_username.isEmpty) return loadingBelowText();
    return PageView.builder(
      onPageChanged: (value) {
        _currentPage.value = value;
        _pageListner.update(value);
        _foldFor(value);
      },
      controller: _pageController,
      itemCount: _profileHeaders.length,
      // identityInHeader: _headerTitle is the single identity, so the
      // stats tab must not render its ProfileIdentity card again.
      itemBuilder: (context, index) {
        final tab = _profileHeaders[index];
        final page = tab.widget(_username, isSelf, scrollController, true);
        return ProfileTickerGate(
          currentPage: _currentPage,
          page: index,
          child: !tab.pinnedTop
              ? page
              : ValueListenableBuilder<double>(
                  valueListenable: _collapseScroll,
                  child: page,
                  builder: (context, scroll, child) => Padding(
                    padding: EdgeInsets.only(
                        top: _collapseDistance -
                            scroll.clamp(0.0, _collapseDistance)),
                    child: child,
                  ),
                ),
        );
      },
    );
  }

  Widget _buildHeader(double scroll, double bannerHeight, double totalHeight) {
    return StateFullFutureWidget<UserProf?>(
      done: (snapshot) {
        final userProf = snapshot.data;
        return StateFullFutureWidget<String?>(
          refKey: _bgImageRefKey,
          future: () => _getProfileImageUrlFuture(userProf?.id),
          loadingChild: _buildHeaderWithImage(
              userProf, null, scroll, bannerHeight, totalHeight),
          done: (snapshot) => _buildHeaderWithImage(
              userProf, snapshot.data, scroll, bannerHeight, totalHeight),
        );
      },
      loadingChild:
          _headerBackground(bannerHeight, totalHeight, _buildHeaderShimmer()),
      future: () => _userProfFuture,
    );
  }

  // Flexible-space background: banner region at the top, transparent over
  // the pinned tab strip below it.
  Widget _headerBackground(
      double bannerHeight, double totalHeight, Widget child) {
    return SizedBox(
      height: totalHeight,
      width: double.infinity,
      child: Stack(children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: bannerHeight,
          child: child,
        ),
      ]),
    );
  }

  // Same tween instance every build, so a header rebuild (bg future
  // landing) never restarts the one-shot text entrance.
  static final Tween<double> _headerTextTween = Tween<double>(begin: 0, end: 1);

  Widget _buildHeaderWithImage(UserProf? userProf, String? imageData,
      double scroll, double bannerHeight, double totalHeight) {
    final palette = HiemalPalette.of(context);
    // UserProf has no large-picture field: banner is the MAL picture,
    // falling back to the uploaded background when there is no picture.
    // Name/meta live in the morphing title (see _headerTitle); this
    // background only carries the banner and the top pills, both fading
    // out over the first 72px of scroll (pills by 56px).
    final pic = userProf?.picture ?? widget.picture;
    final bannerUrl = (pic != null && pic.isNotEmpty) ? pic : imageData;
    final bannerOpacity = (1 - _collapseT(scroll)) * .55;
    final pillOpacity = (1 - (scroll / _pillFadeDistance).clamp(0.0, 1.0));
    return _headerBackground(
      bannerHeight,
      totalHeight,
      Stack(
        children: [
          Positioned.fill(child: ColoredBox(color: palette.frost)),
          if (bannerUrl != null && bannerUrl.isNotEmpty)
            Positioned.fill(
              child: Opacity(
                opacity: bannerOpacity,
                child: CachedNetworkImage(
                  imageUrl: bannerUrl,
                  fit: BoxFit.cover,
                  memCacheWidth: 800,
                  placeholder: (context, url) => SB.z,
                  errorWidget: (context, url, error) => SB.z,
                ),
              ),
            ),
          // Dimmed backdrop fading to frost (the one allowed gradient).
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    palette.frost.withValues(alpha: .35),
                    palette.frost.withValues(alpha: .6),
                    palette.frost,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Opacity(
              opacity: pillOpacity,
              child: IgnorePointer(
                ignoring: pillOpacity <= 0.01,
                child: _dragPill(imageData, userProf),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderShimmer() {
    return Column(
      children: [
        SB.h80,
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: ShimmerColor(Row(
              children: [
                Container(
                  height: 35,
                  width: 35,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle, color: Colors.white),
                ),
                SB.w20,
                Text(S.current.Loading_Profile),
              ],
            ))),
        SB.h10,
        Divider(
          thickness: 1.0,
          color: Theme.of(context).cardColor,
        ),
      ],
    );
  }

  // 36dp visual pill inside a 2dp vertical padding wrapper, so the tap
  // target stays >=40dp while the rendered pill stays 36dp tall.
  Widget _headerPill({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    final palette = HiemalPalette.of(context);
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Container(
            key: key,
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: palette.drift.withValues(alpha: .9),
              border: Border.all(color: palette.rime),
              borderRadius: HiemalShape.pill,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 16, color: palette.glacier),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: palette.glacier,
                      )),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _profileBgEditWidget(String? data) {
    if (user.status != AuthStatus.AUTHENTICATED) return SB.z;
    return StreamBuilder<bool>(
        initialData: _imageListener.initialData,
        stream: _imageListener.stream,
        builder: (context, sp) {
          final ongoingOperation = sp.data ?? false;
          if (ongoingOperation)
            return SizedBox(
              height: 36,
              width: 36,
              child: loadingCenterColored,
            );
          return _headerPill(
            key: const ValueKey('userpop-setbg-pill'),
            icon: data == null ? Icons.edit : Icons.close,
            label: data == null
                ? S.current.Set_Profile_BG
                : S.current.Remove_Profile_BG,
            onPressed: () {
              _imageListener.update(true);
              if (data == null)
                _onSetBG();
              else {
                _removeBG();
              }
            },
          );
        });
  }

  Widget _dragPill(String? data, UserProf? prof) {
    final isTablet = ResponsiveHelper.isTabletOrLarger(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(height: MediaQuery.viewPaddingOf(context).top + 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (!isSelf) const SizedBox(width: 48),
              if (isSelf && !isTablet)
                Flexible(
                  child: _headerPill(
                    key: const ValueKey('userpop-settings-pill'),
                    icon: Icons.settings,
                    label: S.current.Settings,
                    onPressed: () {
                      gotoPage(
                          context: context,
                          newPage: SettingsPage(
                            onUiChange: () {
                              if (widget.onUiChange != null)
                                widget.onUiChange!();
                            },
                          ));
                    },
                  ),
                ),
              if (isSelf) Flexible(child: _profileBgEditWidget(data)),
              if (!isSelf && prof != null && prof.id != null)
                Flexible(child: _reportUserWidget(prof)),
              if (isSelf && user.hasBothAccounts && user.showAccountSwitch)
                Flexible(
                  child: _headerPill(
                    key: const ValueKey('userpop-switch-pill'),
                    icon: Icons.swap_horiz_rounded,
                    label: 'Switch',
                    onPressed: _switchAccount,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _switchAccount() async {
    final target = user.provider == AccountProvider.mal
        ? AccountProvider.anilist
        : AccountProvider.mal;
    await switchProfileWithWipe(context, target);
  }

  void _removeBG() async {
    if (!(await showConfirmationDialog(
        context: context, alertTitle: S.current.Remove_the_Bg))) {
      _imageListener.update(false);
      return;
    }
    if (await _onRemoveBg()) {
      _bgImageRefKey = MalAuth.codeChallenge(10);
      showToast(S.current.Profile_bg_removed);
    } else {
      showToast(S.current.Error_removing_image);
    }
    if (mounted) setState(() {});
    _imageListener.update(false);
  }

  void _onSetBG() {
    setNewBg(
      (path) async {
        if (await _uploadFile(path)) {
          _bgImageRefKey = MalAuth.codeChallenge(10);
          showToast(S.current.Profile_bg_set);
        } else {
          showToast(S.current.Error_uploading_image);
        }
        if (mounted) setState(() {});
        _imageListener.update(false);
      },
      limitInBytes: 1024 * 1024 * 2.0,
      onError: () => _imageListener.update(false),
    );
  }

  Future<bool> _onRemoveBg() async {
    try {
      final userProf = await UserProfService.i.userProf;
      if (userProf == null) return false;
      final id = userProf.id;
      if (id == null) return false;
      await UserProfService.i.removeImage(id);
      return true;
    } catch (e) {
      logHiemal(e);
    }

    return false;
  }

  Future<bool> _uploadFile(String path) async {
    try {
      final userProf = await UserProfService.i.userProf;
      if (userProf == null) return false;
      final id = userProf.id;
      final name = userProf.name;
      if (id == null || name == null) return false;
      final bgFile = File(path);
      var uri = Uri.file(path);
      final map = {'jpeg': 'jpg', 'jpg': 'jpg', 'png': 'png', 'gif': 'gif'};
      final extension =
          map[uri.pathSegments.last.split(".").last.toLowerCase()];
      if (extension == null) {
        showToast(S.current.Invalid_extension);
        return false;
      }
      final bytes = await bgFile.readAsBytes();
      await UserProfService.i.saveImage(id, bytes, extension);
      return true;
    } catch (e) {
      logHiemal(e);
    }

    return false;
  }

  Widget _reportUserWidget(UserProf prof) {
    return _headerPill(
      key: const ValueKey('userpop-report-pill'),
      icon: Icons.report,
      label: S.current.Report_User,
      onPressed: () => _reportUser(prof),
    );
  }

  void _reportUser(UserProf prof) {
    reportWithConfirmation(
      type: ReportType.profile,
      context: context,
      content: Row(children: [
        AvatarWidget(
          url: prof.picture,
          height: 40,
          width: 40,
        ),
        SB.w10,
        title(prof.name)
      ]),
      queryParams: {'id': prof.id},
    );
  }
}

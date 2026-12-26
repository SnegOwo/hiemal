import 'package:hiemal/widgets/common/max_content_width.dart';
import 'package:hiemal/util/image_decode.dart';
import 'dart:async' as async;
import 'dart:io';
import 'package:hiemal/api/hiemalapi.dart';
import 'package:hiemal/constant.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/notifservice.dart';

import 'package:hiemal/pages/explorepage.dart';
import 'package:hiemal/pages/forumpage.dart';
import 'package:hiemal/pages/homepage.dart';
import 'package:hiemal/pages/settings_page.dart';
import 'package:hiemal/pages/side_bar.dart';
import 'package:hiemal/pages/userpage.dart';
import 'package:hiemal/pages/userpop.dart';
import 'package:hiemal/screens/contentdetailedscreen.dart';
import 'package:hiemal/screens/generalsearchscreen.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/util/local_profile_service.dart';
import 'package:hiemal/util/potato_mode.dart';
import 'package:hiemal/util/responsive_helper.dart';
import 'package:hiemal/util/linux_desktop_helper.dart';
import 'package:hiemal/widgets/background.dart';
import 'package:hiemal/util/scroll_to_top.dart';
import 'package:hiemal/widgets/bottomnavbar.dart';
import 'package:hiemal/widgets/hiemal/frost_dialog.dart';
import 'package:hiemal/widgets/home_tab_stack.dart';
import 'package:hiemal/widgets/home/anime_calendar.dart';
import 'package:hiemal/widgets/home/bookmarks_widget.dart';
import 'package:hiemal/widgets/hiemal/hanabi.dart';
import 'package:hiemal/widgets/home/feature_first.dart';
import 'package:hiemal/widgets/rail_profile_icon.dart';
import 'package:hiemal/widgets/will_pop_widget.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../main.dart';

/// Tracks the root navigator stack (registered in main.dart) so tab
/// switches can dismiss modal sheets/dialogs floating above the tab
/// scaffold without ever popping a pushed page — the public Navigator
/// API exposes no current-route getter.
class ModalRouteTracker extends NavigatorObserver {
  final List<Route<dynamic>> _stack = [];

  /// Number of modal routes (bottom sheets, dialogs, popups) on top of
  /// the stack — the only routes a tab switch may dismiss.
  int get trailingModalCount {
    var count = 0;
    for (var i = _stack.length - 1; i >= 0 && _stack[i] is PopupRoute; i--) {
      count++;
    }
    return count;
  }

  @visibleForTesting
  void reset() => _stack.clear();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _stack.add(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _stack.remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _stack.remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute != null) _stack.remove(oldRoute);
    if (newRoute != null) _stack.add(newRoute);
  }
}

final modalRouteTracker = ModalRouteTracker();

class OpacityAnima extends AnimatedWidget {
  OpacityAnima({key, animation, this.child})
      : super(
          key: key,
          listenable: animation,
        );

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    Animation<double> animation = listenable as Animation<double>;
    return Opacity(
      opacity: animation.value,
      child: child,
    );
  }
}

class HomeScreen extends StatefulWidget {
  /// The tab somebody is on, to come back to when the app is built anew.
  static int tab = 0;

  final int? pageIndex;
  final Node? notifNode;
  final Uri? uri;
  final Widget? loadWidget;

  const HomeScreen(
      {Key? key, this.pageIndex, this.notifNode, this.uri, this.loadWidget})
      : super(key: key);

  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    HomeScreen.tab = pageIndex;
  }

  int pageIndex = 0;
  int _tabDirection = 0;
  final backImagePages = [homeIndex];

  Map<int, Widget> homeWidgets = {};
  final Set<int> _warmPages = {};
  final _tabStackKey = GlobalKey();
  async.StreamSubscription? _traySubscription;
  bool _startUpApplied = false;

  @override
  void initState() {
    super.initState();
    pageIndex = 0;

    // Initialize with phone widgets by default
    // Will be updated in didChangeDependencies based on actual screen size
    homeWidgets = _getPhoneWidgets();

    // Widget pageIndex takes precedence; the startup page preference is
    // applied in didChangeDependencies, once the screen size is known.
    if (widget.pageIndex != null) {
      pageIndex = widget.pageIndex!;
    }
    _warmPages.add(pageIndex);
    HomeScreen.tab = pageIndex;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      var whatsNew = false;
      await setupScheduledNotifications();
      HiemalApi.i.scheduleForMalIds.then((value) => logHiemal('loaded'));
      if (widget.uri != null) {
        Navigator.pushNamed(context, widget.uri!.path);
      } else if (widget.notifNode?.id == -1) {
        // Digest notification tap: open the watching list.
        final expanded = ResponsiveHelper.getScreenSize(context).index >=
            ScreenSize.expanded.index;
        _selectTab(expanded ? profileIndex : phoneProfileIndex);
      } else if (widget.notifNode != null) {
        gotoPage(
          context: context,
          newPage: ContentDetailedScreen(
            category: "anime",
            id: widget.notifNode!.id,
            node: widget.notifNode,
          ),
        );
      } else if (widget.loadWidget != null) {
        gotoPage(context: context, newPage: widget.loadWidget!);
      } else {
        whatsNew = await shouldShowWhatsNew();
        if (!mounted) return;
        if (whatsNew) {
          showFrostDialog(
            context: context,
            label: S.current.New_features,
            builder: (_) => const FeatureShowCase(),
          );
        }
      }

      if (Platform.isLinux) {
        _traySubscription =
            LinuxDesktopHelper.onNavigationEvent.listen((event) {
          int targetIndex = homeIndex;
          switch (event) {
            case LinuxTrayEvent.search:
              targetIndex = searchIndex;
              break;
            case LinuxTrayEvent.userList:
              targetIndex = userIndex;
              break;
            case LinuxTrayEvent.calendar:
              targetIndex = calendarIndex;
              break;
            case LinuxTrayEvent.home:
              targetIndex = homeIndex;
              break;
          }
          _onSelected(targetIndex);
        });
      }
      if (!whatsNew &&
          widget.uri == null &&
          widget.notifNode == null &&
          widget.loadWidget == null) {
        maybeCelebrateNewYear(context);
        maybeSuggestPotato(context);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    // Now MediaQuery is available, determine the correct widget map
    final screenSize = ResponsiveHelper.getScreenSize(context);
    final useNavigationRail = screenSize.index >= ScreenSize.expanded.index;

    final newWidgets =
        useNavigationRail ? _getTabletWidgets() : _getPhoneWidgets();

    // Only update if the widget map has changed
    if (homeWidgets.length != newWidgets.length) {
      setState(() {
        homeWidgets = newWidgets;
        _warmPages.clear();
        _warmPages.add(pageIndex);
      });
    }

    // Apply the startup page preference once, now that the screen size is
    // known. Applying it on every dependency change would reset the current
    // tab (e.g. when the keyboard opens).
    if (!_startUpApplied) {
      _startUpApplied = true;
      if (widget.pageIndex == null) {
        final startUpPage = useNavigationRail
            ? user.pref.startUpPageTablet.clamp(0, newWidgets.length - 1)
            : user.pref.startUpPageMobile.clamp(0, phoneProfileIndex);
        if (startUpPage != pageIndex) {
          _tabDirection =
              startUpPage > pageIndex ? 1 : (startUpPage < pageIndex ? -1 : 0);
          setState(() {
            pageIndex = startUpPage;
            _warmPages.add(startUpPage);
          });
        }
      }
    }
  }

  // Warm pages are mounted bare once in HomeTabStack. It owns the switch
  // layers, so there is no second full-page tree during a transition.
  Map<int, Widget> _getPhoneWidgets() {
    return {
      homeIndex: HomePage(),
      forumIndex: ForumPage(),
      userIndex: UserPage(),
      exploreIndex: ExplorePage(),
      phoneProfileIndex: UserPopSlideOpenPage(
          isSelf: true),
    };
  }

  Map<int, Widget> _getTabletWidgets() {
    return {
      homeIndex: HomePage(),
      socialIndex: ForumPage(),
      userIndex: UserPage(),
      exploreIndex: ExplorePage(),
      searchIndex: GeneralSearchScreen(
          autoFocus: false, showBackButton: false, onClose: _onSearchClose),
      profileIndex: UserPopSlideOpenPage(
          isSelf: true),
      bookmarksIndex: BookMarksWidget(showCloseButton: false),
      calendarIndex: AnimeCalendarWidget(showCloseButton: false),
      settingsIndex: SettingsPage(),
    };
  }

  void _selectTab(int value) {
    if (value == pageIndex) {
      final stack = _tabStackKey.currentContext;
      if (stack != null) scrollToTop(stack);
      return;
    }
    // Sheets/dialogs live on the root navigator above this scaffold:
    // switching tabs underneath strands them (and their barrier) over
    // the new tab. Dismiss trailing modal routes only, never a page.
    var modals = modalRouteTracker.trailingModalCount;
    while (modals-- > 0) {
      Navigator.of(context).maybePop();
    }
    _tabDirection = value > pageIndex ? 1 : (value < pageIndex ? -1 : 0);
    if (mounted)
      setState(() {
        pageIndex = value;
        _warmPages.add(value);
      });
  }

  void _onSearchClose() {
    _selectTab(homeIndex);
  }

  @override
  void dispose() {
    _traySubscription?.cancel();
    super.dispose();
  }

  setupScheduledNotifications() async {
    // No permission ask on startup (contextual only, in settings);
    // the service itself handles MAL unauthenticated/local profiles.
    NotificationService().scheduledNotifcation();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = ResponsiveHelper.getScreenSize(context);
    final useNavigationRail = screenSize.index >= ScreenSize.expanded.index;

    final bodyContent = WillPopWidget(
      onWillPop: () async {
        return true;
      },
      child: Stack(
        children: [
          AnimatedOpacity(
            opacity: user.pref.bgPath != null ||
                    backImagePages.contains(pageIndex)
                ? 1
                : 0,
            duration: HiemalMotion.standard,
            child: Background(
              context: context,
              height: MediaQuery.of(context).size.height / 2,
              showLocalFile: user.pref.bgPath != null,
              url: user.pref.bgPath,
            ),
          ),
          MaxContentWidth(
            child: HomeTabStack(
              key: _tabStackKey,
              index: pageIndex,
              direction: _tabDirection,
              // Lazy first mount, then one live element per visited page.
              // Hidden pages are offstage with their tickers paused.
              children: {
                for (final entry in homeWidgets.entries)
                  if (_warmPages.contains(entry.key)) entry.key: entry.value,
              },
            ),
          ),
        ],
      ),
    );

    if (useNavigationRail) {
      final isShortScreen = MediaQuery.of(context).size.height < 700;
      return Scaffold(
        body: Row(
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints:
                        BoxConstraints(minHeight: constraints.maxHeight),
                    child: IntrinsicHeight(
                      child: NavigationRail(
                        selectedIndex: pageIndex,
                        onDestinationSelected: (value) => _onSelected(value),
                        labelType: isShortScreen
                            ? NavigationRailLabelType.none
                            : NavigationRailLabelType.all,
                        leading: Padding(
                          padding:
                              const EdgeInsets.only(bottom: 40.0, top: 10.0),
                          child: SizedBox(
                            height: 60,
                            width: 60,
                            child: CircleAvatar(
                              backgroundImage: appLogoImage,
                              radius: 48.0,
                            ),
                          ),
                        ), // Top spacing
                        trailing: Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 20.0),
                            ),
                          ),
                        ),
                        destinations: [
                          NavigationRailDestination(
                            icon: Icon(Icons.home_outlined),
                            selectedIcon: Icon(Icons.home),
                            label: Text(S.current.Home),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.people_outline),
                            selectedIcon: Icon(Icons.people),
                            label: Text(S.current.Social),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.list_outlined),
                            selectedIcon: Icon(Icons.list),
                            label: Text(S.current.List),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.explore_outlined),
                            selectedIcon: Icon(Icons.explore),
                            label: Text(S.current.Explore),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.search_outlined),
                            selectedIcon: Icon(Icons.search),
                            label: Text(S.current.Search),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.bookmarks_outlined),
                            selectedIcon: Icon(Icons.bookmarks),
                            label: Text(S.current.Bookmarks),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.calendar_today_outlined),
                            selectedIcon: Icon(Icons.calendar_today),
                            label: Text(S.current.Calendar),
                          ),
                          NavigationRailDestination(
                            label: Text(S.current.Profile),
                            icon: _userProfileWidget(),
                            selectedIcon: _userProfileWidget(isSelected: true),
                          ),
                          NavigationRailDestination(
                            icon: Icon(Icons.settings_outlined),
                            selectedIcon: Icon(Icons.settings),
                            label: Text(S.current.Settings),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            VerticalDivider(thickness: 1, width: 1),
            Expanded(child: bodyContent),
          ],
        ),
      );
    } else {
      // On phone, clamp pageIndex to valid phone navigation range (0-4)
      final phonePageIndex = pageIndex.clamp(0, phoneProfileIndex);
      return Scaffold(
        // extendBody: the body/background runs behind the transparent
        // pill; only the pill itself (border + shadow) is visible.
        extendBody: true,
        bottomNavigationBar: BottomNavBar(
          startIndex: phonePageIndex,
          onChanged: _selectTab,
        ),
        body: bodyContent,
      );
    }
  }

  void _onSelected(int value) {
    if (value == settingsIndex) {
      _selectTab(settingsIndex);
      return;
    }
    if (value == profileIndex &&
        user.status != AuthStatus.AUTHENTICATED &&
        !LocalProfileService.i.useLocal) {
      gotoPage(context: context, newPage: SettingsPage());
      return;
    }
    _selectTab(value);
  }

  Widget _userProfileWidget({bool isSelected = false}) {
    if (user.status != AuthStatus.AUTHENTICATED) {
      return Icon(isSelected ? Icons.settings : Icons.settings_outlined);
    }
    return RailProfileIcon(
      future: UserProfService.i.userProf,
      isSelected: isSelected,
      onTap: () => _onSelected(profileIndex),
    );
  }
}

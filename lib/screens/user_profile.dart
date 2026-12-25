
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/util/streamutils.dart';
import 'package:hiemal/widgets/hiemal/fade_strip.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal/widgets/hiemal/stagger.dart';
import 'package:hiemal/widgets/user/stats_screen.dart';
import 'package:hiemal/widgets/user/user_header.dart';
import 'package:flutter/material.dart';

/// `identityInHeader` is true when the caller (userpop) already renders
/// the banner identity above the tabs, so the stats tab drops its card.
typedef ProfileTabBuilder = Widget Function(
    String username, bool isSelf, ScrollController? controller,
    [bool? identityInHeader]);

/// How far the profile header folds away. Tabs under it leave this much room
/// at their top and scroll beneath it.
const profileCollapseDistance = 112.0;

double _topInset(bool? identityInHeader) =>
    identityInHeader == true ? profileCollapseDistance : 0;

final profileHeaders = [
  UserProfileType(
      S.current.Profile,
      Icons.stacked_bar_chart,
      (name, isSelf, c, [identityInHeader]) => UserStatsScreen(
            username: name,
            isSelf: isSelf,
            scrollController: c,
            showIdentity: identityInHeader != true,
            topInset: _topInset(identityInHeader),
          )),
  UserProfileType(
      S.current.Friends,
      Icons.people_alt,
      (name, _, c, [identityInHeader]) =>
          UserHeader().friendsWidget(name,
              scrollController: c, topInset: _topInset(identityInHeader)),
      malOnly: true),
  UserProfileType(
      S.current.Clubs,
      Icons.castle,
      (name, _, c, [identityInHeader]) =>
          UserHeader().clubsWidget(name,
              scrollController: c, topInset: _topInset(identityInHeader)),
      malOnly: true),
  UserProfileType(
      S.current.About,
      Icons.info,
      (name, _, c, [identityInHeader]) =>
          UserHeader()
              .aboutWidget(name, true, c, _topInset(identityInHeader)),
      malOnly: true),
  UserProfileType(
      S.current.Favorites,
      Icons.favorite,
      (name, _, c, [identityInHeader]) =>
          UserHeader().favoritesWidget(name,
              scrollController: c, topInset: _topInset(identityInHeader)),
      malOnly: true),
  UserProfileType(
      S.current.History,
      Icons.history,
      (name, _, c, [identityInHeader]) =>
          UserHistoryWidget(username: name, scrollController: c),
      malOnly: true,
      pinnedTop: true),
];

PreferredSize profileHeaderWidget({
  required PageController pageController,
  required StreamListener<int> pageListner,
  required List<UserProfileType> profileHeaders,
  ValueChanged<int>? onTabTap,
}) {
  // 50dp strip only: hosts overlay the profileTail fade over the body
  // below the bar (HiemalBelowBarFade), so an in-strip tail here would
  // double-count as a blank band under the tabs. The strip itself is opaque
  // frost edge-to-edge so scrolled content never shows through the tab row.
  return PreferredSize(
    preferredSize: const Size(double.infinity, 50.0),
    child: HiemalFadeStrip.pinnedBar(
      tail: 0,
      solidToBottom: true,
      child: SizedBox(
        height: 50.0,
        child: StreamBuilder<int?>(
            stream: pageListner.stream,
            builder: (context, snapshot) {
              final currentPage = (snapshot.data ?? 0)
                  .clamp(0, profileHeaders.length - 1)
                  .toInt();
              final palette = HiemalPalette.of(context);
              final reduce = HiemalMotion.reduceMotion(context);
              // Equal slots like the bottom nav: each tab's center is
              // exactly slot * (i + .5), the axis the pill slides along.
              // The fade below the strip comes from HiemalFadeStrip above
              // (plus the host's HiemalBelowBarFade over the body).
              return LayoutBuilder(builder: (context, constraints) {
                final single = profileHeaders.length == 1;
                // A lone tab (AniList shows only Profile) reads better as a
                // compact left-aligned tab than one centered across a full
                // row.
                final leftInset = single ? 20.0 : 0.0;
                final slot = single
                    ? 120.0
                    : constraints.maxWidth / profileHeaders.length;
                return Stack(children: [
                  Row(children: [
                    if (single) const SizedBox(width: 20),
                    for (var i = 0; i < profileHeaders.length; i++)
                      if (single)
                        SizedBox(
                            width: slot,
                            child: _profileTab(i, currentPage == i, palette,
                                profileHeaders, pageController, onTabTap))
                      else
                        Expanded(
                            child: _profileTab(i, currentPage == i, palette,
                                profileHeaders, pageController, onTabTap)),
                    if (single) const Spacer(),
                  ]),
                  AnimatedPositioned(
                    duration: reduce ? Duration.zero : HiemalMotion.standard,
                    curve: Curves.easeInOut,
                    left: leftInset + slot * (currentPage + .5) - 10,
                    bottom: 2,
                    child: Container(
                      width: 20,
                      height: 3,
                      decoration: BoxDecoration(
                        color: palette.glacier,
                        borderRadius: HiemalShape.pill,
                      ),
                    ),
                  ),
                ]);
              });
            }),
      ),
    ),
  );
}

Widget _profileTab(
    int i,
    bool active,
    HiemalPalette palette,
    List<UserProfileType> headers,
    PageController pageController,
    ValueChanged<int>? onTabTap) {
  final color = active ? palette.glacier : palette.flurry;
  return HiemalStagger(
      index: i,
      child: Semantics(
          selected: active,
          child: HiemalPressable(
            onTap: () {
              if (onTabTap != null) {
                onTabTap(i);
              } else if (HiemalMotion.reduceMotionGlobal) {
                pageController.jumpToPage(i);
              } else {
                pageController.animateToPage(
                  i,
                  duration: HiemalMotion.standard,
                  curve: const Cubic(0.22, 1, 0.36, 1),
                );
              }
            },
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Center(
                    child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(headers[i].icon, size: 18, color: color),
                    const SizedBox(width: 6),
                    Text(headers[i].title,
                        maxLines: 1,
                        style: TextStyle(
                            fontFamily: 'Geist',
                            fontSize: 15,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w500,
                            color: color)),
                  ]),
                ))),
          )));
}

class UserProfileType {
  final String title;
  final ProfileTabBuilder widget;
  final IconData icon;
  final bool isSelf;
  /// Mal-only tabs use endpoints AniList does not provide; they are hidden
  /// while an AniList account is active.
  final bool malOnly;

  /// The tab keeps a row pinned at its top, so its body has to follow the
  /// folding header instead of scrolling under it.
  final bool pinnedTop;
  UserProfileType(
    this.title,
    this.icon,
    this.widget, {
    this.isSelf = true,
    this.malOnly = false, this.pinnedTop = false,
  });
}

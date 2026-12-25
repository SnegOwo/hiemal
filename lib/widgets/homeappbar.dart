import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/pages/settings_page.dart';

import 'package:hiemal/user/user.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/util/image_decode.dart';
import 'package:hiemal/widgets/custombutton.dart';
import 'package:hiemal/widgets/hiemal/profile_switch_button.dart';
import 'package:hiemal/widgets/home/bookmarks_widget.dart';
import 'package:hiemal/widgets/home/anime_calendar.dart';
import 'package:hiemal_commons/commons.dart';
import 'package:flutter/material.dart';

import '../api/maluser.dart';
import '../constant.dart';
import '../main.dart';
import '../screens/generalsearchscreen.dart';

Future<UserProf> _userProfileFuture = MalUser.getUserInfo(
    fields: ["anime_statistics", "manga_statistics"], fromCache: true);

void _refreshFuture() {
  _userProfileFuture = MalUser.getUserInfo(
      fields: ["anime_statistics", "manga_statistics"], fromCache: true);
}

class AppBarHome extends StatefulWidget {
  final VoidCallback? onUiChange;
  final Widget? titleWidget;
  const AppBarHome({
    Key? key,
    this.onUiChange,
    this.titleWidget,
  }) : super(key: key);

  @override
  State<AppBarHome> createState() => _AppBarHomeState();
}

class _AppBarHomeState extends State<AppBarHome> {
  static const horizPadding = 20.0;
  static const iconSize = 20.0;
  UserProf? userProf;
  late final VoidCallback _userListener;

  @override
  void initState() {
    super.initState();
    if (user.status == AuthStatus.AUTHENTICATED) getUserProfile();
    _userListener = () {
      if (user.status == AuthStatus.AUTHENTICATED) {
        _refreshFuture();
        getUserProfile();
      }
    };
    user.addListener(_userListener);
  }

  @override
  void dispose() {
    user.removeListener(_userListener);
    super.dispose();
  }

  getUserProfile() async {
    try {
      userProf = await _userProfileFuture;
      if (mounted) setState(() {});
    } catch (e) {
      logHiemal(e);
    }
  }

  Widget _buildTopBar() {
    // The list page puts a wide switch here too. On most phones that only
    // fits when everything else gives up its spare room.
    final compact = widget.titleWidget != null &&
        MediaQuery.sizeOf(context).width < 480;
    return Padding(
      padding:
          EdgeInsets.symmetric(horizontal: compact ? 12.0 : horizPadding),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Row(children: [
              widget.titleWidget ??
                  SizedBox(
                    height: 35,
                    width: 35,
                    child: CircleAvatar(
                      backgroundImage: appLogoImage,
                      radius: 48.0,
                    ),
                  ),
              ProfileSwitchButton(compact: compact),
            ]),
          ),
          _appBarActions(compact),
        ],
      ),
    );
  }

  ToolTipButton _searchButton() {
    final palette = HiemalPalette.of(context);
    return ToolTipButton(
      message: S.current.Search_Bar_Text,
      padding: const EdgeInsets.symmetric(horizontal: 7.0),
      usePadding: true,
      onTap: () => gotoPage(context: context, newPage: GeneralSearchScreen()),
      child: Icon(Icons.search, size: iconSize, color: palette.flurry),
    );
  }

  Widget _appBarActions(bool compact) {
    final palette = HiemalPalette.of(context);
    return SizedBox(
      height: 48.0,
      child: Theme(
        data: Theme.of(context).copyWith(
          splashColor: palette.glacier.withValues(alpha: 0.12),
          highlightColor: Colors.transparent,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            PlainButton(
              onPressed: () {},
              padding: EdgeInsets.symmetric(horizontal: compact ? 0.0 : 5.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _searchButton(),
                  if (!compact) SB.w10,
                  _bookMarksButton(),
                  if (!compact) SB.w10,
                  _calendarButton(),
                  if (!compact) SB.w10,
                  _settingsIcon(compact)
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _settingsIcon(bool compact) {
    return ToolTipButton(
      message: S.current.Settings,
      padding: EdgeInsets.symmetric(
          horizontal: compact ? 7.0 : 14.0, vertical: 14.0),
      usePadding: true,
      onTap: () => gotoPage(context: context, newPage: SettingsPage()),
      child: Icon(Icons.settings_outlined,
          size: iconSize, color: HiemalPalette.of(context).flurry),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _buildTopBar();
  }

  Widget _calendarButton() {
    return ToolTipButton(
      message: S.current.AnimeCalendar,
      padding: const EdgeInsets.symmetric(horizontal: 7.0),
      usePadding: true,
      onTap: () => gotoPage(context: context, newPage: AnimeCalendarWidget()),
      child: Icon(Icons.calendar_today_outlined,
          size: iconSize, color: HiemalPalette.of(context).flurry),
    );
  }

  Widget _bookMarksButton() {
    return ToolTipButton(
      message: S.current.Bookmarks,
      usePadding: true,
      padding: const EdgeInsets.symmetric(horizontal: 7.0),
      onTap: () => gotoPage(context: context, newPage: BookMarksWidget()),
      child: Icon(Icons.bookmark_outline,
          size: iconSize, color: HiemalPalette.of(context).flurry),
    );
  }
}

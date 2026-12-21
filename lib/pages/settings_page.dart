import 'package:hiemal/cache/cachemanager.dart';
import 'package:hiemal/constant.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/pages/settings/about.dart';
import 'package:hiemal/pages/settings/accounts_sync.dart';
import 'package:hiemal/pages/settings/anime_manga_settings.dart';
import 'package:hiemal/pages/settings/backup_restore.dart';
import 'package:hiemal/pages/settings/cachesettings.dart';
import 'package:hiemal/pages/settings/customsettings.dart';
import 'package:hiemal/pages/settings/dubsettings.dart';
import 'package:hiemal/pages/settings/homepagesettings.dart';
import 'package:hiemal/pages/settings/langsettings.dart';
import 'package:hiemal/pages/settings/list_pref_settings.dart';
import 'package:hiemal/pages/settings/notifsettings.dart';
import 'package:hiemal/pages/settings/optiontile.dart';
import 'package:hiemal/pages/settings/performance_settings.dart';
import 'package:hiemal/pages/settings/settingheader.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/pages/settings/themesettings.dart';
import 'package:hiemal/pages/settings/userprefsetting.dart';
import 'package:hiemal/screens/intro/introscreen.dart';
import 'package:hiemal/widgets/common/adaptive_layout.dart';
import 'package:hiemal/widgets/hiemal/fade_strip.dart';
import 'package:hiemal/widgets/custombutton.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal/widgets/hiemal/stagger.dart';
import 'package:hiemal/widgets/hiemal/super_badge.dart';
import 'package:hiemal/widgets/hiemal/star_prompt.dart';
import 'package:hiemal/main.dart';
import 'dart:io';
import 'package:hiemal/user/user.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:line_icons/line_icons.dart';

class SettingsPage extends StatefulWidget {
  final VoidCallback? onUiChange;
  const SettingsPage({
    super.key,
    this.onUiChange,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

// Settings item model for tablet layout
class _SettingsItem {
  final String text;
  final String? desc;
  final IconData iconData;
  final Widget Function(BuildContext, VoidCallback?) contentBuilder;
  final bool authOnly;
  final bool replayOnboarding;

  const _SettingsItem({
    required this.text,
    this.desc,
    required this.iconData,
    required this.contentBuilder,
    this.authOnly = false,
    this.replayOnboarding = false,
  });
}

class _SettingsPageState extends State<SettingsPage> {
  // Default to Theme Settings (index 1, after Logout)
  int _selectedIndex = 1;
  double _leftPanelWidth = 350.0;
  static const double _minLeftPanelWidth = 280.0;
  static const double _maxLeftPanelWidth = 500.0;

  // Build list of settings items
  List<_SettingsItem> _getSettingsItems() {
    final p = HiemalPalette.of(context);
    final heading = TextStyle(fontFamily: 'Geist', fontSize: 22,
        fontWeight: FontWeight.w700, color: p.glacier);
    return [
      _SettingsItem(
        text: S.current.Logout,
        desc: S.current.Logout_desc,
        iconData: Icons.logout,
        authOnly: true,
        contentBuilder: (context, onUiChange) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.logout, size: 40, color: p.flurry),
              SB.h20,
              Text(S.current.Logout, style: heading),
              SB.h10,
              Text(S.current.Logout_desc),
              SB.h30,
              OutlinedButton(
                style: destructiveStyle(context),
                onPressed: () => launchLogOutConfirmation(context: context),
                child: Text(S.current.Logout),
              ),
            ],
          ),
        ),
      ),
      _SettingsItem(
        text: S.current.Theme_Settings,
        desc: S.current.Theme_setting_desc_v2,
        iconData: Icons.color_lens,
        contentBuilder: (context, onUiChange) => ThemeSettings(),
      ),
      _SettingsItem(
        text: 'Accounts & sync',
        desc: 'Connect MyAnimeList and AniList, switch profiles and sync lists.',
        iconData: Icons.swap_horiz_rounded,
        contentBuilder: (context, onUiChange) => const AccountsSyncPage(),
      ),
      _SettingsItem(
        text: 'Performance',
        desc: 'Potato mode for older or low-RAM phones.',
        iconData: Icons.speed_rounded,
        contentBuilder: (context, onUiChange) =>
            const PerformanceSettingsPage(),
      ),
      if (kDebugMode)
        _SettingsItem(
          text: "Cache Settings",
          desc: "Customize your cache settings.",
          iconData: Icons.cached,
          contentBuilder: (context, onUiChange) => CacheSettingsPage(),
        ),
      _SettingsItem(
        text: S.current.Notification_Settings,
        desc: S.current.Notification_setting_desc,
        iconData: Icons.notifications,
        contentBuilder: (context, onUiChange) => NotificationSettingsPage(),
      ),
      _SettingsItem(
        text: S.current.User_Preferences,
        desc: S.current.User_Preferences_desc,
        iconData: Icons.room_preferences,
        contentBuilder: (context, onUiChange) => SettingSliverScreen(
          titleString: S.current.User_Preferences,
          child: UserPrefSettings(onUiChange: onUiChange),
        ),
      ),
      _SettingsItem(
        text: S.current.List_preferences,
        desc: S.current.List_preferences_desc,
        iconData: Icons.list_alt,
        contentBuilder: (context, onUiChange) => ListPreferenceSettings(),
      ),
      _SettingsItem(
        text: S.current.Home_Page_Setting,
        desc: S.current.HomePageSettings_desc,
        iconData: Icons.home_work,
        contentBuilder: (context, onUiChange) =>
            HomePageSettings(onUiChange: onUiChange),
      ),
      _SettingsItem(
        text: S.current.Anime_Manga_settings,
        desc: S.current.Anime_Manga_settings_desc,
        iconData: LineIcons.columns,
        contentBuilder: (context, onUiChange) => AnimeMangaSettings(),
      ),
      _SettingsItem(
        text: S.current.Dub_Settings,
        desc: S.current.Dub_Settings_Desc,
        iconData: LineIcons.microphone,
        contentBuilder: (context, onUiChange) => DubSettingsPage(),
      ),
      _SettingsItem(
        text: S.current.Backup_And_Restore,
        desc: S.current.Backup_And_Restore_desc,
        iconData: Icons.settings_backup_restore,
        contentBuilder: (context, onUiChange) => BackUpAndRestorePage(),
      ),
      _SettingsItem(
        text: S.current.Replay_onboarding,
        iconData: LineIcons.play,
        replayOnboarding: true,
        contentBuilder: (context, onUiChange) => const SizedBox.shrink(),
      ),
      _SettingsItem(
        text: S.current.About,
        desc: S.current.About_desc,
        iconData: Icons.info,
        contentBuilder: (context, onUiChange) => AboutPage(),
      ),
      _SettingsItem(
        text: S.current.Language_settings,
        desc: S.current.Language_settings_desc_v2,
        iconData: Icons.language,
        contentBuilder: (context, onUiChange) => LanguageSettings(
          update: () {
            if (mounted) setState(() {});
          },
        ),
      ),
      if (Platform.isLinux || Platform.isWindows || Platform.isMacOS)
        _SettingsItem(
          text: "Clear App Storage",
          desc: "Clear all app data and settings.",
          iconData: Icons.delete_forever,
          contentBuilder: (context, onUiChange) => Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.delete_forever, size: 40, color: p.flurry),
                SB.h20,
                Text("Clear App Storage", style: heading),
                SB.h10,
                Text("Clear all app data and settings."),
                SB.h30,
                OutlinedButton(
                  style: destructiveStyle(context),
                  onPressed: () => _clearAppStorage(context),
                  child: Text("Clear Storage"),
                ),
              ],
            ),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return AdaptiveLayout(
      compactBuilder: (context) => _buildCompactLayout(),
      expandedBuilder: (context) => _buildTabletLayout(),
    );
  }

  // Compact layout - single column, navigate to new pages
  Widget _buildCompactLayout() {
    return Scaffold(
      body: SettingsViewport(
        child: CustomScrollView(slivers: [
          SettingsSliverHeader(title: S.current.Settings),
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList.list(children: _buildCompactSettingOptions(context)),
          ),
        ]),
      ),
    );
  }

  // Tablet layout - dual pane with left menu and right content
  Widget _buildTabletLayout() {
    final items = _getSettingsItems();
    // Filter out auth-only items if not authenticated
    final visibleItems = items.where((item) {
      if (item.authOnly && user.status != AuthStatus.AUTHENTICATED) {
        return false;
      }
      return true;
    }).toList();

    // Ensure selected index is valid
    final safeIndex = _selectedIndex.clamp(0, visibleItems.length - 1);

    return Scaffold(
      body: Row(
        children: [
          // Left panel - Settings menu
          SizedBox(
            width: _leftPanelWidth,
            child: SettingsViewport(
              child: CustomScrollView(
                slivers: [
                  SliverAppBar(
                    pinned: true,
                    floating: false,
                    automaticallyImplyLeading: true,
                    toolbarHeight: 72,
                    surfaceTintColor: Colors.transparent,
                    scrolledUnderElevation: 0,
                    elevation: 0,
                    title: Text(S.current.Settings,
                        style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            height: 1.0,
                            color: HiemalPalette.of(context).glacier)),
                    // Transparent: the frost backdrop in the flexible
                    // space spans the FULL pinned bar height (status
                    // inset + 72dp toolbar + fade tail), same as the
                    // compact SettingsSliverHeader, so the title row is
                    // on solid frost at any scroll offset and the band
                    // ends flush with the first menu sliver (no seam).
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    flexibleSpace: FlexibleSpaceBar(
                      background: Stack(children: [
                        HiemalTitleRowBackdrop(
                          height: MediaQuery.paddingOf(context).top +
                              72 +
                              HiemalFadeStrip.defaultTail,
                        ),
                      ]),
                    ),
                    bottom: HiemalFadeStrip.bottomFade(),
                  ),
                  SliverToBoxAdapter(child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: _versionCard(() => setState(() {
                      _selectedIndex = visibleItems.indexWhere((item) => item.iconData == Icons.info);
                    })),
                  )),
                  SliverList.builder(
                    itemCount: visibleItems.length,
                    itemBuilder: (context, index) {
                      final item = visibleItems[index];
                      final isSelected = index == safeIndex;
                      return _buildMenuTile(item, index, isSelected);
                    },
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: PlainButton(
                        onPressed: () => launchURLWithConfirmation(
                          'https://flutter.dev/',
                          context: context,
                        ),
                        child: title('${S.current.Made_With_Flutter} Flutter'),
                      ),
                    ),
                  ),
                  SB.lh80,
                ],
              ),
            ),
          ),
          // Resizable divider
          MouseRegion(
            cursor: SystemMouseCursors.resizeColumn,
            child: GestureDetector(
              onHorizontalDragUpdate: (details) {
                setState(() {
                  final newWidth = _leftPanelWidth + details.delta.dx;
                  _leftPanelWidth = newWidth.clamp(
                    _minLeftPanelWidth,
                    _maxLeftPanelWidth,
                  );
                });
              },
              child: Container(
                width: 8,
                color: Colors.transparent,
                child: Center(
                  child: Container(
                    width: 2,
                    height: 40,
                    decoration: BoxDecoration(
                      color: HiemalPalette.of(context).rimeStrong,
                      borderRadius: HiemalShape.pill,
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Right panel - Selected settings content
          Expanded(
            child: visibleItems[safeIndex].contentBuilder(
              context,
              widget.onUiChange,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuTile(_SettingsItem item, int index, bool isSelected) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: OptionTile(
        iconData: item.iconData,
        text: item.text,
        desc: item.desc,
        selected: isSelected,
        onPressed: () {
          if (item.replayOnboarding) {
            _replayOnboarding(context);
            return;
          }
          if (index >= 0) {
            setState(() {
              _selectedIndex = index;
            });
          }
        },
      ),
    );
  }

  // Compact layout settings options (navigate to new pages).
  // Bento: one wide feature tile (Theme), list-heavy rows full-width with
  // disc leading, compact pairs side-by-side. Same destinations throughout.
  List<Widget> _buildCompactSettingOptions(BuildContext context) {
    final rows = <Widget>[
      _versionCard(() => gotoPage(context: context, newPage: const AboutPage())),
      const SettingHeader('Account', inset: 4),
      OptionTile(
          text: 'Accounts & sync',
          iconData: Icons.swap_horiz_rounded,
          desc: 'Connect MyAnimeList and AniList, switch profiles and sync lists.',
          discLeading: true,
          onPressed: () =>
              gotoPage(context: context, newPage: const AccountsSyncPage())),
      const SettingHeader('Support', inset: 4),
      _supportTile(),
      const SettingHeader('Personalization', inset: 4),
      _featureTile(
        Icons.color_lens,
        S.current.Theme_Settings,
        S.current.Theme_setting_desc_v2,
        () => gotoPage(context: context, newPage: ThemeSettings()),
      ),
      _pairRow([
        _halfTile(Icons.language, S.current.Language_settings,
            () => _openLanguageSettings(context)),
        _halfTile(Icons.notifications, S.current.Notification_Settings,
            () => gotoPage(context: context, newPage: NotificationSettingsPage())),
      ]),
      OptionTile(
          text: S.current.User_Preferences,
          iconData: Icons.room_preferences,
          desc: S.current.User_Preferences_desc,
          onPressed: () => _openUserPreferences(context)),
      const SettingHeader('Library', inset: 4),
      OptionTile(
          text: S.current.List_preferences,
          iconData: Icons.list_alt,
          desc: S.current.List_preferences_desc,
          discLeading: true,
          onPressed: () =>
              gotoPage(context: context, newPage: ListPreferenceSettings())),
      OptionTile(
          text: S.current.Home_Page_Setting,
          iconData: Icons.home_work,
          desc: S.current.HomePageSettings_desc,
          discLeading: true,
          onPressed: () {
            gotoPage(
                context: context,
                newPage: HomePageSettings(
                  onUiChange: () {
                    if (widget.onUiChange != null) widget.onUiChange!();
                  },
                ));
          }),
      OptionTile(
          text: S.current.Anime_Manga_settings,
          iconData: LineIcons.columns,
          desc: S.current.Anime_Manga_settings_desc,
          discLeading: true,
          onPressed: () {
            gotoPage(context: context, newPage: AnimeMangaSettings());
          }),
      _pairRow([
        _halfTile(LineIcons.microphone, S.current.Dub_Settings,
            () => gotoPage(context: context, newPage: DubSettingsPage())),
        _halfTile(LineIcons.play, S.current.Replay_onboarding,
            () => _replayOnboarding(context)),
      ]),
      const SettingHeader('App & data', inset: 4),
      OptionTile(
          text: 'Performance',
          iconData: Icons.speed_rounded,
          desc: 'Potato mode for older or low-RAM phones.',
          discLeading: true,
          onPressed: () =>
              gotoPage(context: context, newPage: const PerformanceSettingsPage())),
      if (kDebugMode)
        OptionTile(
          text: 'Cache Settings',
          onPressed: () => gotoPage(context: context, newPage: CacheSettingsPage()),
        ),
      _pairRow([
        _halfTile(Icons.settings_backup_restore, S.current.Backup_And_Restore,
            () => gotoPage(context: context, newPage: BackUpAndRestorePage())),
        // Null (signed out) drops out below, leaving Backup full-width.
        if (user.status == AuthStatus.AUTHENTICATED)
          _halfTile(Icons.logout, S.current.Logout,
              () => launchLogOutConfirmation(context: context)),
      ]),
      if (Platform.isLinux || Platform.isWindows || Platform.isMacOS)
        _pairRow([
          _halfTile(Icons.delete_forever, "Clear App Storage",
              () => _clearAppStorage(context)),
        ]),
      PlainButton(
        onPressed: () =>
            launchURLWithConfirmation('https://flutter.dev/', context: context),
        child: title('${S.current.Made_With_Flutter} Flutter'),
      ),
      SB.h120,
    ];
    // One-shot entrance: fade+rise per row/header, capped inside
    // HiemalStagger (18ms steps, max 8), instant under reduce-motion.
    return rows.indexed
        .map((e) => HiemalStagger(index: e.$1, child: e.$2))
        .toList();
  }

  Future<void> _replayOnboarding(BuildContext context) async {
    // Only the intro-seen flag flips; profile/list/theme prefs stay as-is.
    user.pref.firstTime = true;
    await user.setMetadata();
    if (!context.mounted) return;
    gotoPage(context: context, newPage: IntroScreen());
  }

  void _clearAppStorage(BuildContext context) async {
    final result = await showConfirmationDialog(
      context: context,
      alertTitle: "Clear App Storage?",
      desc: "This will remove all data and settings. App will restart.",
    );
    if (result) {
      await CacheManager.instance.clearAppStorage();
      showToast("App Storage Cleared");
      RestartApp.restartApp(context);
    }
  }

  Widget _disc(IconData icon, double size) {
    final p = HiemalPalette.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.snowbank,
        shape: BoxShape.circle,
        border: Border.all(color: p.rime),
      ),
      child: Icon(icon, size: size * 0.48, color: p.flurry),
    );
  }

  /// Half-width compact tile for [_pairRow]; label wraps to 2 lines max so
  /// long names shrink gracefully instead of overflowing at 320dp.
  Widget _halfTile(IconData icon, String label, VoidCallback open) {
    final p = HiemalPalette.of(context);
    return Expanded(child: HiemalPressScale(child: SettingsCard(child: InkWell(
      onTap: open,
      child: Padding(padding: const EdgeInsets.all(14), child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _disc(icon, 38),
          const SizedBox(width: 10),
          Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Geist', fontSize: 15,
                  fontWeight: FontWeight.w700, color: p.glacier))),
        ],
      )),
    ))));
  }

  /// Side-by-side compact tiles, equal height, 10dp gap, 10dp below
  /// (matches OptionTile's bottom spacing so rows align).
  Widget _pairRow(List<Widget> tiles) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: IntrinsicHeight(child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            tiles[i],
          ],
        ],
      )),
    );
  }

  Widget _supportTile() {
    return OptionTile(
      text: 'Support Hiemal',
      iconData: Icons.star_rounded,
      desc: 'Star the repo or report a bug.',
      discLeading: true,
      onPressed: () => StarPrompt.showAndHandle(context),
    );
  }

  /// The wide feature tile: bigger disc, type and height than a plain row.
  Widget _featureTile(
      IconData icon, String label, String desc, VoidCallback open) {
    final p = HiemalPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: HiemalPressScale(child: SettingsCard(child: InkWell(onTap: open,
          child: Padding(padding: const EdgeInsets.all(18), child: Row(
        children: [
          _disc(icon, 48),
          const SizedBox(width: 14),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'Geist', fontSize: 19,
                      fontWeight: FontWeight.w700, color: p.glacier)),
              const SizedBox(height: 4),
              Text(desc, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'Geist', fontSize: 13,
                      fontWeight: FontWeight.w500, color: p.flurry)),
            ],
          )),
          Icon(Icons.chevron_right, size: 20, color: p.flurry),
        ],
      ))))),
    );
  }

  Widget _versionCard(VoidCallback open) {
    final p = HiemalPalette.of(context);
    return SettingsCard(child: HiemalPressScale(child: InkWell(onTap: open, child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const AppBadge(size: 36),
          const SizedBox(width: 10),
          Expanded(child: Text('${S.current.About} hiemal', style: TextStyle(
              fontFamily: 'Geist', color: p.flurry, fontWeight: FontWeight.w500))),
          Icon(Icons.arrow_forward_rounded, color: p.flurry),
        ]),
        const SizedBox(height: 14),
        const SuperBadge(size: 18),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(appVersion,
              style: TextStyle(
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.w700,
                  fontSize: 46,
                  height: 1.1,
                  letterSpacing: -1.8,
                  color: p.glacier)),
        ),
      ]),
    ))));
  }

  void _openLanguageSettings(BuildContext context) {
    gotoPage(
      context: context,
      newPage: LanguageSettings(
        update: () {
          if (mounted) setState(() {});
        },
      ),
    );
  }

  void _openUserPreferences(BuildContext context) {
    gotoPage(
        context: context,
        newPage: SettingSliverScreen(
          titleString: S.current.User_Preferences,
          child: UserPrefSettings(
            onUiChange: () {
              if (widget.onUiChange != null) widget.onUiChange!();
            },
          ),
        ));
  }
}

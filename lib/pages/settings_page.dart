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
import 'package:hiemal/screens/tier_list_screen.dart';
import 'package:hiemal/widgets/common/adaptive_layout.dart';
import 'package:hiemal/widgets/hiemal/fade_strip.dart';
import 'package:hiemal/widgets/custombutton.dart';
import 'package:hiemal/pages/settings/favourite_widget.dart';
import 'package:hiemal/widgets/hiemal/setting_tile.dart';
import 'package:hiemal/widgets/hiemal/stagger.dart';
import 'package:hiemal/widgets/hiemal/hanabi.dart';
import 'package:hiemal/widgets/hiemal/frost_pane.dart';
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
            // The title bar's fade already spaces the first card.
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList.list(children: _buildCompactSettingOptions(context)),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                  16, 20, 16, 20 + MediaQuery.viewPaddingOf(context).bottom),
              child: Center(
                child: TextButton(
                  onPressed: () => launchURLWithConfirmation(
                      'https://flutter.dev/',
                      context: context),
                  child: Text(
                    '${S.current.Made_With_Flutter} Flutter',
                    style: TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: HiemalPalette.of(context).flurry,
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

  // Compact layout settings options (navigate to new pages). A bento of
  // tall, wide and small tiles; each has a drawing that moves when touched.
  List<Widget> _buildCompactSettingOptions(BuildContext context) {
    void open(Widget page) => gotoPage(context: context, newPage: page);
    final rows = <Widget>[
      _versionCard(() => open(const AboutPage())),
      const SizedBox(height: 10),
      SettingTile(
        wide: true,
        art: SettingArt.link,
        label: 'Accounts & sync',
        desc: 'Connect MyAnimeList and AniList, switch profiles and sync lists.',
        onTap: () => open(const AccountsSyncPage()),
      ),
      const SettingHeader('Personalization', inset: 4),
      _tileRow([
        SettingTile(
          art: SettingArt.moon,
          artSize: 72,
          label: S.current.Theme_Settings,
          desc: S.current.Theme_setting_desc_v2,
          onTap: () => open(ThemeSettings()),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: SettingTile(
              art: SettingArt.globe,
              label: S.current.Language_settings,
              onTap: () => _openLanguageSettings(context),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: SettingTile(
              art: SettingArt.bell,
              label: S.current.Notification_Settings,
              onTap: () => open(NotificationSettingsPage()),
            ),
          ),
        ]),
      ]),
      SettingTile(
        wide: true,
        art: SettingArt.sliders,
        label: S.current.User_Preferences,
        desc: S.current.User_Preferences_desc,
        onTap: () => _openUserPreferences(context),
      ),
      if (Platform.isAndroid) ...[
        const SizedBox(height: 10),
        SettingTile(
          wide: true,
          art: SettingArt.layers,
          label: 'Your widget',
          desc: 'One show you love, on your home screen. You decide how it looks.',
          onTap: () => open(const FavouriteWidgetPage()),
        ),
      ],
      const SettingHeader('Library', inset: 4),
      _tileRow([
        SettingTile(
          art: SettingArt.rows,
          label: S.current.List_preferences,
          onTap: () => open(ListPreferenceSettings()),
        ),
        SettingTile(
          art: SettingArt.house,
          label: S.current.Home_Page_Setting,
          onTap: () =>
              open(HomePageSettings(onUiChange: () => widget.onUiChange?.call())),
        ),
      ]),
      _tileRow([
        SettingTile(
          art: SettingArt.tabs,
          label: S.current.Anime_Manga_settings,
          onTap: () => open(AnimeMangaSettings()),
        ),
        SettingTile(
          art: SettingArt.wave,
          label: S.current.Dub_Settings,
          onTap: () => open(DubSettingsPage()),
        ),
      ]),
      if (user.status == AuthStatus.AUTHENTICATED)
        SettingTile(
          wide: true,
          art: SettingArt.rows,
          label: 'Tier lists',
          desc: 'Rank what you have seen, and send it to your friends.',
          onTap: () => open(const TierListScreen()),
        ),
      const SettingHeader('App & data', inset: 4),
      SettingTile(
        wide: true,
        art: SettingArt.gauge,
        label: 'Performance',
        desc: 'Potato mode for older or low-RAM phones.',
        onTap: () => open(const PerformanceSettingsPage()),
      ),
      const SizedBox(height: 10),
      _tileRow([
        SettingTile(
          art: SettingArt.restore,
          label: S.current.Backup_And_Restore,
          onTap: () => open(BackUpAndRestorePage()),
        ),
        SettingTile(
          art: SettingArt.play,
          label: S.current.Replay_onboarding,
          onTap: () => _replayOnboarding(context),
        ),
      ]),
      SettingTile(
        wide: true,
        art: SettingArt.star,
        label: 'Support Hiemal',
        desc: 'Star the repo or report a bug.',
        onTap: () => StarPrompt.showAndHandle(context),
      ),
      if (user.status == AuthStatus.AUTHENTICATED) ...[
        const SizedBox(height: 10),
        SettingTile(
          wide: true,
          art: SettingArt.door,
          label: S.current.Logout,
          onTap: () => launchLogOutConfirmation(context: context),
        ),
      ],
      if (kDebugMode) ...[
        const SizedBox(height: 10),
        SettingTile(
          wide: true,
          art: SettingArt.layers,
          label: 'Cache Settings',
          onTap: () => open(CacheSettingsPage()),
        ),
      ],
      if (Platform.isLinux || Platform.isWindows || Platform.isMacOS) ...[
        const SizedBox(height: 10),
        SettingTile(
          wide: true,
          art: SettingArt.layers,
          label: 'Clear App Storage',
          onTap: () => _clearAppStorage(context),
        ),
      ],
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

  /// Side-by-side tiles of equal height, 10dp apart and 10dp above the next.
  Widget _tileRow(List<Widget> tiles) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, tile) in tiles.indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(child: tile),
              ],
            ],
          ),
        ),
      );

  /// The version under iced-over glass. A tap opens About, a wipe clears it.
  Widget _versionCard(VoidCallback open) {
    final p = HiemalPalette.of(context);
    return SettingsCard(
      child: InkWell(
        onTap: open,
        child: Stack(children: [
          HiemalFrostPane(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 76, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: HanabiBadge(size: 18),
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(appVersion,
                        style: TextStyle(
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                            fontSize: 52,
                            height: 1.1,
                            letterSpacing: -2,
                            color: p.glacier)),
                  ),
                ],
              ),
            ),
          ),
          // Above the ice, so the way into About is always readable.
          Positioned(
            left: 20,
            right: 20,
            top: 20,
            child: IgnorePointer(
              child: Row(children: [
                const AppBadge(size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('${S.current.About} hiemal',
                      style: TextStyle(
                          fontFamily: 'Geist',
                          color: p.glacier,
                          fontWeight: FontWeight.w600)),
                ),
                Icon(Icons.arrow_forward_rounded, color: p.glacier),
              ]),
            ),
          ),
        ]),
      ),
    );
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

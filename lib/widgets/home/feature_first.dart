import 'package:flutter/material.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/pages/settings/about.dart' show appVersion;
import 'package:hiemal/pages/settings/homepagesettings.dart';
import 'package:hiemal/pages/settings/userprefsetting.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/fade_blur.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal/widgets/hiemal/setting_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _seenKey = 'whats_new_seen';

bool get _hasQuickSetup {
  final first = user.pref.firstTimePref;
  return first.homePageSize || first.prefferedTitle || first.startUpPage;
}

/// Once after onboarding, and once after each update.
Future<bool> shouldShowWhatsNew() async {
  if (_hasQuickSetup) return true;
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString(_seenKey) != appVersion;
}

/// Rewrite these with each release.
const _news = [
  (
    SettingArt.calendar,
    'your week, on one line',
    'the calendar shows what airs next and when. tap a day and it glides there.'
  ),
  (
    SettingArt.sliders,
    'settings you can poke',
    'wipe the ice off the top card. hold a tile and see what it does.'
  ),
  (
    SettingArt.wave,
    'everything moves',
    'tabs swish, pages come into focus, and finishing a series gets a little '
        'something.'
  ),
  (
    SettingArt.download,
    'no more apk hunting',
    'hiemal updates itself now. say yes once, your lists stay put.'
  ),
];

/// What's new, one thing at a time, then the few choices worth making early.
class FeatureShowCase extends StatefulWidget {
  const FeatureShowCase({super.key});

  @override
  State<FeatureShowCase> createState() => _FeatureShowCaseState();
}

class _FeatureShowCaseState extends State<FeatureShowCase>
    with SingleTickerProviderStateMixin {
  // Decided once: answering a question must not make its page vanish.
  final bool _setup = _hasQuickSetup;
  int _page = 0;
  late final AnimationController _art = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    reverseDuration: const Duration(milliseconds: 760),
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed) _art.reverse();
    });

  int get _pages => _news.length + (_setup ? 1 : 0);
  bool get _last => _page == _pages - 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_page == 0 && _art.isDismissed) _play();
  }

  @override
  void dispose() {
    _art.dispose();
    super.dispose();
  }

  void _play() {
    if (!HiemalMotion.reduceMotion(context)) _art.forward(from: 0);
  }

  void _go(int page) {
    if (page < 0 || page >= _pages || page == _page) return;
    HiemalHaptics.select();
    setState(() => _page = page);
    _play();
  }

  Future<void> _remember() async {
    final first = user.pref.firstTimePref;
    first.homePageSize = false;
    first.prefferedTitle = false;
    first.startUpPage = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_seenKey, appVersion);
    await user.setIntance();
  }

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _remember();
      },
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Material(
                color: p.drift,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(HiemalShape.radiusSheet),
                  side: BorderSide(color: p.rime),
                ),
                clipBehavior: Clip.antiAlias,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragEnd: (details) {
                    final speed = details.primaryVelocity ?? 0;
                    if (speed.abs() > 120) _go(_page + (speed < 0 ? 1 : -1));
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
                        child: Row(children: [
                          Expanded(
                            child: Text('new in $appVersion',
                                style: _body(p).copyWith(fontSize: 14)),
                          ),
                          for (var i = 0; i < _pages; i++) _dot(i, p),
                        ]),
                      ),
                      AnimatedSize(
                        duration: HiemalMotion.reduceMotion(context)
                            ? const Duration(milliseconds: 1)
                            : HiemalMotion.standard,
                        curve: HiemalMotion.air,
                        alignment: Alignment.topCenter,
                        child: AnimatedSwitcher(
                          duration: HiemalMotion.standard,
                          transitionBuilder: HiemalFadeBlur.switcher,
                          layoutBuilder: (current, previous) => Stack(
                            alignment: Alignment.topCenter,
                            children: [
                              // The page leaving must not hold the old height.
                              for (final page in previous)
                                Positioned.fill(
                                  child: OverflowBox(
                                    alignment: Alignment.topCenter,
                                    maxHeight: double.infinity,
                                    child: page,
                                  ),
                                ),
                              if (current != null) current,
                            ],
                          ),
                          child: KeyedSubtree(
                            key: ValueKey(_page),
                            child: _page < _news.length
                                ? _newsPage(_news[_page], p)
                                : _setupPage(p),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        child: HiemalPressable(
                          onTap: () => _last
                              ? Navigator.of(context).pop()
                              : _go(_page + 1),
                          child: Container(
                            height: 52,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: p.glacier,
                              borderRadius: HiemalShape.pill,
                            ),
                            child: Text(
                              _last ? 'got it' : 'next',
                              style: TextStyle(
                                fontFamily: 'Geist',
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: p.frost,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _newsPage((SettingArt, String, String) news, HiemalPalette p) {
    final (art, title, text) = news;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: _play,
            child: SettingArtwork(art: art, size: 104, motion: _art),
          ),
          const SizedBox(height: 26),
          Text(
            title,
            style: TextStyle(
              fontFamily: 'Poppins',
              fontSize: 27,
              height: 1.1,
              letterSpacing: -.9,
              fontWeight: FontWeight.w700,
              color: p.glacier,
            ),
          ),
          const SizedBox(height: 8),
          Text(text, style: _body(p)),
        ],
      ),
    );
  }

  Widget _setupPage(HiemalPalette p) {
    final first = user.pref.firstTimePref;
    void refresh(_) => setState(() {});
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 14, 6, 8),
      child: Column(children: [
        if (first.homePageSize) homePageTileSizeOption(refresh),
        if (first.prefferedTitle) preferredTitleOptionTile(refresh),
        if (first.startUpPage) startUpPageFeature(refresh, isTablet: false),
      ]),
    );
  }

  Widget _dot(int index, HiemalPalette p) => AnimatedContainer(
        duration: HiemalMotion.standard,
        curve: HiemalMotion.air,
        margin: const EdgeInsets.only(left: 5),
        width: index == _page ? 18 : 6,
        height: 6,
        decoration: BoxDecoration(
          color: index == _page ? p.glacier : p.rimeStrong,
          borderRadius: HiemalShape.pill,
        ),
      );

  TextStyle _body(HiemalPalette p) => TextStyle(
        fontFamily: 'Geist',
        fontSize: 15,
        height: 1.4,
        fontWeight: FontWeight.w500,
        color: p.flurry,
      );
}
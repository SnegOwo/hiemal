import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hiemal/api/account_provider.dart';
import 'package:hiemal/api/anilist/anilist_user.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/screens/homescreen.dart';
import 'package:hiemal/screens/openscreen.dart';
import 'package:hiemal/pages/side_bar.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/poster_flock.dart';
import 'package:hiemal_commons/hiemal_commons.dart' show logHiemal;

bool _switching = false;

/// Goes to the other account. The page melts into the dark, one name rolls
/// over into the other, and the same tab comes back into focus: only once it
/// has something to show.
Future<void> switchProfile(
  BuildContext context,
  AccountProvider target,
) async {
  if (_switching) return;
  _switching = true;
  final overlay = Overlay.of(context, rootOverlay: true);
  final navigator = Navigator.of(context, rootNavigator: true);
  final notifNode = context.findAncestorWidgetOfExactType<MyApp>()?.notifNode;
  final tab = HomeScreen.tab;
  final key = GlobalKey<ProfileSwitchCurtainState>();
  final entry = OverlayEntry(
    builder: (_) => ProfileSwitchCurtain(
        key: key, from: _nameOf(user.provider), to: _nameOf(target)),
  );
  overlay.insert(entry);
  try {
    await WidgetsBinding.instance.endOfFrame;
    HiemalHaptics.change();
    final closed = key.currentState?.close();
    // Blurred by now: the other account can start loading behind it.
    await Future<void>.delayed(const Duration(milliseconds: 280));
    AniListUser.clearSelfProfileCache();
    await user.switchProvider(target);
    final profile = UserProfService.i.userProf;
    await closed;
    if (!navigator.mounted) return;
    final ready = Completer<void>();
    navigator.pushAndRemoveUntil(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => OpenScreen(
          notifNode: notifNode,
          pageIndex: tab,
          onReady: () {
            if (!ready.isCompleted) ready.complete();
          },
        ),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
      (_) => false,
    );
    // Long enough for most, but nobody is kept in the dark for a slow answer.
    await Future.wait([
      ready.future,
      if (tab == phoneProfileIndex) profile,
      Future<void>.delayed(const Duration(milliseconds: 250)),
    ])
        .timeout(const Duration(milliseconds: 1100))
        .then((_) {}, onError: logHiemal);
    await WidgetsBinding.instance.endOfFrame;
    await key.currentState?.open();
  } finally {
    if (entry.mounted) entry.remove();
    _switching = false;
  }
}

String _nameOf(AccountProvider provider) =>
    provider == AccountProvider.anilist ? 'AniList' : 'MyAnimeList';

class ProfileSwitchCurtain extends StatefulWidget {
  const ProfileSwitchCurtain({super.key, required this.from, required this.to});

  final String from;
  final String to;

  @override
  State<ProfileSwitchCurtain> createState() => ProfileSwitchCurtainState();
}

class ProfileSwitchCurtainState extends State<ProfileSwitchCurtain>
    with TickerProviderStateMixin {
  /// 0 is the page, 1 the dark.
  late final _dark = AnimationController(vsync: this);
  late final _roll = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 720));

  /// Turns by one arm at a time while it waits.
  late final _flake = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));

  Future<void> close() async {
    if (HiemalMotion.reduceMotion(context)) {
      _roll.value = 1;
      return _dark.animateTo(1, duration: HiemalMotion.reveal);
    }
    unawaited(_flake.repeat());
    await _dark.animateTo(.55, duration: const Duration(milliseconds: 260));
    if (!mounted) return;
    final roll = _roll.forward();
    await _dark.animateTo(1, duration: const Duration(milliseconds: 260));
    await roll;
  }

  Future<void> open() => _dark.animateBack(0,
      duration: HiemalMotion.reduceMotion(context)
          ? HiemalMotion.reveal
          : const Duration(milliseconds: 620));

  @override
  void dispose() {
    _dark.dispose();
    _roll.dispose();
    _flake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    final still = HiemalMotion.reduceMotion(context);
    return AbsorbPointer(
      child: AnimatedBuilder(
        animation: Listenable.merge([_dark, _roll, _flake]),
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_dark.value);
          // Fully dark there is nothing left to blur.
          final sigma =
              still || t >= 1 ? 0.0 : 18 * sin(min(1, t * 1.4) * pi / 2);
          final words = ((t - .35) / .4).clamp(0.0, 1.0);
          return Stack(fit: StackFit.expand, children: [
            if (sigma > .1)
              BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                child: const SizedBox.expand(),
              ),
            ColoredBox(color: p.frost.withValues(alpha: t)),
            if (words > 0)
              Opacity(
                opacity: words,
                child: Transform.scale(
                  scale: still ? 1 : .92 + .08 * words,
                  child: _names(p, still),
                ),
              ),
          ]);
        },
      ),
    );
  }

  Widget _names(HiemalPalette p, bool still) {
    final turn = HiemalMotion.inOut.transform(_flake.value);
    final roll = HiemalMotion.inOut.transform(_roll.value);
    Widget name(String name, double off) => Opacity(
          opacity: (1 - off.abs() * 1.3).clamp(0.0, 1.0),
          child: Transform(
            alignment: Alignment.center,
            // The two sides of a drum.
            transform: Matrix4.translationValues(0, off * 46, 0)
              ..setEntry(3, 2, .002)
              ..rotateX(still ? 0 : -off * 1.2),
            child: Text(
              name,
              maxLines: 1,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 38,
                height: 1.2,
                fontWeight: FontWeight.w700,
                letterSpacing: -1.8,
                decoration: TextDecoration.none,
                color: p.glacier,
              ),
            ),
          ),
        );
    return Semantics(
      liveRegion: true,
      label: widget.to,
      child: ExcludeSemantics(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CustomPaint(
              size: const Size.square(52),
              painter: _FlakePainter(turn * pi / 3, p.glacier),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 60,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Stack(alignment: Alignment.center, children: [
                    if (roll < 1) name(widget.from, -roll),
                    name(widget.to, 1 - roll),
                  ]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FlakePainter extends CustomPainter {
  const _FlakePainter(this.turn, this.color);

  final double turn;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..rotate(turn);
    paintFlake(canvas, Offset.zero, size.width * .46, color, 3);
  }

  @override
  bool shouldRepaint(_FlakePainter old) =>
      old.turn != turn || old.color != color;
}

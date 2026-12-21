import 'package:flutter/material.dart';
import 'package:hiemal/api/account_provider.dart';
import 'package:hiemal/api/anilist/anilist_user.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/screens/openscreen.dart';
import 'package:hiemal/theme/design_system.dart';

bool _switching = false;

/// Switch the active profile with a frost sheet that wipes over the old page.
/// The new app root is built underneath the sheet, then revealed, so the
/// provider change no longer needs a full Phoenix restart (and its flash).
Future<void> switchProfileWithWipe(
  BuildContext context,
  AccountProvider target,
) async {
  if (_switching) return;
  _switching = true;
  final overlay = Overlay.of(context, rootOverlay: true);
  final navigator = Navigator.of(context, rootNavigator: true);
  final notifNode = context.findAncestorWidgetOfExactType<MyApp>()?.notifNode;
  final key = GlobalKey<_ProfileSwitchWipeState>();
  final entry = OverlayEntry(
    builder: (_) => _ProfileSwitchWipe(key: key, target: target),
  );
  overlay.insert(entry);
  try {
    await WidgetsBinding.instance.endOfFrame;
    final state = key.currentState;
    if (state != null) await state.cover();
    AniListUser.clearSelfProfileCache();
    await user.switchProvider(target);
    if (!navigator.mounted) return;
    navigator.pushAndRemoveUntil(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => OpenScreen(notifNode: notifNode),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
      (_) => false,
    );
    // Let the new root resolve its initial user future under the frost.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final revealState = key.currentState;
    if (revealState != null) await revealState.reveal();
  } finally {
    if (entry.mounted) entry.remove();
    _switching = false;
  }
}

class _ProfileSwitchWipe extends StatefulWidget {
  const _ProfileSwitchWipe({super.key, required this.target});

  final AccountProvider target;

  @override
  State<_ProfileSwitchWipe> createState() => _ProfileSwitchWipeState();
}

class _ProfileSwitchWipeState extends State<_ProfileSwitchWipe>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );

  Future<void> cover() async {
    final reduce = HiemalMotion.reduceMotion(context);
    _controller.duration =
        reduce ? Duration.zero : const Duration(milliseconds: 300);
    await _controller.forward(from: 0);
  }

  Future<void> reveal() async {
    final reduce = HiemalMotion.reduceMotion(context);
    _controller.duration =
        reduce ? Duration.zero : const Duration(milliseconds: 340);
    await _controller.reverse();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = HiemalPalette.of(context);
    final targetName =
        widget.target == AccountProvider.anilist ? 'AniList' : 'MyAnimeList';
    return Material(
      color: Colors.transparent,
      child: AbsorbPointer(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = Curves.easeInOutCubic.transform(_controller.value);
            return LayoutBuilder(
              builder: (context, constraints) {
                final height = constraints.maxHeight;
                return Stack(
                  children: [
                    Positioned.fill(
                      child: ClipRect(
                        child: Align(
                          alignment: Alignment.topCenter,
                          heightFactor: t,
                          child: SizedBox(
                            height: height,
                            width: constraints.maxWidth,
                            child: _panel(context, palette, targetName),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _panel(
    BuildContext context,
    HiemalPalette palette,
    String targetName,
  ) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette.frost,
            palette.frost,
            palette.snowbank.withValues(alpha: 0.96),
          ],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: palette.snowbank,
                shape: BoxShape.circle,
                border: Border.all(color: palette.rime),
              ),
              child: Icon(Icons.swap_horiz_rounded,
                  size: 28, color: palette.glacier),
            ),
            const SizedBox(height: 24),
            Text(
              'SWITCHING TO',
              style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 2.0,
                color: palette.flurry,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              targetName,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 32,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.8,
                color: palette.glacier,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Loading your profile',
              style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 12,
                color: palette.flurry,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

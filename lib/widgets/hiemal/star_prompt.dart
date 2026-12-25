import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/fade_blur.dart';
import 'package:hiemal/widgets/hiemal/ice_block.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// Once-per-install prompt asking the user to star the repo, shown after a
/// delay once the app has been used for a while. Port of the desktop prompt.
class StarPrompt extends StatefulWidget {
  const StarPrompt({super.key, required this.child, this.navigatorKey});

  final Widget child;
  final GlobalKey<NavigatorState>? navigatorKey;

  static const String _key = 'star_prompt_shown';
  static const Duration delay = Duration(seconds: 300);
  static const String repoUrl = 'https://github.com/SnegOwo/hiemal';
  static const String issuesUrl = 'https://tally.so/r/9Ndz0K';

  static Future<String?> showNow(BuildContext context) {
    return showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'star',
      barrierColor: Colors.black54,
      transitionDuration: HiemalMotion.large,
      pageBuilder: (context, _, __) => const _StarDialog(),
      transitionBuilder: (context, animation, _, child) {
        if (HiemalMotion.reduceMotion(context)) {
          return FadeTransition(opacity: animation, child: child);
        }
        // The app frosts over behind the card, which rises into focus.
        return AnimatedBuilder(
          animation: animation,
          builder: (context, child) {
            final t = HiemalMotion.air.transform(animation.value);
            return BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 10 * t, sigmaY: 10 * t),
              child: Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset(0, 48 * (1 - t)),
                  child: Transform.scale(scale: .92 + .08 * t, child: child),
                ),
              ),
            );
          },
          child: child,
        );
      },
    );
  }

  /// Show the dialog and open the chosen destination. Also marks the one-time
  /// prompt as seen, so this is safe to call from Settings as a manual button.
  static Future<String?> showAndHandle(BuildContext context) async {
    final result = await showNow(context);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, true);
    if (result == 'issue') {
      await launchUrl(Uri.parse(issuesUrl),
          mode: LaunchMode.externalApplication);
    } else if (result == 'star') {
      await launchUrl(Uri.parse(repoUrl), mode: LaunchMode.externalApplication);
    }
    return result;
  }

  @override
  State<StarPrompt> createState() => _StarPromptState();
}

class _StarPromptState extends State<StarPrompt> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(StarPrompt.delay, _maybeShow);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _maybeShow() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(StarPrompt._key) ?? false) return;
    if (!mounted) return;
    final ctx = widget.navigatorKey?.currentContext ?? context;
    await StarPrompt.showAndHandle(ctx);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _StarDialog extends StatefulWidget {
  const _StarDialog();

  @override
  State<_StarDialog> createState() => _StarDialogState();
}

class _StarDialogState extends State<_StarDialog> {
  int _hits = 0;

  String get _line => switch (_hits) {
        _ when HiemalMotion.reduceMotion(context) => _thawed,
        0 => 'someone is stuck in the ice. tap to help',
        1 => 'it cracked! again',
        2 => 'one more',
        _ => _thawed,
      };
  static const _thawed = 'free! a star keeps the project warm';

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Material(
              color: p.drift,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(HiemalShape.radiusSheet),
                side: BorderSide(color: p.rime),
              ),
              child: SingleChildScrollView(
                // Shards fly past the block, and past the card.
                clipBehavior: Clip.none,
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    HiemalIceBlock(
                      height: 210,
                      onHit: (hits) => setState(() => _hits = hits),
                      child: Image.asset(
                        'assets/images/frieren_star.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Enjoying Hiemal?',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.8,
                        color: p.glacier,
                      ),
                    ),
                    const SizedBox(height: 6),
                    AnimatedSwitcher(
                      duration: HiemalMotion.standard,
                      transitionBuilder: HiemalFadeBlur.switcher,
                      child: Text(
                        _line,
                        key: ValueKey(_line),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Geist',
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: p.flurry,
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    _choice(p, 'Star the repo', 'star',
                        icon: Icons.star_rounded, primary: true),
                    const SizedBox(height: 10),
                    _choice(p, 'Report an issue', 'issue'),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop('close'),
                      child: Text('get away evil pop-up!!',
                          style:
                              TextStyle(fontFamily: 'Geist', color: p.flurry)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _choice(HiemalPalette p, String label, String result,
      {IconData? icon, bool primary = false}) {
    final ink = primary ? p.frost : p.glacier;
    return HiemalPressable(
      onTap: () => Navigator.of(context).pop(result),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: primary ? p.glacier : p.snowbank,
          borderRadius: HiemalShape.pill,
          border: primary ? null : Border.all(color: p.rime),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20, color: ink),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

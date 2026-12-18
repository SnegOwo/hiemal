import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';

/// Fade + gentle scale + blur transition for [AnimatedSwitcher] content.
///
/// The incoming child sharpens as it settles, which reads smoother than a
/// plain cross-fade for small panels and card content. Reduced motion keeps
/// only the fade.
class HiemalFadeBlur extends StatelessWidget {
  const HiemalFadeBlur({
    super.key,
    required this.animation,
    required this.child,
    this.blur = 2.4,
    this.scaleFrom = 0.97,
  });

  final Animation<double> animation;
  final Widget child;
  final double blur;
  final double scaleFrom;

  static Widget switcher(Widget child, Animation<double> animation) =>
      HiemalFadeBlur(animation: animation, child: child);

  static final ui.ImageFilter _noBlur =
      ui.ImageFilter.blur(sigmaX: 0, sigmaY: 0);

  @override
  Widget build(BuildContext context) {
    final reduce = HiemalMotion.reduceMotion(context);
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final t = HiemalMotion.enter.transform(animation.value.clamp(0.0, 1.0));
        final faded = Opacity(opacity: t.clamp(0.0, 1.0), child: child);
        if (reduce) return faded;
        final sigma = blur * (1 - t);
        return ImageFiltered(
          // A disabled filter creates no offscreen layer. Without this, the
          // settled card kept a sigma-0 ImageFiltered layer forever and every
          // later scroll repaint paid for an off-screen pass.
          enabled: sigma > 0.01,
          imageFilter: sigma > 0.01
              ? ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma)
              : _noBlur,
          child: Transform.scale(
            scale: scaleFrom + (1 - scaleFrom) * t,
            child: faded,
          ),
        );
      },
    );
  }
}

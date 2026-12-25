import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';

/// Fade-through page transition that comes into focus out of a blur, used by every route in the app (§5 of
/// DESIGN.md). Wired through `ThemeData.pageTransitionsTheme`, so plain
/// `MaterialPageRoute` pushes pick it up without touching call sites.
class HiemalPageTransitionsBuilder extends PageTransitionsBuilder {
  const HiemalPageTransitionsBuilder();

  @override
  Duration get transitionDuration => HiemalMotion.reduceMotionGlobal
      ? const Duration(milliseconds: 150)
      : HiemalMotion.large;

  @override
  Duration get reverseTransitionDuration => transitionDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (HiemalMotion.reduceMotion(context)) {
      return FadeTransition(opacity: animation, child: child);
    }
    // Fade-through: the old page is gone before the new one is readable.
    final enter = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.214, 1, curve: HiemalMotion.enter),
      reverseCurve: const Interval(0.214, 1, curve: Curves.easeInCubic),
    );
    final leave = secondaryAnimation.drive(
      CurveTween(curve: const Interval(0, 0.214, curve: Curves.linear)),
    );
    return FadeTransition(
      opacity: enter,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.96, end: 1).animate(enter),
        child: AnimatedBuilder(
          animation: enter,
          builder: (context, child) {
            final sigma = HiemalMotion.blurLarge * (1 - enter.value);
            return ImageFiltered(
              // No filter layer once settled, so the page scrolls for free.
              enabled: sigma > 0.1,
              imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: child,
            );
          },
          child: FadeTransition(
            opacity: Tween<double>(begin: 1, end: 0).animate(leave),
            child: child,
          ),
        ),
      ),
    );
  }
}

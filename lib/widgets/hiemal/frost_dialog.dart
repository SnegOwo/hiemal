import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';

/// Shows [builder] while the app frosts over behind it; the card rises into
/// focus. Reduced motion and Potato Mode only fade.
Future<T?> showFrostDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  required String label,
  bool dismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierLabel: label,
    barrierColor: Colors.black54,
    transitionDuration: HiemalMotion.large,
    pageBuilder: (context, _, __) => builder(context),
    transitionBuilder: (context, animation, _, child) {
      if (HiemalMotion.reduceMotion(context)) {
        return FadeTransition(opacity: animation, child: child);
      }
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
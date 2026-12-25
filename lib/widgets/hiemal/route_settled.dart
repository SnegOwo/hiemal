import 'package:flutter/widgets.dart';

/// Runs [action] once the page [context] is on has finished opening. Starting
/// entrances during the page transition makes both of them stutter on slower
/// phones. Callers check `mounted` themselves.
void whenRouteSettles(BuildContext context, VoidCallback action) {
  final opening = ModalRoute.of(context)?.animation;
  if (opening == null || opening.isCompleted) {
    action();
    return;
  }
  late final AnimationStatusListener listener;
  listener = (status) {
    if (status != AnimationStatus.completed) return;
    opening.removeStatusListener(listener);
    action();
  };
  opening.addStatusListener(listener);
}
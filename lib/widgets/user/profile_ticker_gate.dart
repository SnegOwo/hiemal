import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Pauses tickers on profile tabs that are off-screen in the page view, so a
/// hidden stats chart or shimmer is not scheduling frames while the user
/// reads another tab. The page itself stays mounted and keeps its state.
class ProfileTickerGate extends StatelessWidget {
  const ProfileTickerGate({
    super.key,
    required this.currentPage,
    required this.page,
    required this.child,
  });

  final ValueListenable<int> currentPage;
  final int page;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: currentPage,
      child: child,
      builder: (context, current, child) => TickerMode(
        enabled: current == page,
        child: child!,
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/fade_blur.dart';

/// Content that arrives late thaws into place once: blur, fade and a short
/// rise. For single blocks only, never for list rows or grids.
///
/// [play] is read when the widget mounts, so a rebuild cannot replay or cut
/// the entrance.
class HiemalFrostIn extends StatefulWidget {
  const HiemalFrostIn({super.key, required this.child, this.play = true});

  final Widget child;
  final bool play;

  @override
  State<HiemalFrostIn> createState() => _HiemalFrostInState();
}

class _HiemalFrostInState extends State<HiemalFrostIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: HiemalMotion.large,
    value: widget.play ? 0 : 1,
  );

  @override
  void initState() {
    super.initState();
    if (widget.play) _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = HiemalMotion.reduceMotion(context);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Transform.translate(
        offset: Offset(
          0,
          reduce
              ? 0
              : 12 * (1 - HiemalMotion.enter.transform(_controller.value)),
        ),
        child: child,
      ),
      child: HiemalFadeBlur(
        animation: _controller,
        blur: HiemalMotion.blurSmall,
        scaleFrom: 1,
        child: widget.child,
      ),
    );
  }
}

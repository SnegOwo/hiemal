import 'dart:math';

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';

/// Marks a finished series: a snow crystal grows over [child] once and melts.
/// Plays only when [completed] turns true while mounted, so scrolling past
/// finished titles stays quiet.
class HiemalFrostBurst extends StatefulWidget {
  const HiemalFrostBurst({
    super.key,
    required this.completed,
    required this.child,
  });

  final bool completed;
  final Widget child;

  @override
  State<HiemalFrostBurst> createState() => _HiemalFrostBurstState();
}

class _HiemalFrostBurstState extends State<HiemalFrostBurst>
    with SingleTickerProviderStateMixin {
  // Created on first play: every list row has this widget, few ever finish.
  AnimationController? _controller;

  @override
  void didUpdateWidget(covariant HiemalFrostBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.completed || oldWidget.completed) return;
    HiemalHaptics.big();
    if (HiemalMotion.reduceMotion(context)) return;
    (_controller ??=
            AnimationController(vsync: this, duration: HiemalMotion.burst))
        .forward(from: 0);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return CustomPaint(
      foregroundPainter: controller == null
          ? null
          : _CrystalPainter(controller, HiemalPalette.of(context).glacier),
      child: widget.child,
    );
  }
}

class _CrystalPainter extends CustomPainter {
  _CrystalPainter(this.progress, this.color) : super(repaint: progress);

  final Animation<double> progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t >= 1) return;
    final grow = HiemalMotion.enter.transform((t / .6).clamp(0.0, 1.0));
    final melt = 1 - ((t - .4) / .6).clamp(0.0, 1.0);
    final reach = size.shortestSide * .46 * grow;
    final paint = Paint()
      ..color = color.withValues(alpha: .9 * melt)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(pi / 12 * grow);
    for (var arm = 0; arm < 6; arm++) {
      canvas.drawLine(Offset.zero, Offset(0, -reach), paint);
      for (final at in const [.45, .72]) {
        final from = Offset(0, -reach * at);
        final twig = reach * (1 - at) * .7;
        canvas.drawLine(from, from + Offset(twig * .87, -twig * .5), paint);
        canvas.drawLine(from, from + Offset(-twig * .87, -twig * .5), paint);
      }
      canvas.rotate(pi / 3);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CrystalPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.progress != progress;
}

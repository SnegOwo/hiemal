import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';

/// The playful pixel "SUPER" wordmark used beside the version. A wave runs
/// through the letters with Mario-ish colours; reduced motion keeps the
/// lettering static but still colourful.
class SuperBadge extends StatefulWidget {
  const SuperBadge({super.key, this.size = 18});

  final double size;

  @override
  State<SuperBadge> createState() => _SuperBadgeState();
}

class _SuperBadgeState extends State<SuperBadge>
    with SingleTickerProviderStateMixin {
  static const _letters = ['S', 'U', 'P', 'E', 'R'];
  static const _colors = [
    Color(0xFFFF4D4D),
    Color(0xFFFF9F1C),
    Color(0xFFFFE44D),
    Color(0xFF4DD87C),
    Color(0xFF6EC6FF),
  ];

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (HiemalMotion.reduceMotion(context)) {
      if (_controller.isAnimating) _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = HiemalMotion.reduceMotion(context);
    final letters = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (var i = 0; i < _letters.length; i++)
          Padding(
            padding: EdgeInsets.only(right: i == _letters.length - 1 ? 0 : 1.5),
            child: Text(
              _letters[i],
              style: TextStyle(
                fontFamily: 'PressStart2P',
                fontSize: widget.size,
                height: 1.0,
                color: _colors[i],
                shadows: const [
                  Shadow(
                    color: Color(0xAA000000),
                    offset: Offset(1.5, 1.5),
                    blurRadius: 1,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
    final staticBadge = SizedBox(
      height: widget.size * 1.45,
      child: letters,
    );
    if (reduce) return staticBadge;

    return AnimatedBuilder(
      animation: _controller,
      child: staticBadge,
      builder: (context, child) {
        final wave = _controller.value * math.pi * 2;
        return SizedBox(
          height: widget.size * 1.45,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < _letters.length; i++)
                Transform.translate(
                  offset: Offset(
                      0, math.sin(wave + i * 0.85) * widget.size * 0.22),
                  child: Padding(
                    padding: EdgeInsets.only(
                        right: i == _letters.length - 1 ? 0 : 1.5),
                    child: Text(
                      _letters[i],
                      style: TextStyle(
                        fontFamily: 'PressStart2P',
                        fontSize: widget.size,
                        height: 1.0,
                        color: HSVColor.fromAHSV(
                          1,
                          (i * 60 + _controller.value * 360) % 360,
                          0.82,
                          1,
                        ).toColor(),
                        shadows: const [
                          Shadow(
                            color: Color(0xAA000000),
                            offset: Offset(1.5, 1.5),
                            blurRadius: 1,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

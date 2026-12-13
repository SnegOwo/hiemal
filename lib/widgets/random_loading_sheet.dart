import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';

/// Compact "rolling the dice" loader for the random pick.
///
/// One [AnimationController] drives the snowflake rotation, the orbiting
/// dots, the slot-card squash and the top shimmer bar; one periodic timer
/// cycles the status phrases. Everything is transform/opacity only, and
/// both are cancelled on dispose (complete, error, or dismiss). Under
/// reduce-motion it is a static snowflake with the first phrase.
///
/// The pick flow only hands back an id, never posters, so the slot cards
/// are muted skeletons — no image is fetched while loading. The original
/// loading sentence stays available to assistive tech via [Semantics].
class RandomLoadingSheet extends StatefulWidget {
  const RandomLoadingSheet({super.key, required this.text, this.listName});

  /// Original loading sentence, kept as the semantics label.
  final String text;

  /// Source list (e.g. `watching`), or null for a catalogue-wide pick.
  final String? listName;

  @override
  State<RandomLoadingSheet> createState() => _RandomLoadingSheetState();
}

class _RandomLoadingSheetState extends State<RandomLoadingSheet>
    with SingleTickerProviderStateMixin {
  static const _sheetHeight = 280.0;

  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  );
  Timer? _timer;
  int _phraseIndex = 0;
  bool _reduceMotion = false;
  bool _started = false;

  List<String> get _phrases => [
        widget.listName != null
            ? "shuffling your '${widget.listName}' list"
            : 'shuffling the catalogue',
        'rolling the dice',
        'picking something good',
      ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reduceMotion = HiemalMotion.reduceMotion(context);
    if (!_reduceMotion) {
      _controller.repeat();
      _timer = Timer.periodic(const Duration(milliseconds: 800), (_) {
        if (mounted) {
          setState(() => _phraseIndex = (_phraseIndex + 1) % _phrases.length);
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = HiemalPalette.of(context);
    final status = SizedBox(
      height: 28,
      child: Center(
        child: AnimatedSwitcher(
          duration:
              _reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.35),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: Text(
            _phrases[_phraseIndex],
            key: ValueKey('phrase-$_phraseIndex'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Geist',
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: palette.glacier,
            ),
          ),
        ),
      ),
    );

    return Semantics(
      label: widget.text,
      container: true,
      child: ExcludeSemantics(
        child: SizedBox(
          key: const Key('random-loading-sheet'),
          height: _sheetHeight,
          child: AnimatedBuilder(
            animation: _controller,
            child: status,
            builder: (context, child) {
              final t = _reduceMotion ? 0.0 : _controller.value;
              return Stack(
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: _shimmerBar(palette, t),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _cluster(palette, t),
                        const SizedBox(height: 18),
                        child!,
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _shimmerBar(HiemalPalette palette, double t) {
    return SizedBox(
      height: 3,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final segment = width * 0.38;
          final x =
              _reduceMotion ? width * 0.31 : -segment + t * (width + segment);
          return Stack(
            children: [
              Container(color: palette.rime),
              Transform.translate(
                offset: Offset(x, 0),
                child: Container(
                    width: segment, height: 3, color: palette.glacier),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _cluster(HiemalPalette palette, double t) {
    final rotation = t * 2 * math.pi;
    return RepaintBoundary(
      child: SizedBox(
        height: 132,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: i == 1 ? 6 : 0),
                    child: _slotCard(palette, i, t),
                  ),
              ],
            ),
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: palette.frost,
                border: Border.all(color: palette.rimeStrong),
              ),
              child: Center(
                child: Transform.rotate(
                  key: const Key('random-snowflake-rotation'),
                  angle: rotation,
                  child: Icon(
                    Icons.ac_unit_rounded,
                    size: 48,
                    color: palette.glacier,
                  ),
                ),
              ),
            ),
            for (var i = 0; i < 3; i++)
              Align(
                child: Transform.translate(
                  offset: Offset(
                    math.cos(rotation * -1 + i * 2 * math.pi / 3) * 46,
                    math.sin(rotation * -1 + i * 2 * math.pi / 3) * 46,
                  ),
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: [palette.glacier, palette.flurry, palette.ice][i],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _slotCard(HiemalPalette palette, int index, double t) {
    final scaleY = _reduceMotion
        ? 1.0
        : 0.82 + 0.18 * math.cos((t * 8 + index / 3) * 2 * math.pi);
    return Transform.scale(
      scaleY: scaleY,
      child: Container(
        width: 70,
        height: 104,
        decoration: BoxDecoration(
          color: palette.snowbank,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.rime),
        ),
        child: Center(
          child: Icon(
            Icons.ac_unit_rounded,
            size: 20,
            color: palette.flurry,
          ),
        ),
      ),
    );
  }
}

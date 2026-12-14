import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';

/// Idle time in Settings before dendritic frost starts to creep in.
const Duration kFrostIdleDelay = Duration(seconds: 8);

/// Time for one full crystal growth pass, edge to frame.
const Duration kFrostGrowDuration = Duration(seconds: 9);

/// Time for frost to thaw (fade/shrink back) on the next interaction.
const Duration kFrostThawDuration = Duration(milliseconds: 1400);

/// Fixed seed: the frost pattern is stable for a given size.
const int kFrostSeed = 20261214;

/// Hard segment budget for one frame; keeps low-end repaint cheap.
const int kFrostMaxSegments = 2400;

/// Fraction of width/height kept clear on every side of the centre.
const double kFrostClearInset = 0.18;

/// Pale icy blue the fine tips shade into (user-requested for frost only).
const Color kFrostBluePale = Color(0xFFCFE9F7);

/// Deeper icy blue at the outermost twigs. Desaturated, never neon.
const Color kFrostBlueDeep = Color(0xFF9FD0E8);

/// Idle-gated procedural frost overlay for Settings.
///
/// After [idleDelay] with no pointer/key interaction, dendrites grow from
/// the corners and edges inward over [growDuration], then hold as a
/// static edge frame (the centre stays clear). Any interaction thaws it
/// over [thawDuration] and restarts the idle timer. The overlay is
/// ignore-pointer and excluded from semantics, so content underneath stays
/// fully interactive. Never shown when animations are disabled.
///
/// One forward [AnimationController] only — no looping repaint. Branch
/// geometry is precomputed once per size (seeded); the painter just clips
/// it to the current progress.
class FrostIdleOverlay extends StatefulWidget {
  const FrostIdleOverlay({
    super.key,
    required this.child,
    this.idleDelay = kFrostIdleDelay,
    this.growDuration = kFrostGrowDuration,
    this.thawDuration = kFrostThawDuration,
  });

  final Widget child;
  final Duration idleDelay;
  final Duration growDuration;
  final Duration thawDuration;

  @override
  State<FrostIdleOverlay> createState() => _FrostIdleOverlayState();
}

class _FrostIdleOverlayState extends State<FrostIdleOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _progressAnimation;
  Timer? _idleTimer;
  bool? _animationsDisabled;

  bool get _disableAnimations =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.growDuration,
      reverseDuration: widget.thawDuration,
    );
    _progressAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.linear,
      reverseCurve: Curves.easeInOut,
    );
    _scheduleIdle(checkContext: false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disabled = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_animationsDisabled != disabled) {
      _animationsDisabled = disabled;
      if (disabled) {
        _idleTimer?.cancel();
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _scheduleIdle({required bool checkContext}) {
    _idleTimer?.cancel();
    if (checkContext && _disableAnimations) return;
    _idleTimer = Timer(widget.idleDelay, _beginGrowth);
  }

  void _beginGrowth() {
    if (!mounted || _disableAnimations) return;
    if (_controller.value > 0) return;
    _controller.forward(from: 0);
  }

  void _onInteraction() {
    if (!mounted) return;
    if (_controller.value > 0 &&
        _controller.status != AnimationStatus.reverse) {
      if (widget.thawDuration <= Duration.zero) {
        _controller.value = 0;
      } else {
        _controller.reverseDuration = widget.thawDuration;
        _controller.reverse();
      }
    } else if (_controller.value == 0 &&
        _controller.status == AnimationStatus.forward) {
      _controller.stop();
    }
    _scheduleIdle(checkContext: true);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    _onInteraction();
    // Ignored, so app shortcuts further up the tree still receive the key.
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final stroke = HiemalPalette.of(context).glacier;
    return Stack(
      children: [
        Focus(
          canRequestFocus: false,
          onKeyEvent: _onKey,
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: (_) => _onInteraction(),
            onPointerMove: (_) => _onInteraction(),
            onPointerSignal: (_) => _onInteraction(),
            child: widget.child,
          ),
        ),
        AnimatedBuilder(
          animation: _progressAnimation,
          builder: (context, _) {
            final progress = _progressAnimation.value;
            if (progress <= 0 || _disableAnimations) {
              return const SizedBox.shrink();
            }
            return Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: FrostCrystallisationPainter(
                        progress: progress,
                        color: stroke,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// One crystal step, with its branching depth.
class FrostSegment {
  const FrostSegment({
    required this.start,
    required this.end,
    required this.depth,
    required this.order,
    required this.stemT,
    required this.shade,
  });

  final Offset start;
  final Offset end;
  final int depth;

  /// Growth timeline within its seed (0 at the edge, ~1 at the tip).
  final double order;

  /// Progress along this segment's own stem (0 at its base, 1 at its tip).
  final double stemT;

  /// Blue mix for this segment (0 = stem white, 1 = deepest icy blue).
  final double shade;

  double get length => (end - start).distance;
}

/// A tiny static glint seeded in a mature zone near a thick stem.
class FrostSparkle {
  const FrostSparkle({
    required this.position,
    required this.size,
    required this.angle,
    required this.order,
  });

  final Offset position;
  final double size;
  final double angle;

  /// Growth order of the stem the glint sits on; it fades in near maturity.
  final double order;
}

/// Precomputed dendrite frame for one size, in growth order.
class FrostPattern {
  const FrostPattern({
    required this.segments,
    required this.totalLength,
    this.sparkles = const <FrostSparkle>[],
  });

  final List<FrostSegment> segments;
  final double totalLength;
  final List<FrostSparkle> sparkles;
}

/// Generates the dendritic frame for [size] with a fixed [seed].
///
/// Growth is corner-led. Each corner sends two stems along its edges,
/// whose branches fringe inward; the edge middles stay calm. Stems wander:
/// per-segment heading jitter plus a persistent curvature per stem, a
/// slight pull toward the centre, and per-corner lengths/offsets drawn
/// from the seed, so no two corners mirror each other. Side branches are
/// fern-like but irregular — clustered or missing nodes, jittered
/// 35–55° angles, shorter toward the tip, sparser and finer with depth —
/// and tips occasionally split into one long and one short prong. Segments
/// are capped at [kFrostMaxSegments] overall, with a per-stem allowance
/// proportional to stem length so no single stem can starve the others.
/// No segment enters the central clear rectangle ([kFrostClearInset]
/// inset on every side), so the centre stays readable underneath.
FrostPattern generateFrostPattern(
  Size size, {
  int seed = kFrostSeed,
  int maxSegments = kFrostMaxSegments,
}) {
  if (size.width <= 0 || size.height <= 0) {
    return const FrostPattern(segments: <FrostSegment>[], totalLength: 0);
  }
  final rng = math.Random(seed);
  final w = size.width;
  final h = size.height;
  final clearL = w * kFrostClearInset, clearR = w * (1 - kFrostClearInset);
  final clearT = h * kFrostClearInset, clearB = h * (1 - kFrostClearInset);

  bool inClear(Offset p) =>
      p.dx > clearL && p.dx < clearR && p.dy > clearT && p.dy < clearB;
  bool inBounds(Offset p) => p.dx >= 0 && p.dx <= w && p.dy >= 0 && p.dy <= h;

  final segments = <FrostSegment>[];

  // Fern-like grower. [seedDistance0] is the spawn point's distance along
  // the seed stem; [seedLength] normalises `order` across all seeds.
  void grow(
    Offset start,
    double angle,
    double length,
    int depth,
    double seedDistance0,
    double seedLength,
    int budget, {
    required double curve,
    required double pull,
  }) {
    const stepBases = [7.0, 5.5, 4.5, 3.8];
    const branchGaps = [17.0, 12.0, 9.0, 0.0];
    const branchCaps = [44, 24, 12, 0];
    // Chance a node throws no branch at all; rises with depth so the fine
    // twigs stay sparse instead of combing every stem.
    const branchSkip = [0.03, 0.2, 0.4, 1.0];
    const forkChance = [1.0, 0.75, 0.5, 0.0];
    const minRemain = [24.0, 14.0, 8.0, 0.0];
    const forkLens = [28.0, 16.0, 10.0, 0.0];
    const jitter = [0.18, 0.20, 0.26, 0.32];

    double irregularGap(int d) =>
        branchGaps[d] * (0.55 + rng.nextDouble() * rng.nextDouble() * 1.9);

    var pos = start;
    var a = angle;
    var travelled = 0.0;
    var used = 0;
    final stepBase = stepBases[depth];
    var branchSide = rng.nextBool() ? 1.0 : -1.0;
    var nextBranchAt = depth < 3
        ? branchGaps[depth] * (0.8 + rng.nextDouble() * 0.7)
        : double.infinity;

    while (travelled < length && used < budget) {
      final remaining = length - travelled;
      final step =
          math.min(remaining, stepBase * (0.75 + rng.nextDouble() * 0.5));
      // Wander: bell-shaped jitter each step, plus this stem's persistent
      // curvature, plus a slight pull toward the centre. A weak hold on
      // the spawn heading keeps main stems from curling back on themselves.
      final wander = rng.nextDouble() + rng.nextDouble() - 1;
      a += wander * jitter[depth] + curve * step;
      final toCentre = math.atan2(h / 2 - pos.dy, w / 2 - pos.dx);
      a += _angleDiff(toCentre, a) * pull;
      a += _angleDiff(angle, a) *
          (depth == 0
              ? 0.05
              : depth == 1
                  ? 0.05
                  : 0.035);
      var next = pos + Offset(math.cos(a) * step, math.sin(a) * step);
      if (!inBounds(next)) {
        if (depth != 0) break;
        // Edge-hugging stems slide along the boundary instead of dying.
        if (next.dx < 0 || next.dx > w) a = math.pi - a;
        if (next.dy < 0 || next.dy > h) a = -a;
        next = Offset(
          next.dx.clamp(1.5, w - 1.5),
          next.dy.clamp(1.5, h - 1.5),
        );
      }
      if (inClear(next)) break;

      final order = (seedDistance0 + travelled + step / 2) / seedLength;
      segments.add(FrostSegment(
        start: pos,
        end: next,
        depth: depth,
        order: order,
        stemT:
            length <= 0 ? 0 : ((travelled + step / 2) / length).clamp(0.0, 1.0),
        shade: (depth * 0.16 + order * 0.5 + (rng.nextDouble() - 0.5) * 0.08)
            .clamp(0.0, 0.92),
      ));
      used++;
      travelled += step;
      pos = next;

      if (depth < 3 &&
          travelled >= nextBranchAt &&
          length - travelled > minRemain[depth] &&
          used < budget) {
        final frac = travelled / length;
        // Nodes pack tighter near a stem's base (the corner) and open
        // out toward its tip.
        nextBranchAt = travelled + irregularGap(depth) * (1.3 - 0.7 * frac);
        if (rng.nextDouble() >= branchSkip[depth]) {
          final baseLen = depth == 0
              ? 54 * (1 - 0.55 * frac) + 7
              : depth == 1
                  ? 28 * (1 - 0.5 * frac) + 4
                  : 15 * (1 - 0.4 * frac) + 3;
          final branchLen = math.min(
            (length - travelled) * 0.8,
            baseLen * (0.75 + rng.nextDouble() * 0.5),
          );
          // 35-55 degrees off the parent heading, jittered per branch.
          final spread = (35 + rng.nextDouble() * 20) * math.pi / 180;
          // Mostly alternate sides, sometimes repeat one: real fern
          // nodes are not metronomes. Along an edge only the inward
          // side fits; take it instead of wasting the node off-screen.
          bool branchFits(double side) {
            final ba = a + side * spread;
            final probe =
                pos + Offset(math.cos(ba), math.sin(ba)) * branchLen * 0.45;
            return inBounds(probe) && !inClear(probe);
          }

          final preferred = rng.nextDouble() < 0.7 ? -branchSide : branchSide;
          final side = branchFits(preferred)
              ? preferred
              : branchFits(-preferred)
                  ? -preferred
                  : preferred;
          // A branch may not eat the budget the main stem still needs.
          final mainReserve = ((length - travelled) / stepBase).ceil() + 6;
          final branchBudget =
              math.min(branchCaps[depth], budget - used - mainReserve);
          if (branchBudget > 2) {
            final before = segments.length;
            grow(
              pos,
              a + side * spread,
              branchLen,
              depth + 1,
              seedDistance0 + travelled,
              seedLength,
              branchBudget,
              curve: (rng.nextDouble() - 0.5) * 0.012,
              pull: pull * 0.5,
            );
            used += segments.length - before;
          }
          branchSide = side;
        }
      }
    }

    // A completed tip sometimes splits: one prong carries on near the
    // parent heading, a shorter one peels off at 35-55 degrees.
    if (depth < 3 &&
        travelled >= length - 0.01 &&
        used < budget &&
        rng.nextDouble() < forkChance[depth]) {
      final forkLen = forkLens[depth] * (0.85 + rng.nextDouble() * 0.3);
      final side = rng.nextBool() ? 1.0 : -1.0;
      final prongs = <(double, double)>[
        ((rng.nextDouble() - 0.5) * 0.3, forkLen),
        (
          side * (35 + rng.nextDouble() * 20) * math.pi / 180,
          forkLen * (0.45 + rng.nextDouble() * 0.25)
        ),
      ];
      for (var i = 0; i < prongs.length; i++) {
        final (prongAngle, prongLen) = prongs[i];
        final otherReserve =
            i == 0 ? (prongs[1].$2 / stepBases[depth + 1]).ceil() + 2 : 0;
        final forkBudget = budget - used - otherReserve;
        if (forkBudget <= 1) break;
        final before = segments.length;
        grow(
          pos,
          a + prongAngle,
          prongLen,
          depth + 1,
          seedDistance0 + travelled,
          seedLength,
          forkBudget,
          curve: (rng.nextDouble() - 0.5) * 0.012,
          pull: pull * 0.5,
        );
        used += segments.length - before;
      }
    }
  }

  // Corner-led stems: two per corner, along its edges. Every stem draws
  // its own length, hug distance, heading jitter, curvature and inward
  // pull from the seed, so corners differ instead of mirroring.
  final seedSpecs = <(Offset, double, double, Offset)>[
    (const Offset(0, 0), 0, w * 0.45, const Offset(0, 1)),
    (const Offset(0, 0), math.pi / 2, h * 0.38, const Offset(1, 0)),
    (Offset(w, 0), math.pi, w * 0.45, const Offset(0, 1)),
    (Offset(w, 0), math.pi / 2, h * 0.38, const Offset(-1, 0)),
    (Offset(0, h), 0, w * 0.45, const Offset(0, -1)),
    (Offset(0, h), -math.pi / 2, h * 0.38, const Offset(1, 0)),
    (Offset(w, h), math.pi, w * 0.45, const Offset(0, -1)),
    (Offset(w, h), -math.pi / 2, h * 0.38, const Offset(-1, 0)),
  ];
  final stems = <(Offset, double, double, double, double)>[
    for (final (corner, angle, baseLen, inset) in seedSpecs)
      (
        corner + inset * (2 + rng.nextDouble() * 7),
        angle + (rng.nextDouble() - 0.5) * 0.14,
        baseLen *
            (angle == 0 || angle == math.pi
                ? 0.78 + rng.nextDouble() * 0.34
                : 0.75 + rng.nextDouble() * 0.45),
        (rng.nextDouble() - 0.5) * 0.005,
        0.005 + rng.nextDouble() * 0.009,
      ),
  ];
  final totalStemLength = stems.fold<double>(0, (sum, s) => sum + s.$3);
  for (final (start, angle, len, curve, pull) in stems) {
    if (segments.length >= maxSegments) break;
    final proportional =
        (maxSegments * len / totalStemLength).round().clamp(24, maxSegments);
    final stemBudget = math.min(proportional, maxSegments - segments.length);
    grow(start, angle, len, 0, 0, len, stemBudget, curve: curve, pull: pull);
  }

  // Sparkles only deep in mature zones: on thick stems early in growth.
  final sparkles = <FrostSparkle>[];
  final mature = [
    for (final s in segments)
      if (s.depth <= 1 && s.order > 0.06 && s.order < 0.7) s,
  ];
  for (var attempt = 0; attempt < 90 && sparkles.length < 22; attempt++) {
    if (mature.isEmpty) break;
    final seg = mature[rng.nextInt(mature.length)];
    final at = Offset.lerp(seg.start, seg.end, rng.nextDouble())!;
    if (!inBounds(at) || inClear(at)) continue;
    if (sparkles.any((sp) => (sp.position - at).distance < 34)) continue;
    sparkles.add(FrostSparkle(
      position: at,
      size: 1.9 + rng.nextDouble() * 1.8,
      angle: rng.nextDouble() * math.pi,
      order: seg.order,
    ));
  }

  // Interleave seeds: sort by growth order, generation order breaks ties.
  final indexed = <(int, FrostSegment)>[
    for (var i = 0; i < segments.length; i++) (i, segments[i]),
  ]..sort((a, b) {
      final byOrder = a.$2.order.compareTo(b.$2.order);
      return byOrder != 0 ? byOrder : a.$1.compareTo(b.$1);
    });
  final ordered = [for (final e in indexed) e.$2];
  final total = ordered.fold<double>(0, (sum, s) => sum + s.length);
  return FrostPattern(
      segments: ordered, totalLength: total, sparkles: sparkles);
}

double _angleDiff(double target, double value) {
  var d = (target - value) % (2 * math.pi);
  if (d > math.pi) d -= 2 * math.pi;
  if (d < -math.pi) d += 2 * math.pi;
  return d;
}

/// Paints the first [progress] fraction (by path length) of the cached
/// dendrite pattern for the size. Geometry is generated once per size
/// (single-entry cache) and shared across frames; only [progress] drives
/// repaints.
class FrostCrystallisationPainter extends CustomPainter {
  FrostCrystallisationPainter({
    required this.progress,
    required this.color,
    this.seed = kFrostSeed,
  });

  final double progress;
  final Color color;
  final int seed;

  static Size? _cachedSize;
  static FrostPattern? _cachedPattern;
  static int? _cachedSeed;

  // Depth-indexed stroke styles: stems strongest, tips faint. Width and
  // colour are blended per segment (see paint), not banded by depth.
  static const List<double> _alphas = [0.62, 0.58, 0.56, 0.52];
  static const List<double> _widths = [2.9, 2.15, 1.65, 1.2];

  FrostPattern _patternFor(Size size) {
    if (_cachedPattern == null || _cachedSize != size || _cachedSeed != seed) {
      _cachedPattern = generateFrostPattern(size, seed: seed);
      _cachedSize = size;
      _cachedSeed = seed;
    }
    return _cachedPattern!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || size.isEmpty) return;
    final pattern = _patternFor(size);
    if (pattern.segments.isEmpty || pattern.totalLength <= 0) return;

    // A light base reads as white stems; a dark base (light theme) is kept
    // so frost stays visible there, with tips still shading toward blue.
    final stemWhite = color.computeLuminance() >= 0.4 ? Colors.white : color;
    final clearL = size.width * kFrostClearInset;
    final clearR = size.width * (1 - kFrostClearInset);
    final clearT = size.height * kFrostClearInset;
    final clearB = size.height * (1 - kFrostClearInset);

    // One paint reconfigured per segment: canvas copies the values at
    // draw time, so this avoids allocating a Paint per segment per frame.
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    // Softness for the widest stems comes from a wide low-alpha
    // under-stroke rather than a blur filter, which would tax every
    // repaint during growth on low-end devices.
    final underPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    var remaining = progress.clamp(0.0, 1.0) * pattern.totalLength;
    for (final seg in pattern.segments) {
      if (remaining <= 0) break;
      final len = seg.length;
      final drawn = len <= remaining ? 1.0 : remaining / len;
      if (len <= 0 || drawn <= 0) {
        remaining -= len;
        continue;
      }
      final end =
          drawn >= 1 ? seg.end : Offset.lerp(seg.start, seg.end, drawn)!;

      // Colour blends per segment: white at thick edge stems, through
      // pale blue, to deep blue at the outermost twigs.
      final mix = seg.shade;
      var base =
          Color.lerp(stemWhite, kFrostBluePale, (mix * 2).clamp(0.0, 1.0))!;
      base =
          Color.lerp(base, kFrostBlueDeep, ((mix - 0.5) * 2).clamp(0.0, 1.0))!;

      // Alpha dissolves toward the centre front so growth fronts fade
      // into the clear rectangle instead of ending in hard cut lines.
      final mid = (seg.start + seg.end) / 2;
      final dx = math.max(math.max(clearL - mid.dx, mid.dx - clearR), 0.0);
      final dy = math.max(math.max(clearT - mid.dy, mid.dy - clearB), 0.0);
      final dist = math.sqrt(dx * dx + dy * dy);
      final front = (dist / 70).clamp(0.0, 1.0);
      final dissolve = 0.45 + 0.55 * (front * front * (3 - 2 * front));
      final depth = seg.depth.clamp(0, _alphas.length - 1);
      final alpha =
          (_alphas[depth] * dissolve * (1 - 0.35 * seg.stemT)).clamp(0.0, 1.0);
      // Width tapers along each stem from its base to its tip.
      final width = math.max(
        0.55,
        _widths[depth] * (1.18 - 0.75 * seg.stemT),
      );

      if (seg.depth == 0) {
        underPaint
          ..color = base.withValues(alpha: alpha * 0.16)
          ..strokeWidth = width * 2.7;
        canvas.drawLine(seg.start, end, underPaint);
      } else if (seg.depth == 1) {
        underPaint
          ..color = base.withValues(alpha: alpha * 0.10)
          ..strokeWidth = width * 1.9;
        canvas.drawLine(seg.start, end, underPaint);
      }
      paint
        ..color = base.withValues(alpha: alpha)
        ..strokeWidth = width;
      canvas.drawLine(seg.start, end, paint);

      remaining -= len;
    }

    // Glints fade in only once growth is nearly mature.
    final grown = progress.clamp(0.0, 1.0);
    if (grown > 0.65 && pattern.sparkles.isNotEmpty) {
      final fade = ((grown - 0.65) / 0.35).clamp(0.0, 1.0);
      final glint = Color.lerp(kFrostBluePale, stemWhite, 0.3)!;
      paint.strokeWidth = 1.1;
      for (final sp in pattern.sparkles) {
        if (sp.order > grown) continue;
        paint.color = glint.withValues(alpha: 0.8 * fade);
        final u = Offset(math.cos(sp.angle), math.sin(sp.angle));
        final v = Offset(-u.dy, u.dx);
        canvas.drawLine(
            sp.position - u * sp.size, sp.position + u * sp.size, paint);
        canvas.drawLine(
          sp.position - v * sp.size * 0.6,
          sp.position + v * sp.size * 0.6,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(FrostCrystallisationPainter old) =>
      old.progress != progress || old.color != color || old.seed != seed;

  @override
  bool hitTest(Offset position) => false;
}

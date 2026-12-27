import 'dart:async';
import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:hiemal/screens/three_by_three_screen.dart' show GridPick;
import 'package:hiemal/theme/design_system.dart';

/// Where every poster of a tier list belongs. The first tier has the biggest.
class TierLayout {
  TierLayout(List<List<int>> rows, this.width, {this.hole}) {
    var top = 0.0;
    for (final (i, ids) in rows.indexed) {
      final (many, size) = _grid(i);
      final cells = ids.length + (hole?.$1 == i ? 1 : 0);
      final lines = max(1, (cells / many).ceil());
      final row = Rect.fromLTWH(
          0, top, width, lines * size.height + (lines - 1) * gap + gap * 2);
      this.rows.add(row);
      for (final (at, id) in ids.indexed) {
        final cell = hole?.$1 == i && at >= hole!.$2 ? at + 1 : at;
        posters[id] = _cell(i, cell, top);
      }
      if (hole case (final where, final at) when where == i) {
        holeAt = _cell(i, at, top);
      }
      _much.add(ids.length);
      top = row.bottom + between;
    }
    height = max(0, top - between);
  }

  static const label = 50.0, gap = 4.0, between = 6.0;

  final double width;

  /// Room that is kept free for what hangs under the finger: (tier, place).
  final (int, int)? hole;
  final rows = <Rect>[];
  final posters = <int, Rect>{};
  final _much = <int>[];
  Rect? holeAt;
  late final double height;

  double get _room => width - label - gap * 2;

  (int, Size) _grid(int row) {
    final many = max(row == 0 ? 4 : 6, (_room / (row == 0 ? 88 : 64)).floor());
    final wide = (_room - gap * (many - 1)) / many;
    return (many, Size(wide, wide * 1.5));
  }

  Rect _cell(int row, int at, double top) {
    final (many, size) = _grid(row);
    return Offset(label + gap + (at % many) * (size.width + gap),
            top + gap + (at ~/ many) * (size.height + gap)) &
        size;
  }

  /// The place that is meant by a finger at [point]. Never outside.
  (int, int) spot(Offset point) {
    var row = rows.indexWhere((row) => point.dy < row.bottom + between / 2);
    if (row < 0) row = rows.length - 1;
    final (many, size) = _grid(row);
    final column = ((point.dx - label - gap) / (size.width + gap))
        .floor()
        .clamp(0, many - 1);
    final line =
        max(0, (point.dy - rows[row].top - gap) ~/ (size.height + gap));
    return (row, min(line * many + column, _much[row]));
  }
}

/// The tiers and their posters. Whatever changes, everything glides to where
/// it belongs, and makes room for what you hold.
class TierBoard extends StatefulWidget {
  const TierBoard({
    super.key,
    required this.rows,
    required this.labels,
    required this.picks,
    required this.held,
    required this.onDrop,
    required this.onPoster,
    required this.onTier,
    this.scroll,
  });

  final List<List<int>> rows;
  final List<String> labels;
  final Map<int, GridPick> picks;
  final int? held;

  /// Something was put in a tier, in front of a title or at the end.
  final void Function(int id, int row, int? before) onDrop;
  final void Function(int id) onPoster;
  final void Function(int row) onTier;

  /// Follows the finger to the edges.
  final ScrollController? scroll;

  @override
  State<TierBoard> createState() => TierBoardState();
}

class TierBoardState extends State<TierBoard> {
  (int, int)? _hole;
  int? _lifted;
  Offset? _finger;
  Timer? _edge;

  /// Where a poster comes from when it doesn't come from its old place. The
  /// number makes it start over.
  final _from = <int, (int, Rect)>{};
  int _landing = 0;

  @override
  void dispose() {
    _edge?.cancel();
    super.dispose();
  }

  List<List<int>> get _rows => [
        for (final row in widget.rows)
          [
            for (final id in row)
              if (id != _lifted) id,
          ],
      ];

  Rect _here(Rect global) {
    final box = context.findRenderObject()! as RenderBox;
    return box.globalToLocal(global.topLeft) & global.size;
  }

  /// [id] arrives from [global], somewhere on the screen.
  void arrive(int id, Rect global) => _from[id] = (++_landing, _here(global));

  /// Brings a tier on screen, if it isn't already.
  void show(int row) {
    final scroll = widget.scroll;
    if (scroll == null || !scroll.hasClients || !mounted) return;
    final box = context.findRenderObject()! as RenderBox;
    final view =
        scroll.position.context.storageContext.findRenderObject()! as RenderBox;
    final rect = TierLayout(_rows, box.size.width).rows[row];
    final top = view.globalToLocal(box.localToGlobal(rect.topLeft)).dy;
    final by = top < 8
        ? top - 8
        : max(0.0, min(top - 8, top + rect.height + 8 - view.size.height));
    if (by == 0) return;
    scroll.animateTo(
        (scroll.offset + by).clamp(0.0, scroll.position.maxScrollExtent),
        duration: HiemalMotion.large,
        curve: HiemalMotion.enter);
  }

  void _move(Offset global, double width) {
    _finger = global;
    final box = context.findRenderObject()! as RenderBox;
    final spot = TierLayout(_rows, width).spot(box.globalToLocal(global));
    if (spot != _hole) {
      if (spot.$1 != _hole?.$1) HiemalHaptics.change();
      setState(() => _hole = spot);
    }
    _follow(width);
  }

  /// Near an edge the list comes along, faster the longer you stay.
  void _follow(double width) {
    final scroll = widget.scroll, finger = _finger;
    if (scroll == null || !scroll.hasClients || finger == null) return;
    final view =
        scroll.position.context.storageContext.findRenderObject()! as RenderBox;
    final y = view.globalToLocal(finger).dy;
    final way = y < 64 ? -1 : (y > view.size.height - 64 ? 1 : 0);
    if (way == 0) {
      _edge?.cancel();
      _edge = null;
      return;
    }
    if (_edge != null) return;
    var ticks = 0;
    _edge = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (++ticks < 14 || !mounted || !scroll.hasClients) return;
      final to = (scroll.offset + way * min(11, 2 + ticks / 12))
          .clamp(0.0, scroll.position.maxScrollExtent);
      if (to == scroll.offset) return;
      scroll.jumpTo(to);
      if (_finger case final at?) _move(at, width);
    });
  }

  void _stop() {
    _edge?.cancel();
    _edge = null;
    _finger = null;
    _hole = null;
  }

  @override
  Widget build(BuildContext context) {
    const p = HiemalPalette.dark;
    final still = HiemalMotion.reduceMotion(context);
    final time = still ? Duration.zero : HiemalMotion.large;
    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth;
      final layout = TierLayout(_rows, width, hole: _hole);
      final last = max(1, widget.rows.length - 1);
      return DragTarget<int>(
        onMove: (details) =>
            _move(details.offset + TierHand.size.center(Offset.zero), width),
        onLeave: (_) => setState(_stop),
        onAcceptWithDetails: (details) {
          final id = details.data;
          final at = _hole ??
              layout.spot(_here(details.offset & TierHand.size).center);
          final row = _rows[at.$1];
          arrive(id, details.offset & TierHand.size);
          final before = at.$2 < row.length ? row[at.$2] : null;
          setState(() {
            _lifted = null;
            _stop();
          });
          widget.onDrop(id, at.$1, before);
        },
        builder: (context, _, __) => TweenAnimationBuilder<double>(
          tween: Tween(end: layout.height),
          duration: time,
          curve: HiemalMotion.enter,
          builder: (_, height, child) => SizedBox(height: height, child: child),
          child: Stack(clipBehavior: Clip.none, children: [
            for (final (i, rect) in layout.rows.indexed)
              _Glide(
                key: ValueKey('tier $i'),
                to: rect,
                time: time,
                child: _tier(i, i / last, _hole?.$1 == i, p),
              ),
            if (layout.holeAt case final hole?)
              _Glide(
                key: const ValueKey('hole'),
                to: hole,
                time: still ? Duration.zero : HiemalMotion.reveal,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.glacier.withValues(alpha: .07),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                        color: p.glacier.withValues(alpha: .34), width: 1.2),
                  ),
                ),
              ),
            for (final row in widget.rows)
              for (final id in row)
                if (layout.posters[id] ??
                        (id == _lifted ? layout.holeAt ?? Rect.zero : null)
                    case final rect?)
                  _Glide(
                    key: ValueKey((id, _from[id]?.$1)),
                    from: _from[id]?.$2,
                    to: rect,
                    time: time,
                    child: _poster(id, width),
                  ),
          ]),
        ),
      );
    });
  }

  Widget _tier(int i, double part, bool over, HiemalPalette p) {
    final label = widget.labels[i];
    final waits = widget.held != null;
    return Semantics(
      button: true,
      label: 'tier $label',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onTier(i),
        child: AnimatedContainer(
          duration: HiemalMotion.reveal,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: (over
                    ? p.rime
                    : waits
                        ? p.snowbank
                        : p.drift)
                .withValues(alpha: .82),
            borderRadius: BorderRadius.circular(13),
          ),
          alignment: Alignment.centerLeft,
          child: Container(
            width: TierLayout.label,
            height: double.infinity,
            color: Color.lerp(p.glacier, p.rime, part),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            alignment: Alignment.center,
            child: Text(label,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: label.length > 2
                      ? 11
                      : i == 0
                          ? 34
                          : 25,
                  height: 1.15,
                  fontWeight: FontWeight.w700,
                  color: part < .55 ? p.frost : p.glacier,
                )),
          ),
        ),
      ),
    );
  }

  Widget _poster(int id, double width) {
    final pick = widget.picks[id]!;
    final face = TierPoster(pick: pick, on: widget.held == id);
    return LongPressDraggable<int>(
      data: id,
      delay: const Duration(milliseconds: 160),
      hapticFeedbackOnStart: false,
      dragAnchorStrategy: tierAnchor,
      feedback: TierHand(pick: pick),
      childWhenDragging: const SizedBox.expand(),
      onDragStarted: () {
        HiemalHaptics.tap();
        setState(() => _lifted = id);
      },
      onDraggableCanceled: (_, offset) {
        // Dropped on nothing: it flies back.
        arrive(id, offset & TierHand.size);
        setState(() {
          _lifted = null;
          _stop();
        });
      },
      onDragEnd: (_) {
        if (_lifted != null) setState(() => _lifted = null);
      },
      child: Semantics(
        button: true,
        label: pick.title,
        child: GestureDetector(
          onTap: () => widget.onPoster(id),
          // The name is already in the label.
          child: ExcludeSemantics(child: face),
        ),
      ),
    );
  }
}

/// The finger holds it by its lower half, so you still see it.
Offset tierAnchor(Draggable<Object> _, BuildContext __, Offset ___) =>
    Offset(TierHand.size.width / 2, TierHand.size.height * .72);

/// What hangs under the finger.
class TierHand extends StatelessWidget {
  const TierHand({super.key, required this.pick});

  static const size = Size(76, 114);

  final GridPick pick;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: HiemalMotion.reveal,
        curve: Curves.easeOutBack,
        builder: (_, t, child) => Transform.rotate(
          angle: .05 * t,
          child: Transform.scale(scale: .8 + .2 * t, child: child),
        ),
        child: SizedBox.fromSize(size: size, child: TierPoster(pick: pick)),
      );
}

/// Goes to its place, from wherever it is right now.
class _Glide extends StatelessWidget {
  const _Glide(
      {super.key,
      this.from,
      required this.to,
      required this.time,
      required this.child});

  final Rect? from;
  final Rect to;
  final Duration time;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Rect?>(
        tween: RectTween(begin: from, end: to),
        duration: time,
        curve: HiemalMotion.enter,
        builder: (_, rect, child) =>
            Positioned.fromRect(rect: rect!, child: child!),
        child: RepaintBoundary(child: child),
      );
}

class TierPoster extends StatelessWidget {
  const TierPoster({super.key, required this.pick, this.on = false});

  final GridPick pick;
  final bool on;

  @override
  Widget build(BuildContext context) {
    const p = HiemalPalette.dark;
    final named = ColoredBox(
      color: p.snowbank,
      child: Center(
        child: Text(pick.title,
            maxLines: 4,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 8,
                height: 1.2,
                color: p.flurry)),
      ),
    );
    return AnimatedContainer(
      duration: HiemalMotion.reveal,
      curve: HiemalMotion.air,
      transformAlignment: Alignment.center,
      transform: Matrix4.diagonal3Values(on ? 1.07 : 1, on ? 1.07 : 1, 1),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
            color: on ? p.ice : p.ice.withValues(alpha: 0), width: 2.5),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox.expand(
          child: pick.poster == null
              ? named
              : Image(
                  // Straight from memory when it only changes places: no blink.
                  image: ResizeImage(CachedNetworkImageProvider(pick.poster!),
                      width: 240),
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  frameBuilder: (_, child, frame, already) => already
                      ? child
                      : Stack(fit: StackFit.expand, children: [
                          ColoredBox(color: p.snowbank),
                          AnimatedOpacity(
                              opacity: frame == null ? 0 : 1,
                              duration: HiemalMotion.standard,
                              child: child),
                        ]),
                  errorBuilder: (_, __, ___) => named,
                ),
        ),
      ),
    );
  }
}

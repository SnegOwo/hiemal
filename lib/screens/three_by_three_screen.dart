import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:hiemal/api/character_picks.dart';
import 'package:hiemal/api/maluser.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/util/list_status.dart';
import 'package:hiemal/util/share_image.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal/widgets/user/contentlistwidget.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One candidate for a cell.
class GridPick {
  const GridPick(
      {required this.id,
      required this.title,
      this.poster,
      this.mine = 0,
      this.mean = 0,
      this.year,
      this.seen,
      this.kind,
      this.genres = const []});

  final int id;
  final String title;
  final String? poster;
  final int mine;
  final double mean;

  /// When it came out, and when you finished it.
  final int? year, seen;

  /// "TV", "Movie", "Light novel".
  final String? kind;
  final List<String> genres;

  /// "light_novel" is how the sites say it, not how people do.
  static String? _kindOf(String? type) {
    if (type == null || type.isEmpty || type == 'unknown') return null;
    if (const {'tv', 'ova', 'ona'}.contains(type)) return type.toUpperCase();
    final words = type.replaceAll('_', ' ');
    return words[0].toUpperCase() + words.substring(1);
  }

  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'poster': poster, 'mean': mean};

  static GridPick fromJson(Map<String, dynamic> json) => GridPick(
      id: json['id'] as int,
      title: json['title'] as String,
      poster: json['poster'] as String?,
      mean: (json['mean'] as num?)?.toDouble() ?? 0);

  /// Everything seen, best first: your score, then everyone's.
  static List<GridPick> from(Iterable<BaseNode> nodes) {
    final picks = <GridPick>[];
    for (final node in nodes) {
      final content = node.content;
      if (content?.id == null) continue;
      final entry = listStatusOf(node);
      final state = entry?.status;
      if (state == null || state.startsWith('plan_to')) continue;
      picks.add(GridPick(
        id: content!.id!,
        title: getNodeTitle(content),
        poster: content.mainPicture?.large ?? content.mainPicture?.medium,
        mine: entry!.score,
        mean: switch (content) {
              AnimeDetailed() => content.mean,
              MangaDetailed() => content.mean,
              _ => null,
            } ??
            0,
        year: switch (content) {
          AnimeDetailed() =>
            content.startDate?.year ?? content.startSeason?.year,
          MangaDetailed() => content.startDate?.year,
          _ => null,
        },
        seen: entry.finished?.year,
        kind: _kindOf(switch (content) {
          AnimeDetailed() => content.mediaType,
          MangaDetailed() => content.mediaType,
          _ => null,
        }),
        genres: [
          for (final genre in switch (content) {
                AnimeDetailed() => content.genres,
                MangaDetailed() => content.genres,
                _ => null,
              } ??
              const <MalGenre>[])
            if (genre.name case final name?) name,
        ],
      ));
    }
    return picks
      ..sort((a, b) => a.mine != b.mine
          ? b.mine.compareTo(a.mine)
          : b.mean.compareTo(a.mean));
  }
}

/// A 3x3: nine favourites in a grid, the way anime people have always
/// introduced themselves. Shows, manga, or the characters in them. Filled from
/// your scores, then yours to change: drag one onto another to swap them, tap
/// one to choose something else.
class ThreeByThreeScreen extends StatefulWidget {
  const ThreeByThreeScreen(
      {super.key,
      required this.name,
      this.category = 'anime',
      this.load,
      this.cast = CharacterPicks.of,
      this.search = CharacterPicks.search});

  final String name;
  final String category;

  /// Where the list comes from; the signed-in account unless told otherwise.
  final Future<Iterable<BaseNode>> Function(String category)? load;

  /// Who is in these titles, and who is called like this.
  final Future<List<GridPick>> Function(List<GridPick> titles) cast;
  final Future<List<GridPick>> Function(String name) search;

  @override
  State<ThreeByThreeScreen> createState() => _ThreeByThreeScreenState();
}

class _ThreeByThreeScreenState extends State<ThreeByThreeScreen> {
  static const _cells = 9;
  final _card = GlobalKey();
  final _random = Random();
  late String _category = widget.category;
  List<GridPick>? _all;
  List<GridPick> _grid = const [];
  bool _failed = false;
  bool _names = false;
  bool _busy = false;
  // Counts reshuffles, so every tile knows to turn over.
  int _turn = 0;

  static const _people = 'characters';
  bool get _isPeople => _category == _people;
  String get _key => 'three_by_three_$_category';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final category = _category;
    final from = category == _people ? 'anime' : category;
    setState(() {
      _all = null;
      _failed = false;
    });
    try {
      final nodes = widget.load != null
          ? await widget.load!(from)
          : (await MalUser.getAllUserList('@me', from)).data ??
              const <BaseNode>[];
      final titles = GridPick.from(nodes);
      final all =
          category == _people ? await widget.cast(titles) : titles;
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || category != _category) return;
      final kept = prefs.getStringList(_key) ?? const <String>[];
      final byId = {for (final pick in all) '${pick.id}': pick};
      // A character can come from anywhere, so all of it is kept.
      final grid = [
        for (final each in kept)
          if (category == _people)
            GridPick.fromJson(jsonDecode(each) as Map<String, dynamic>)
          else if (byId[each] != null)
            byId[each]!,
      ];
      final there = {for (final pick in grid) pick.id};
      setState(() {
        _all = all;
        _grid = [
          ...grid,
          ...all.where((pick) => !there.contains(pick.id)),
        ].take(_cells).toList();
        _turn++;
      });
    } catch (e) {
      logHiemal(e);
      if (mounted && category == _category) setState(() => _failed = true);
    }
  }

  Future<void> _keep() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, [
      for (final pick in _grid)
        _isPeople ? jsonEncode(pick.toJson()) : '${pick.id}',
    ]);
  }

  void _swap(int from, int to) {
    if (from == to) return;
    HiemalHaptics.change();
    setState(() {
      _grid = [..._grid]
        ..[from] = _grid[to]
        ..[to] = _grid[from];
    });
    _keep();
  }

  /// Nine others you liked about as much.
  void _shuffle() {
    final all = _all!;
    // Everything you scored like the ninth best or better, or 24 to pick from.
    final bar = all[min(_cells, all.length) - 1].mine;
    // Characters have no score of yours: the ones of your best titles it is.
    final loved =
        _isPeople ? 36 : all.where((pick) => pick.mine >= bar).length;
    final pool = all.take(max(loved, 24)).toList()
      ..shuffle(_random);
    HiemalHaptics.change();
    setState(() {
      _grid = pool.take(_cells).toList();
      _turn++;
    });
    _keep();
  }

  Future<void> _choose(int cell) async {
    final picked = await showModalBottomSheet<GridPick>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => TitleChooser(
          all: _all!,
          taken: _grid,
          search: _isPeople ? widget.search : null),
    );
    if (picked == null || !mounted) return;
    final already = _grid.indexWhere((pick) => pick.id == picked.id);
    if (already >= 0) return _swap(cell, already);
    HiemalHaptics.change();
    setState(() => _grid = [..._grid]..[cell] = picked);
    _keep();
  }

  Future<void> _export(bool share) async {
    setState(() => _busy = true);
    await HiemalShareImage.export(_card, name: '3x3_$_category', share: share);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    final all = _all;
    final ready = all != null && all.isNotEmpty;
    return Scaffold(
      backgroundColor: p.frost,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 16, 0),
            child: Row(children: [
              BackButton(color: p.glacier),
              Expanded(
                child: Text('your 3x3',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.8,
                      color: p.glacier,
                    )),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: _kinds(p),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Center(
                child: ready
                    ? FittedBox(
                        child: RepaintBoundary(key: _card, child: _picture()))
                    : _failed || all != null
                        ? Text(
                            _failed
                                ? _isPeople
                                    ? "couldn't find the characters."
                                    : "couldn't load your list."
                                : 'nothing on this list yet.',
                            style: _style(16, FontWeight.w500, p.flurry))
                        : CircularProgressIndicator(
                            strokeWidth: 2, color: p.glacier),
              ),
            ),
          ),
          if (ready) ...[
            Text('drag to swap, tap to change',
                style: _style(13, FontWeight.w500, p.flurry)),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _chip(p, 'names', _names,
                        () => setState(() => _names = !_names)),
                    _chip(p, 'shuffle', false, _shuffle),
                  ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Row(children: [
                Expanded(child: _button(p, 'save', false, () => _export(false))),
                const SizedBox(width: 10),
                Expanded(child: _button(p, 'share', true, () => _export(true))),
              ]),
            ),
          ],
        ]),
      ),
    );
  }

  TextStyle _style(double size, FontWeight weight, Color color) => TextStyle(
      fontFamily: 'Geist',
      fontSize: size,
      height: 1.3,
      fontWeight: weight,
      color: color);

  /// What the nine are. The light goes to the one you tap.
  Widget _kinds(HiemalPalette p) {
    const kinds = ['anime', 'manga', _people];
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration:
          BoxDecoration(color: p.drift, borderRadius: HiemalShape.pill),
      child: Stack(children: [
        AnimatedAlign(
          alignment: Alignment(kinds.indexOf(_category) - 1.0, 0),
          duration: HiemalMotion.reduceMotion(context)
              ? Duration.zero
              : HiemalMotion.large,
          curve: HiemalMotion.enter,
          child: FractionallySizedBox(
            widthFactor: 1 / 3,
            heightFactor: 1,
            child: DecoratedBox(
                decoration: BoxDecoration(
                    color: p.glacier, borderRadius: HiemalShape.pill)),
          ),
        ),
        Row(children: [
          for (final kind in kinds)
            Expanded(
              child: Semantics(
                button: true,
                selected: kind == _category,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (kind == _category) return;
                    HiemalHaptics.tap();
                    _category = kind;
                    _load();
                  },
                  child: Center(
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.15,
                      child: AnimatedDefaultTextStyle(
                        duration: HiemalMotion.standard,
                        style: _style(14, FontWeight.w600,
                            kind == _category ? p.frost : p.glacier),
                        child: Text(kind, maxLines: 1),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ]),
    );
  }

  Widget _chip(HiemalPalette p, String label, bool on, VoidCallback onTap) =>
      HiemalPressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: HiemalMotion.standard,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: on ? p.glacier : p.snowbank,
            borderRadius: HiemalShape.pill,
          ),
          child: Text(label,
              style: _style(14, FontWeight.w600, on ? p.frost : p.glacier)),
        ),
      );

  Widget _button(
          HiemalPalette p, String label, bool strong, VoidCallback onTap) =>
      HiemalPressable(
        onTap: _busy ? null : onTap,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: strong ? p.glacier : p.snowbank,
            borderRadius: HiemalShape.pill,
          ),
          child: Text(label,
              style:
                  _style(16, FontWeight.w700, strong ? p.frost : p.glacier)),
        ),
      );

  // The picture itself: posters edge to edge, one quiet line underneath.
  static const _width = 360.0, _gap = 4.0;
  static const _cellWidth = (_width - _gap * 2) / 3;

  Widget _picture() {
    const p = HiemalPalette.dark;
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: _width,
        color: p.frost,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: _gap, runSpacing: _gap, children: [
            for (var i = 0; i < _grid.length; i++) _cell(i),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
            child: Row(children: [
              Expanded(
                child: Text(widget.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _style(12, FontWeight.w600, p.glacier)),
              ),
              Text('hiemal',
                  style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: p.flurry)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _cell(int i) {
    final tile = _Tile(
      pick: _grid[i],
      turn: _turn,
      delay: i,
      named: _names,
      width: _cellWidth,
    );
    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => details.data != i,
      onAcceptWithDetails: (details) => _swap(details.data, i),
      builder: (context, over, _) => Draggable<int>(
        data: i,
        // The grid is scaled to fit; the lifted poster has to match it.
        feedback: Builder(builder: (context) {
          final box = _card.currentContext?.findRenderObject() as RenderBox?;
          final scale =
              box?.getTransformTo(null).getMaxScaleOnAxis() ?? 1.0;
          return Material(
            color: Colors.transparent,
            child: Transform.rotate(
              angle: .05,
              child: _Tile(
                  pick: _grid[i],
                  turn: 0,
                  delay: 0,
                  named: false,
                  width: _cellWidth * scale * 1.04),
            ),
          );
        }),
        childWhenDragging: Opacity(opacity: .25, child: tile),
        onDragStarted: HiemalHaptics.tap,
        child: Semantics(
          button: true,
          label: _grid[i].title,
          child: GestureDetector(
            onTap: () => _choose(i),
            child: AnimatedScale(
              scale: over.isEmpty ? 1 : .92,
              duration: HiemalMotion.reveal,
              child: tile,
            ),
          ),
        ),
      ),
    );
  }
}

/// A poster that turns over like a card whenever [turn] changes.
class _Tile extends StatefulWidget {
  const _Tile({
    required this.pick,
    required this.turn,
    required this.delay,
    required this.named,
    required this.width,
  });

  final GridPick pick;
  final int turn;
  final int delay;
  final bool named;
  final double width;

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> with SingleTickerProviderStateMixin {
  late final AnimationController _flip =
      AnimationController(vsync: this, duration: _time, value: 1);
  late GridPick _shown = widget.pick;

  Duration get _time => Duration(milliseconds: 520 + widget.delay * 70);

  @override
  void initState() {
    super.initState();
    _flip.addListener(() {
      if (_turned >= .5 && _shown.id != widget.pick.id) {
        setState(() => _shown = widget.pick);
      }
    });
    if (widget.turn > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !HiemalMotion.reduceMotion(context)) {
          _flip.forward(from: 0);
        }
      });
    }
  }

  @override
  void didUpdateWidget(_Tile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.turn != widget.turn && !HiemalMotion.reduceMotion(context)) {
      _flip
        ..duration = _time
        ..forward(from: 0);
    } else if (!_flip.isAnimating) {
      _shown = widget.pick;
    }
  }

  @override
  void dispose() {
    _flip.dispose();
    super.dispose();
  }

  /// 0..1 of the turn, after this tile has waited for the ones before it.
  double get _turned {
    final wait = widget.delay * 70 / _time.inMilliseconds;
    return HiemalMotion.inOut
        .transform(((_flip.value - wait) / (1 - wait)).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    const p = HiemalPalette.dark;
    final height = widget.width * 1.5;
    final blank = ColoredBox(color: p.snowbank);
    final url = _shown.poster;
    final face = SizedBox(
      width: widget.width,
      height: height,
      child: Stack(fit: StackFit.expand, children: [
        url == null
            ? blank
            : CachedNetworkImage(
                imageUrl: url,
                memCacheWidth: 480,
                fit: BoxFit.cover,
                fadeInDuration: HiemalMotion.reveal,
                placeholder: (_, __) => blank,
                errorWidget: (_, __, ___) => blank,
              ),
        if (widget.named)
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              color: p.frost.withValues(alpha: .78),
              padding: const EdgeInsets.fromLTRB(6, 4, 6, 5),
              child: Text(_shown.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 10,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: p.glacier,
                  )),
            ),
          ),
      ]),
    );
    return AnimatedBuilder(
      animation: _flip,
      child: face,
      builder: (context, child) {
        final t = _turned;
        if (t <= 0 || t >= 1) return child!;
        // The second half comes from the other side, so nothing is mirrored.
        final angle = t < .5 ? t * pi : (t - 1) * pi;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, .0014)
            ..rotateY(angle),
          child: child,
        );
      },
    );
  }
}

/// The whole list as posters, with a search field. Pops the one tapped.
class TitleChooser extends StatefulWidget {
  const TitleChooser(
      {super.key, required this.all, this.taken = const [], this.search});

  final List<GridPick> all;
  final List<GridPick> taken;

  /// Looks further than [all], when there is further to look.
  final Future<List<GridPick>> Function(String words)? search;

  @override
  State<TitleChooser> createState() => _TitleChooserState();
}

class _TitleChooserState extends State<TitleChooser> {
  String _query = '';
  Timer? _wait;
  List<GridPick> _found = const [];
  bool _looking = false;

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  void _type(String value) {
    final search = widget.search, words = value.trim();
    _wait?.cancel();
    setState(() {
      _query = value;
      _found = const [];
      _looking = search != null && words.length > 1;
    });
    if (!_looking) return;
    // Asked once you stop, not for every letter.
    _wait = Timer(const Duration(milliseconds: 350), () async {
      List<GridPick> found = const [];
      try {
        found = await search!(words);
      } catch (e) {
        logHiemal(e);
      }
      if (!mounted || _query.trim() != words) return;
      setState(() {
        _found = found;
        _looking = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    final taken = {for (final pick in widget.taken) pick.id};
    final words = _query.toLowerCase().trim();
    final shown = widget.all
        .where((pick) => pick.title.toLowerCase().contains(words))
        .toList();
    final there = {for (final pick in shown) pick.id};
    shown.addAll(_found.where((pick) => there.add(pick.id)));
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .72,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: TextField(
              onChanged: _type,
              style: TextStyle(fontFamily: 'Geist', color: p.glacier),
              decoration: InputDecoration(
                  hintText: widget.search == null
                      ? 'search your list'
                      : 'search any character',
                  prefixIcon: const Icon(Icons.search_rounded)),
            ),
          ),
          Expanded(
            child: shown.isEmpty
                ? Center(
                    child: Text(
                        _looking ? 'looking...' : 'nobody by that name.',
                        style: TextStyle(
                            fontFamily: 'Geist',
                            fontSize: 15,
                            color: p.flurry)))
                : GridView.builder(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 110,
                  childAspectRatio: 2 / 3,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8),
              itemCount: shown.length,
              itemBuilder: (context, i) {
                final pick = shown[i];
                final blank = ColoredBox(color: p.snowbank);
                return HiemalPressable(
                  semanticLabel: pick.title,
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.of(context).pop(pick),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Stack(fit: StackFit.expand, children: [
                      pick.poster == null
                          ? blank
                          : CachedNetworkImage(
                              imageUrl: pick.poster!,
                              memCacheWidth: 300,
                              fit: BoxFit.cover,
                              placeholder: (_, __) => blank,
                              errorWidget: (_, __, ___) => blank,
                            ),
                      if (taken.contains(pick.id))
                        ColoredBox(
                          color: p.frost.withValues(alpha: .6),
                          child: Icon(Icons.check_rounded, color: p.glacier),
                        ),
                    ]),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

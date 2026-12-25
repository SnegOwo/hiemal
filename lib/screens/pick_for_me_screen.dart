import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:hiemal/api/maluser.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal/widgets/user/contentlistwidget.dart';
import 'package:hiemal_commons/hiemal_commons.dart';

/// For when the list is long and nothing on it wins: a reel of everything
/// planned that spins and stops on one. It only ever opens a page, the list
/// itself is never touched.
class PickForMeScreen extends StatefulWidget {
  const PickForMeScreen(
      {super.key, required this.category, this.random, this.load});

  final String category;

  /// Where the list comes from; the signed-in account unless told otherwise.
  final Future<Iterable<BaseNode>> Function()? load;
  final Random? random;

  @override
  State<PickForMeScreen> createState() => _PickForMeScreenState();
}

class _PickForMeScreenState extends State<PickForMeScreen> {
  late final Random _random = widget.random ?? Random();
  final PageController _reel =
      PageController(viewportFraction: .62, initialPage: _middle);
  // Far from both ends, so it can be spun either way for a very long time.
  static const _middle = 100000;

  List<Node>? _titles;
  bool _failed = false;
  bool _spinning = false;
  int _at = _middle;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reel.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final nodes = await (widget.load ?? _planned)();
      final titles = [
        for (final node in nodes)
          if (node.content?.id != null) node.content!,
      ]..shuffle(_random);
      if (!mounted) return;
      setState(() => _titles = titles);
      if (titles.length > 1) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _spin());
      }
    } catch (e) {
      logHiemal(e);
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<Iterable<BaseNode>> _planned() async =>
      (await MalUser.getMyContentList(
        category: widget.category,
        status: widget.category == 'manga' ? 'plan_to_read' : 'plan_to_watch',
        limit: 1000,
        fromCache: true,
      ))
          .data ??
      const [];

  Node _title(int page) => _titles![page % _titles!.length];

  Future<void> _spin() async {
    if (_spinning || !mounted || !_reel.hasClients) return;
    // Never the same one twice in a row.
    final count = _titles!.length;
    final steps = 18 + _random.nextInt(14);
    final target = _at + (steps % count == 0 ? steps + 1 : steps);
    if (HiemalMotion.reduceMotion(context)) {
      _reel.jumpToPage(target);
      return;
    }
    setState(() => _spinning = true);
    await _reel.animateToPage(target,
        duration: const Duration(milliseconds: 3200),
        curve: const Cubic(.12, .72, .08, 1));
    if (!mounted) return;
    HiemalHaptics.change();
    setState(() => _spinning = false);
  }

  void _open() {
    final node = _title(_at);
    onNodeTap(node, widget.category, context);
  }

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    final titles = _titles;
    return Scaffold(
      backgroundColor: p.frost,
      body: SafeArea(
        child: Column(children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
              child: BackButton(color: p.glacier),
            ),
          ),
          if (titles == null || titles.isEmpty)
            Expanded(
              child: Center(
                child: titles == null && !_failed
                    ? CircularProgressIndicator(
                        strokeWidth: 2, color: p.glacier)
                    : Text(
                        _failed
                            ? "couldn't load your list."
                            : 'nothing planned yet.',
                        style: _style(16, FontWeight.w500, p.flurry)),
              ),
            )
          else ...[
            Expanded(child: _posters(p)),
            _words(p),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Row(children: [
                Expanded(
                    child: _button(p, 'spin', false,
                        _spinning || titles.length < 2 ? null : _spin)),
                const SizedBox(width: 10),
                Expanded(
                    child: _button(
                        p, 'this one', true, _spinning ? null : _open)),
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

  Widget _posters(HiemalPalette p) => PageView.builder(
        controller: _reel,
        onPageChanged: (page) {
          HiemalHaptics.select();
          setState(() => _at = page);
        },
        itemBuilder: (context, page) => AnimatedBuilder(
          animation: _reel,
          child: _poster(_title(page), p, page),
          builder: (context, child) {
            final now = _reel.hasClients && _reel.position.haveDimensions
                ? _reel.page!
                : _reel.initialPage.toDouble();
            final off = (page - now).clamp(-1.5, 1.5);
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, .0012)
                ..rotateY(-off * .55),
              child: Transform.scale(
                scale: 1 - .16 * off.abs(),
                child: Opacity(
                    opacity: (1 - .5 * off.abs()).clamp(0.0, 1.0),
                    child: child),
              ),
            );
          },
        ),
      );

  Widget _poster(Node node, HiemalPalette p, int page) {
    final url = node.mainPicture?.large ?? node.mainPicture?.medium;
    final blank = ColoredBox(color: p.snowbank);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: AspectRatio(
          aspectRatio: 2 / 3,
          child: HiemalPressable(
            borderRadius: HiemalShape.poster,
            semanticLabel: node.title,
            onTap: () => page == _at
                ? (_spinning ? null : _open())
                : _reel.animateToPage(page,
                    duration: HiemalMotion.large, curve: HiemalMotion.air),
            child: ClipRRect(
              borderRadius: HiemalShape.poster,
              child: url == null
                  ? blank
                  : CachedNetworkImage(
                      imageUrl: url,
                      memCacheWidth: 640,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => blank,
                      errorWidget: (_, __, ___) => blank,
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _words(HiemalPalette p) {
    final node = _title(_at);
    // Two lines are always kept, so the poster above never jumps.
    return AnimatedOpacity(
      opacity: _spinning ? 0 : 1,
      duration: HiemalMotion.reveal,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(28, 18, 28, 0),
        child: Column(children: [
          SizedBox(
            height: MediaQuery.textScalerOf(context).scale(22) * 1.2 * 2 + 2,
            child: Center(
              child: Text(getNodeTitle(node),
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: _style(22, FontWeight.w700, p.glacier)
                      .copyWith(height: 1.2)),
            ),
          ),
          const SizedBox(height: 4),
          Text(_facts(node),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _style(14, FontWeight.w500, p.flurry)),
        ]),
      ),
    );
  }

  String _facts(Node node) => switch (node) {
        AnimeDetailed() => [
            if ((node.numEpisodes ?? 0) > 0) '${node.numEpisodes} episodes',
            if ((node.mean ?? 0) > 0) node.mean!.toStringAsFixed(2),
            ...?node.genres?.take(2).map((g) => g.name?.toLowerCase()),
          ],
        MangaDetailed() => [
            if ((node.numChapters ?? 0) > 0) '${node.numChapters} chapters',
            if ((node.mean ?? 0) > 0) node.mean!.toStringAsFixed(2),
            ...?node.genres?.take(2).map((g) => g.name?.toLowerCase()),
          ],
        _ => const <String?>[],
      }
          .whereType<String>()
          .join('  \u00b7  ');

  Widget _button(
          HiemalPalette p, String label, bool strong, VoidCallback? onTap) =>
      HiemalPressable(
        onTap: onTap,
        child: AnimatedOpacity(
          opacity: onTap == null ? .4 : 1,
          duration: HiemalMotion.reveal,
          child: Container(
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: strong ? p.glacier : p.snowbank,
              borderRadius: HiemalShape.pill,
            ),
            child: Text(label,
                style: _style(
                    16, FontWeight.w700, strong ? p.frost : p.glacier)),
          ),
        ),
      );
}

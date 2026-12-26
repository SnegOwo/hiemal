import 'dart:convert';
import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:hiemal/api/maluser.dart';
import 'package:hiemal/screens/three_by_three_screen.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/util/share_image.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One row of a tier list.
class Tier {
  Tier(this.label, [Iterable<int> ids = const []]) : ids = [...ids];

  String label;
  final List<int> ids;
}

/// A tier list, as it is kept on the phone.
class TierList {
  TierList(this.name, this.tiers);

  factory TierList.fromJson(Map<String, dynamic> json) => TierList(
        json['name'] as String,
        [
          for (final tier in json['tiers'] as List)
            Tier(tier['label'] as String, (tier['ids'] as List).cast<int>()),
        ],
      );

  /// A first version from your scores: a tier for every point, the best first.
  factory TierList.from(String name, List<GridPick> all) {
    final tiers = [for (final label in _labels) Tier(label)];
    for (final pick in all) {
      if (pick.mine < 1) continue;
      final at = min(10 - pick.mine, tiers.length - 1), ids = tiers[at].ids;
      // Two lines each. The rest waits below, so it stays a picture.
      if (ids.length < (at == 0 ? 8 : 12)) ids.add(pick.id);
    }
    return TierList(name, tiers);
  }

  static const _labels = ['S', 'A', 'B', 'C', 'D'];

  String name;
  final List<Tier> tiers;

  Map<String, dynamic> toJson() => {
        'name': name,
        'tiers': [
          for (final tier in tiers) {'label': tier.label, 'ids': tier.ids},
        ],
      };

  Set<int> get ranked => {for (final tier in tiers) ...tier.ids};

  /// Puts a title into [tier], in front of [before] or at the end. No tier
  /// takes it out.
  void move(int id, Tier? tier, {int? before}) {
    if (id == before) return;
    for (final each in tiers) {
      each.ids.remove(id);
    }
    if (tier == null) return;
    final at = before == null ? -1 : tier.ids.indexOf(before);
    tier.ids.insert(at < 0 ? tier.ids.length : at, id);
  }
}

/// Your own tier lists, made of what you have seen. Drag a poster into a tier,
/// or tap it and then the tier.
class TierListScreen extends StatefulWidget {
  const TierListScreen(
      {super.key, this.name = '', this.category = 'anime', this.load});

  final String name;
  final String category;

  /// Where the list comes from; the signed-in account unless told otherwise.
  final Future<Iterable<BaseNode>> Function(String category)? load;

  @override
  State<TierListScreen> createState() => _TierListScreenState();
}

class _TierListScreenState extends State<TierListScreen> {
  static const _mostTiers = 8;
  final _card = GlobalKey();
  late String _category = widget.category;
  List<GridPick>? _all;
  Map<int, GridPick> _byId = const {};
  List<TierList> _lists = [];
  int _open = 0;
  int? _held;
  bool _failed = false;
  bool _busy = false;
  String _query = '';
  late String _name = widget.name;

  String get _key => 'tier_lists_$_category';
  TierList get _list => _lists[_open];

  @override
  void initState() {
    super.initState();
    _load();
    if (_name.isEmpty && widget.load == null) _whoAmI();
  }

  /// From the settings nobody says whose lists these are.
  Future<void> _whoAmI() async {
    try {
      final me = await MalUser.getUserInfo(fromCache: true);
      if (mounted) setState(() => _name = me.name ?? '');
    } catch (e) {
      logHiemal(e);
    }
  }

  Future<void> _load() async {
    final category = _category;
    setState(() {
      _all = null;
      _failed = false;
      _held = null;
      _query = '';
    });
    try {
      final nodes = widget.load != null
          ? await widget.load!(category)
          : (await MalUser.getAllUserList('@me', category)).data ??
              const <BaseNode>[];
      final all = GridPick.from(nodes);
      final prefs = await SharedPreferences.getInstance();
      var lists = <TierList>[];
      try {
        lists = [
          for (final json in jsonDecode(prefs.getString(_key) ?? '[]') as List)
            TierList.fromJson(json as Map<String, dynamic>),
        ];
      } catch (e) {
        logHiemal(e);
      }
      if (!mounted || category != _category) return;
      setState(() {
        _all = all;
        _byId = {for (final pick in all) pick.id: pick};
        _lists = lists.isEmpty ? [_fresh(all)] : lists;
        _open = 0;
      });
    } catch (e) {
      logHiemal(e);
      if (mounted && category == _category) setState(() => _failed = true);
    }
  }

  TierList _fresh(List<GridPick> all) =>
      TierList.from('my $_category tier list', all);

  /// Every change goes through here, so none is forgotten.
  void _change(VoidCallback change) {
    HiemalHaptics.change();
    setState(change);
    SharedPreferences.getInstance().then((prefs) => prefs.setString(
        _key, jsonEncode([for (final list in _lists) list.toJson()])));
  }

  void _put(int id, Tier? tier, {int? before}) => _change(() {
        _list.move(id, tier, before: before);
        _held = null;
      });

  Future<void> _export(bool share) async {
    setState(() {
      _busy = true;
      _held = null;
    });
    await WidgetsBinding.instance.endOfFrame;
    await HiemalShareImage.export(_card,
        name: 'tier_list_$_category', share: share);
    if (mounted) setState(() => _busy = false);
  }

  /// A small question. Null when it was closed, '' for the [remove] button.
  Future<String?> _ask(String title, String text, int most,
      {String? remove}) async {
    final p = HiemalPalette.of(context);
    var answer = text;
    return showDialog<String>(
      context: context,
      builder: (context) {
        void done() => Navigator.of(context)
            .pop(answer.trim().isEmpty ? null : answer.trim());
        return AlertDialog(
          backgroundColor: p.drift,
          title: Text(title, style: _style(18, FontWeight.w700, p.glacier)),
          content: TextFormField(
            initialValue: text,
            autofocus: true,
            onChanged: (value) => answer = value,
            maxLength: most,
            style: _style(16, FontWeight.w500, p.glacier),
            onFieldSubmitted: (_) => done(),
          ),
          actions: [
            if (remove != null)
              TextButton(
                  onPressed: () => Navigator.of(context).pop(''),
                  child: Text(remove)),
            TextButton(onPressed: done, child: const Text('done')),
          ],
        );
      },
    );
  }

  Future<void> _editTier(Tier tier) async {
    final label = await _ask('this tier', tier.label, 14,
        remove: _list.tiers.length > 1 ? 'remove it' : null);
    if (label == null || !mounted) return;
    _change(
        () => label.isEmpty ? _list.tiers.remove(tier) : tier.label = label);
  }

  Future<void> _rename() async {
    final name = await _ask('name it', _list.name, 40);
    if (name == null || name.isEmpty || !mounted) return;
    _change(() => _list.name = name);
  }

  Future<void> _pickList() async {
    final p = HiemalPalette.of(context);
    // An index, -1 for a new one, or -2 - index to delete.
    final picked = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
          children: [
            for (final (i, list) in _lists.indexed)
              ListTile(
                title: Text(list.name,
                    style: _style(16, FontWeight.w600, p.glacier)),
                subtitle: Text('${list.ranked.length} ranked',
                    style: _style(13, FontWeight.w500, p.flurry)),
                onTap: () => Navigator.of(context).pop(i),
                trailing: _lists.length == 1
                    ? null
                    : IconButton(
                        tooltip: 'delete',
                        icon: Icon(Icons.close_rounded, color: p.flurry),
                        onPressed: () => Navigator.of(context).pop(-2 - i)),
              ),
            ListTile(
              leading: Icon(Icons.add_rounded, color: p.glacier),
              title: Text('new tier list',
                  style: _style(16, FontWeight.w600, p.glacier)),
              onTap: () => Navigator.of(context).pop(-1),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    if (picked >= 0) return setState(() => _open = picked);
    if (picked == -1) {
      _change(() {
        _lists.add(TierList('tier list ${_lists.length + 1}',
            [for (final label in TierList._labels) Tier(label)]));
        _open = _lists.length - 1;
      });
      return _rename();
    }
    final gone = -2 - picked;
    _change(() {
      _lists.removeAt(gone);
      _open = min(_open > gone ? _open - 1 : _open, _lists.length - 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    final all = _all;
    final ready = all != null && all.isNotEmpty;
    return Scaffold(
      backgroundColor: p.frost,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 12, 0),
            child: Row(children: [
              BackButton(color: p.glacier),
              Expanded(
                child: Text('your tier lists',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.8,
                      color: p.glacier,
                    )),
              ),
              if (ready)
                IconButton(
                  tooltip: 'your tier lists',
                  icon: Icon(Icons.layers_outlined, color: p.glacier),
                  onPressed: _pickList,
                ),
            ]),
          ),
          Expanded(
            child: ready
                ? SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: Column(children: [
                      RepaintBoundary(key: _card, child: _picture()),
                      const SizedBox(height: 12),
                      Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            _chip(p, _category == 'anime' ? 'manga' : 'anime',
                                () {
                              _category =
                                  _category == 'anime' ? 'manga' : 'anime';
                              _load();
                            }),
                            _chip(p, 'from my scores', _fill),
                            if (_list.tiers.length < _mostTiers)
                              _chip(
                                  p,
                                  'add a tier',
                                  () => _change(
                                      () => _list.tiers.add(Tier('?')))),
                          ]),
                    ]),
                  )
                : Center(
                    child: _failed || all != null
                        ? Text(
                            _failed
                                ? "couldn't load your list."
                                : 'nothing on this list yet.',
                            style: _style(16, FontWeight.w500, p.flurry))
                        : CircularProgressIndicator(
                            strokeWidth: 2, color: p.glacier),
                  ),
          ),
          if (ready) ...[
            _pool(p, all),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Row(children: [
                Expanded(
                    child: _button(p, 'save', false, () => _export(false))),
                const SizedBox(width: 10),
                Expanded(child: _button(p, 'share', true, () => _export(true))),
              ]),
            ),
          ],
        ]),
      ),
    );
  }

  /// Starts over from the scores. One tap brings back what was there.
  void _fill() {
    final before = jsonEncode(_list.toJson());
    _change(() {
      _lists[_open] = TierList.from(_list.name, _all!);
      _held = null;
    });
    final at = _open;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        // Above what lies below, or it covers save and share.
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 244),
        content: const Text('filled from your scores'),
        action: SnackBarAction(
            label: 'undo',
            onPressed: () {
              if (!mounted || at >= _lists.length) return;
              _change(() => _lists[at] = TierList.fromJson(
                  jsonDecode(before) as Map<String, dynamic>));
            }),
      ));
  }

  TextStyle _style(double size, FontWeight weight, Color color) => TextStyle(
      fontFamily: 'Geist',
      fontSize: size,
      height: 1.3,
      fontWeight: weight,
      color: color);

  Widget _chip(HiemalPalette p, String label, VoidCallback onTap) =>
      HiemalPressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration:
              BoxDecoration(color: p.snowbank, borderRadius: HiemalShape.pill),
          child: Text(label, style: _style(14, FontWeight.w600, p.glacier)),
        ),
      );

  Widget _button(
          HiemalPalette p, String label, bool strong, VoidCallback onTap) =>
      HiemalPressable(
        onTap: _busy ? null : onTap,
        child: Container(
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: strong ? p.glacier : p.snowbank,
            borderRadius: HiemalShape.pill,
          ),
          child: Text(label,
              style: _style(16, FontWeight.w700, strong ? p.frost : p.glacier)),
        ),
      );

  // The picture itself. Always dark. The only colour comes from the posters:
  // the best one glows behind the name.
  static const _gap = 4.0, _label = 50.0, _edge = 14.0;

  Widget _picture() {
    const p = HiemalPalette.dark;
    final best = [
      for (final tier in _list.tiers)
        for (final id in tier.ids)
          if (_byId[id]?.poster case final poster?) poster,
    ].firstOrNull;
    final many = _list.ranked.where(_byId.containsKey).length;
    final shown = [
      for (final (i, tier) in _list.tiers.indexed)
        // Nobody has to see the empty ones.
        if (!_busy || tier.ids.any(_byId.containsKey)) (i, tier),
    ];
    return MediaQuery.withNoTextScaling(
      child: Container(
        clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(color: p.frost),
        child: Stack(children: [
          if (best != null)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 300,
              // A blur does not stop where its picture ends.
              child: ClipRect(
                  child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xB3000000), Color(0x00000000)],
                ).createShader,
                child: ColorFiltered(
                  // Louder, or a pale poster makes a grey glow.
                  colorFilter: const ColorFilter.matrix([
                    1.63, -.57, -.06, 0, 0, //
                    -.17, 1.23, -.06, 0, 0, //
                    -.17, -.57, 1.74, 0, 0, //
                    0, 0, 0, 1, 0,
                  ]),
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(
                        sigmaX: 38, sigmaY: 38, tileMode: TileMode.mirror),
                    child: CachedNetworkImage(
                      imageUrl: best,
                      memCacheWidth: 240,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => const SizedBox(),
                    ),
                  ),
                ),
              )),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(_edge, 20, _edge, 14),
            child: Column(children: [
              Semantics(
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _rename,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(_list.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 30,
                                height: 1.08,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -1.3,
                                color: p.glacier,
                              )),
                          const SizedBox(height: 7),
                          Text(
                              [
                                if (_name.isNotEmpty) 'by $_name',
                                '$many $_category',
                              ].join('  ·  '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _style(13, FontWeight.w600,
                                  p.glacier.withValues(alpha: .72))),
                        ]),
                  ),
                ),
              ),
              for (final (at, (i, tier)) in shown.indexed) ...[
                if (at > 0) const SizedBox(height: 6),
                _row(i, tier),
              ],
              const SizedBox(height: 14),
              _signature(p),
            ]),
          ),
        ]),
      ),
    );
  }

  /// Whoever gets the picture should know where it was made.
  Widget _signature(HiemalPalette p) => Row(children: [
        Container(
          width: 32,
          height: 32,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: p.rimeStrong),
          ),
          child: Transform.scale(
            scale: 1.35,
            child: Image.asset('assets/images/hiemal_logo.png',
                cacheWidth: 200, excludeFromSemantics: true),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('made with hiemal',
                maxLines: 1,
                style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13.5,
                    height: 1.2,
                    letterSpacing: -.3,
                    fontWeight: FontWeight.w700,
                    color: p.glacier)),
            Text('make yours, it\'s free',
                maxLines: 1, style: _style(11, FontWeight.w500, p.flurry)),
          ]),
        ),
        Text('hiemal.vercel.app',
            style: _style(11.5, FontWeight.w600, p.glacier)),
      ]);

  Widget _row(int i, Tier tier) {
    const p = HiemalPalette.dark;
    final part = _list.tiers.length < 2 ? 0.0 : i / (_list.tiers.length - 1);
    final shade = Color.lerp(p.glacier, p.rime, part)!;
    final ink = part < .55 ? p.frost : p.glacier;
    final waiting = _held != null;
    final width = _posterWidth(i);
    return DragTarget<int>(
      onAcceptWithDetails: (details) => _put(details.data, tier),
      builder: (context, over, _) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: waiting ? () => _put(_held!, tier) : null,
        child: AnimatedContainer(
          duration: HiemalMotion.micro,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: (over.isNotEmpty || waiting ? p.rime : p.drift)
                .withValues(alpha: .82),
            borderRadius: BorderRadius.circular(13),
          ),
          child: IntrinsicHeight(
            child:
                Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Semantics(
                button: true,
                label: 'tier ${tier.label}',
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: waiting
                      ? () => _put(_held!, tier)
                      : () => _editTier(tier),
                  child: Container(
                    width: _label,
                    color: shade,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    child: Text(tier.label,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: tier.label.length > 2
                              ? 11
                              : i == 0
                                  ? 34
                                  : 25,
                          height: 1.15,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        )),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(_gap),
                  // IntrinsicHeight can't ask a LayoutBuilder, so the width of
                  // a poster comes from the screen.
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: width * 1.5),
                    child: Wrap(spacing: _gap, runSpacing: _gap, children: [
                      for (final id in tier.ids)
                        if (_byId[id] case final pick?)
                          _poster(pick, width, tier: tier),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  /// The best ones are the biggest.
  double _posterWidth(int tier) {
    final room =
        MediaQuery.sizeOf(context).width - 32 - _edge * 2 - _label - _gap * 2;
    final many = max(tier == 0 ? 4 : 6, (room / (tier == 0 ? 88 : 64)).floor());
    return ((room - _gap * (many - 1)) / many * 10).floorToDouble() / 10;
  }

  /// In a tier it can be dropped on, to go in front of it.
  Widget _poster(GridPick pick, double width, {Tier? tier}) {
    final face = _Poster(pick: pick, width: width, on: _held == pick.id);
    final feedback = Material(
      color: Colors.transparent,
      child: Transform.rotate(
          angle: .06, child: _Poster(pick: pick, width: width * 1.2)),
    );
    final tap = Semantics(
      button: true,
      label: pick.title,
      child: GestureDetector(
        onTap: () {
          final held = _held;
          if (held != null && held != pick.id && tier != null) {
            return _put(held, tier, before: pick.id);
          }
          HiemalHaptics.tap();
          setState(() => _held = held == pick.id ? null : pick.id);
        },
        // The name is already in the label.
        child: ExcludeSemantics(child: face),
      ),
    );
    final away = Opacity(opacity: .25, child: face);
    if (tier == null) {
      // The line below scrolls sideways, so up is always a drag.
      return Draggable<int>(
        data: pick.id,
        affinity: Axis.vertical,
        feedback: feedback,
        childWhenDragging: away,
        onDragStarted: _lift,
        child: tap,
      );
    }
    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => details.data != pick.id,
      onAcceptWithDetails: (details) =>
          _put(details.data, tier, before: pick.id),
      builder: (context, over, _) => LongPressDraggable<int>(
        data: pick.id,
        delay: const Duration(milliseconds: 180),
        hapticFeedbackOnStart: false,
        feedback: feedback,
        childWhenDragging: away,
        onDragStarted: _lift,
        child: AnimatedScale(
          scale: over.isEmpty ? 1 : .86,
          duration: HiemalMotion.reveal,
          child: tap,
        ),
      ),
    );
  }

  void _lift() {
    HiemalHaptics.tap();
    if (_held != null) setState(() => _held = null);
  }

  /// Everything that has no place yet. Dropping something here takes it out.
  Widget _pool(HiemalPalette p, List<GridPick> all) {
    final ranked = _list.ranked;
    final words = _query.toLowerCase().trim();
    final rest = [
      for (final pick in all)
        if (!ranked.contains(pick.id) &&
            pick.title.toLowerCase().contains(words))
          pick,
    ];
    final held = _byId[_held];
    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => ranked.contains(details.data),
      onAcceptWithDetails: (details) => _put(details.data, null),
      builder: (context, over, _) => AnimatedContainer(
        duration: HiemalMotion.micro,
        decoration: BoxDecoration(
          color: over.isEmpty ? p.drift : p.rime,
          border: Border(top: BorderSide(color: p.rime)),
        ),
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 10),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: held != null
                  ? Row(children: [
                      Expanded(
                        child: Text('now tap a tier for ${held.title}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _style(14, FontWeight.w600, p.glacier)),
                      ),
                      if (ranked.contains(held.id))
                        TextButton(
                            onPressed: () => _put(held.id, null),
                            child: const Text('take out')),
                    ])
                  : TextField(
                      onChanged: (value) => setState(() => _query = value),
                      style: _style(15, FontWeight.w500, p.glacier),
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        hintText: 'drag up, or tap. search here',
                        hintStyle: _style(15, FontWeight.w500, p.flurry),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 87,
            child: rest.isEmpty
                ? Center(
                    child: Text(
                        words.isEmpty
                            ? 'everything has a place.'
                            : 'nothing by that name.',
                        style: _style(14, FontWeight.w500, p.flurry)))
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: rest.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (_, i) => _poster(rest[i], 58),
                  ),
          ),
        ]),
      ),
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster({required this.pick, required this.width, this.on = false});

  final GridPick pick;
  final double width;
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
      duration: HiemalMotion.micro,
      width: width,
      height: width * 1.5,
      foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          border: on ? Border.all(color: p.ice, width: 2.5) : null),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: pick.poster == null
            ? named
            : CachedNetworkImage(
                imageUrl: pick.poster!,
                memCacheWidth: 240,
                fit: BoxFit.cover,
                fadeInDuration: HiemalMotion.reveal,
                placeholder: (_, __) => ColoredBox(color: p.snowbank),
                errorWidget: (_, __, ___) => named,
              ),
      ),
    );
  }
}

/// The way in, on your own profile.
class TierListDoor extends StatelessWidget {
  const TierListDoor({super.key, required this.name, this.category = 'anime'});

  final String name;
  final String category;

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    return HiemalPressable(
      borderRadius: HiemalShape.card,
      semanticLabel: 'make a tier list',
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => TierListScreen(name: name, category: category))),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 16, 14),
        decoration: BoxDecoration(
          color: p.drift,
          borderRadius: HiemalShape.card,
          border: Border.all(color: p.rime),
        ),
        child: Row(children: [
          SizedBox(
            width: 30,
            height: 42,
            child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, long) in const [18.0, 11.0, 15.0].indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(children: [
                        for (final (width, color) in [
                          (8.0, i == 0 ? p.glacier : p.flurry),
                          (long, p.rimeStrong),
                        ])
                          Container(
                            width: width,
                            height: 9,
                            margin: const EdgeInsets.only(right: 2),
                            decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(2)),
                          ),
                      ]),
                    ),
                ]),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text('make a tier list',
                style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.3,
                  color: p.glacier,
                )),
          ),
          Icon(Icons.chevron_right_rounded, size: 22, color: p.flurry),
        ]),
      ),
    );
  }
}

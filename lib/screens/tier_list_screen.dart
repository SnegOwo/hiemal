import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:hiemal/api/maluser.dart';
import 'package:hiemal/screens/three_by_three_screen.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/util/share_image.dart';
import 'package:hiemal/widgets/hiemal/dither.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal/widgets/user/tier_board.dart';
import 'package:hiemal/widgets/user/tier_filter.dart';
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
  TierList(this.name, this.tiers, {this.only = const TierFilter()});

  factory TierList.fromJson(Map<String, dynamic> json) => TierList(
        json['name'] as String,
        [
          for (final tier in json['tiers'] as List)
            Tier(tier['label'] as String, (tier['ids'] as List).cast<int>()),
        ],
        only: TierFilter.fromJson(json['only']),
      );

  /// A first version from your scores: a tier for every point, the best first.
  /// Fewer tiers than points: the last one takes the rest.
  factory TierList.from(String name, List<GridPick> all,
      [List<String> labels = _labels]) {
    final list = TierList(name, [for (final label in labels) Tier(label)]);
    return list..score(all);
  }

  /// Puts these where your scores say, behind what is there already.
  void score(Iterable<GridPick> picks) {
    final many = List.filled(tiers.length, 0);
    for (final pick in picks) {
      if (pick.mine < 1) continue;
      final at = min(10 - pick.mine, tiers.length - 1);
      // Two lines each. The rest waits below, so it stays a picture.
      if (many[at]++ < (at == 0 ? 8 : 12)) tiers[at].ids.add(pick.id);
    }
  }

  static const _labels = ['S', 'A', 'B', 'C', 'D'];

  String name;
  final List<Tier> tiers;

  /// What it is about. The others keep their place, they are only not shown.
  TierFilter only;

  Map<String, dynamic> toJson() => {
        'name': name,
        'tiers': [
          for (final tier in tiers) {'label': tier.label, 'ids': tier.ids},
        ],
        if (!only.isEmpty) 'only': only.toJson(),
      };

  /// Other names for the same order. What was in a tier that is gone now goes
  /// to the last one, so no title loses its place.
  void rename(List<String> labels) {
    for (final (i, label) in labels.indexed) {
      i < tiers.length ? tiers[i].label = label : tiers.add(Tier(label));
    }
    for (final tier in tiers.skip(labels.length)) {
      tiers[labels.length - 1].ids.addAll(tier.ids);
    }
    tiers.length = labels.length;
  }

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
  static const _mostTiers = 10;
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
  final _scroll = ScrollController();
  final _pool = ScrollController();
  final _board = GlobalKey<TierBoardState>();
  final _faces = <int, GlobalKey>{};

  /// The posters below close up from here on, each time once.
  (int, int, double) _closing = (0, 1 << 30, 0);

  String get _key => 'tier_lists_$_category';
  TierList get _list => _lists[_open];

  bool _shown(int id) {
    final pick = _byId[id];
    return pick != null && _list.only.fits(pick);
  }

  @override
  void initState() {
    super.initState();
    _load();
    if (_name.isEmpty && widget.load == null) _whoAmI();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _pool.dispose();
    super.dispose();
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

  static const _scales = {
    'S to D': TierList._labels,
    'S to F': ['S', 'A', 'B', 'C', 'D', 'E', 'F'],
    '10 to 1': ['10', '9', '8', '7', '6', '5', '4', '3', '2', '1'],
    'in words': ['peak', 'good', 'fine', 'mid', 'nope'],
  };

  /// Every tier of this list: names, order, more, fewer.
  Future<void> _editTiers() async {
    final p = HiemalPalette.of(context);
    final past = <String>[];
    setState(() => _held = null);
    await showModalBottomSheet<void>(
      context: context,
      // There is always something left to tap, to close it.
      constraints:
          BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .86),
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(builder: (context, redraw) {
        void edit(VoidCallback change) {
          past.add(jsonEncode(_list.toJson()));
          _change(change);
          redraw(() {});
        }

        final tiers = _list.tiers;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 10, 8),
                child: SizedBox(
                  height: 44,
                  child: Row(children: [
                    Expanded(
                        child: Text('your tiers',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 22,
                                letterSpacing: -.8,
                                fontWeight: FontWeight.w700,
                                color: p.glacier))),
                    if (past.isNotEmpty)
                      TextButton(
                          onPressed: () {
                            _change(() => _lists[_open] = TierList.fromJson(
                                jsonDecode(past.removeLast())
                                    as Map<String, dynamic>));
                            redraw(() {});
                          },
                          child: const Text('undo')),
                  ]),
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Row(children: [
                  for (final MapEntry(:key, :value) in _scales.entries)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child:
                          _chip(p, key, () => edit(() => _list.rename(value))),
                    ),
                ]),
              ),
              Flexible(
                child: ReorderableListView.builder(
                  shrinkWrap: true,
                  buildDefaultDragHandles: false,
                  padding: const EdgeInsets.fromLTRB(12, 0, 8, 0),
                  itemCount: tiers.length,
                  proxyDecorator: (child, _, __) => Material(
                      color: p.snowbank,
                      borderRadius: HiemalShape.card,
                      child: child),
                  onReorderItem: (from, to) =>
                      edit(() => tiers.insert(to, tiers.removeAt(from))),
                  itemBuilder: (context, i) => _tierRow(p, i, edit),
                ),
              ),
              if (tiers.length < _mostTiers)
                ListTile(
                  leading: SizedBox(
                      width: 44,
                      child: Icon(Icons.add_rounded, color: p.glacier)),
                  title: Text('add a tier',
                      style: _style(16, FontWeight.w600, p.glacier)),
                  onTap: () async {
                    final label = await _ask('call it', '', 14);
                    if (label == null || !context.mounted) return;
                    edit(() => tiers.add(Tier(label)));
                  },
                ),
              const SizedBox(height: 10),
            ],
          ),
        );
      }),
    );
  }

  Widget _tierRow(
      HiemalPalette p, int i, void Function(VoidCallback change) edit) {
    const dark = HiemalPalette.dark;
    final tiers = _list.tiers, tier = tiers[i];
    final part = i / max(1, tiers.length - 1);
    final many = tier.ids.where(_byId.containsKey).length;
    return Material(
      key: ObjectKey(tier),
      type: MaterialType.transparency,
      child: ListTile(
        contentPadding: const EdgeInsets.only(left: 4),
        leading: Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
              color: Color.lerp(dark.glacier, dark.rime, part),
              borderRadius: BorderRadius.circular(12)),
          child: ExcludeSemantics(
            child: MediaQuery.withNoTextScaling(
              child: Text(tier.label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: tier.label.length > 2 ? 10 : 19,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      color: part < .55 ? dark.frost : dark.glacier)),
            ),
          ),
        ),
        title: Text(tier.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _style(16, FontWeight.w600, p.glacier)),
        subtitle: Text(many == 0 ? 'empty' : '$many in it',
            style: _style(13, FontWeight.w500, p.flurry)),
        onTap: () async {
          final label = await _ask('call it', tier.label, 14);
          if (label == null || !mounted) return;
          edit(() => tier.label = label);
        },
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (tiers.length > 1)
            IconButton(
                tooltip: 'remove ${tier.label}',
                icon: Icon(Icons.close_rounded, color: p.flurry),
                onPressed: () => edit(() => tiers.remove(tier))),
          ReorderableDragStartListener(
            index: i,
            child: Semantics(
              container: true,
              label: 'move ${tier.label}',
              child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Icon(Icons.drag_handle_rounded, color: p.flurry)),
            ),
          ),
        ]),
      ),
    );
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
              if (ready) ...[
                IconButton(
                  tooltip: 'your tier lists',
                  icon: Icon(Icons.layers_outlined, color: p.glacier),
                  onPressed: _pickList,
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'save',
                  icon: Icon(Icons.download_rounded, color: p.glacier),
                  onPressed: _busy ? null : () => _export(false),
                ),
                const SizedBox(width: 4),
                HiemalPressable(
                  semanticLabel: 'share',
                  onTap: _busy ? null : () => _export(true),
                  child: Container(
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: p.glacier, borderRadius: HiemalShape.pill),
                    child: ExcludeSemantics(
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.2,
                        child: Text('share',
                            style: _style(15, FontWeight.w700, p.frost)),
                      ),
                    ),
                  ),
                ),
              ],
            ]),
          ),
          Expanded(
            child: ready
                ? SingleChildScrollView(
                    controller: _scroll,
                    padding: const EdgeInsets.only(top: 6, bottom: 18),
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
                            _chip(p, 'edit tiers', _editTiers),
                            _chip(p, 'from my scores', _fill),
                            if (_list.ranked.any(_shown))
                              _chip(p, 'empty it', _empty),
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
            _below(p, all),
          ],
        ]),
      ),
    );
  }

  /// Only what you see: the rest of the list is not what you are looking at.
  void _fill() => _redo('filled from your scores', () {
        _clear();
        _list.score(_all!.where(_list.only.fits));
      });

  void _empty() => _redo('empty. the tiers stay', _clear);

  void _clear() {
    for (final tier in _list.tiers) {
      tier.ids.removeWhere(_shown);
    }
  }

  Future<void> _about() {
    setState(() => _held = null);
    return chooseTierFilter(context,
        all: _all!,
        now: _list.only,
        onChange: (only) => _change(() => _list.only = only));
  }

  /// Starts over. One tap brings back what was there.
  void _redo(String said, VoidCallback change) {
    final before = jsonEncode(_list.toJson());
    _change(() {
      change();
      _held = null;
    });
    final at = _open;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        // Above what lies below, or it covers save and share.
        behavior: SnackBarBehavior.floating,
        // With a button on it, it would stay until somebody closes it.
        persist: false,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 176),
        content: Text(said),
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

  // The picture itself. Always dark. The only colour comes from the posters.
  static const _edge = 14.0;

  Widget _picture() {
    const p = HiemalPalette.dark;
    final many = _list.ranked.where(_shown).length;
    final shown = [
      for (final tier in _list.tiers)
        // Nobody has to see the empty ones.
        if (!_busy || tier.ids.any(_shown)) tier,
    ];
    return MediaQuery.withNoTextScaling(
      child: Container(
        clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(color: p.frost),
        child: Stack(children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 220,
            child: RepaintBoundary(child: CustomPaint(painter: _Dots(p.rime))),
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
                                if (!_list.only.isEmpty)
                                  _list.only.says.toLowerCase(),
                              ].join('  ·  '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _style(13, FontWeight.w600,
                                  p.glacier.withValues(alpha: .72))),
                        ]),
                  ),
                ),
              ),
              TierBoard(
                key: _board,
                scroll: _scroll,
                rows: [
                  for (final tier in shown)
                    [
                      for (final id in tier.ids)
                        if (_shown(id)) id,
                    ],
                ],
                labels: [for (final tier in shown) tier.label],
                picks: _byId,
                held: _held,
                onDrop: (id, row, before) =>
                    _put(id, shown[row], before: before),
                onPoster: _hold,
                onTier: (row) =>
                    _held == null ? _editTier(shown[row]) : _send(shown[row]),
              ),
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

  // --- moving things ---------------------------------------------------------
  void _put(int id, Tier? tier, {int? before}) {
    final rest = _rest(_all!);
    final was = rest.indexWhere((pick) => pick.id == id);
    _change(() {
      _list.move(id, tier, before: before);
      _held = null;
      final now = _rest(_all!).indexWhere((pick) => pick.id == id);
      if (was >= 0 && now < 0) _closing = (_closing.$1 + 1, was, _step);
      if (was < 0 && now >= 0) _closing = (_closing.$1 + 1, now + 1, -_step);
    });
  }

  void _hold(int id) {
    HiemalHaptics.tap();
    setState(() => _held = _held == id ? null : id);
  }

  /// What you hold flies there. Coming from below, the next one is up already:
  /// tap, tap, tap, and a whole list is done.
  void _send(Tier? tier) {
    final id = _held;
    if (id == null) return;
    final rest = _rest(_all!);
    final at = rest.indexWhere((pick) => pick.id == id);
    final box = _faces[id]?.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.attached && tier != null) {
      _board.currentState
          ?.arrive(id, box.localToGlobal(Offset.zero) & box.size);
    }
    _put(id, tier);
    if (tier != null) {
      final row = _list.tiers.indexOf(tier);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _board.currentState?.show(row);
      });
    }
    if (at >= 0 && tier != null && rest.length > 1) {
      setState(() => _held = rest[min(at + 1, rest.length - 1)].id == id
          ? rest[at - 1].id
          : rest[at + 1].id);
    }
  }

  static const _wide = 60.0, _step = _wide + 6;

  List<GridPick> _rest(List<GridPick> all) {
    final ranked = _list.ranked;
    final words = _query.toLowerCase().trim();
    return [
      for (final pick in all)
        if (!ranked.contains(pick.id) &&
            _list.only.fits(pick) &&
            pick.title.toLowerCase().contains(words))
          pick,
    ];
  }

  /// Everything that has no place yet. Dropping something here takes it out.
  Widget _below(HiemalPalette p, List<GridPick> all) {
    final rest = _rest(all);
    final held = _byId[_held];
    return DragTarget<int>(
      onWillAcceptWithDetails: (details) => _list.ranked.contains(details.data),
      onAcceptWithDetails: (details) => _put(details.data, null),
      builder: (context, over, _) => AnimatedContainer(
        duration: HiemalMotion.reveal,
        decoration: BoxDecoration(
          color: over.isEmpty ? p.drift : p.rime,
          border: Border(top: BorderSide(color: p.rime)),
        ),
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            height: 46,
            child: AnimatedSwitcher(
              duration: HiemalMotion.standard,
              switchInCurve: HiemalMotion.enter,
              transitionBuilder: (child, t) => FadeTransition(
                opacity: t,
                child: SlideTransition(
                    position:
                        Tween(begin: const Offset(0, .35), end: Offset.zero)
                            .animate(t),
                    child: child),
              ),
              child: held == null ? _search(p) : _where(p, held),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: _wide * 1.5 + 8,
            child: rest.isEmpty
                ? Center(
                    child: Text(
                        _query.isEmpty
                            ? !_list.only.isEmpty && !_all!.any(_list.only.fits)
                                ? 'nothing like that on your list.'
                                : 'everything has a place.'
                            : 'nothing by that name.',
                        style: _style(14, FontWeight.w500, p.flurry)))
                : ListView.builder(
                    controller: _pool,
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    padding: const EdgeInsets.fromLTRB(16, 4, 10, 4),
                    itemExtent: _step,
                    itemCount: rest.length,
                    itemBuilder: (_, i) => _waiting(rest[i], i),
                  ),
          ),
        ]),
      ),
    );
  }

  Widget _search(HiemalPalette p) => Padding(
        key: const ValueKey('search'),
        padding: const EdgeInsets.fromLTRB(16, 0, 10, 0),
        child: Row(children: [
          Expanded(
              child: TextField(
            onChanged: (value) => setState(() {
              _query = value;
              if (_pool.hasClients) _pool.jumpTo(0);
            }),
            style: _style(15, FontWeight.w500, p.glacier),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              hintText: 'tap one, or drag it up. search here',
              hintStyle: _style(15, FontWeight.w500, p.flurry),
            ),
          )),
          // Lit while it hides something, so nobody misses a show.
          IconButton(
            tooltip: 'only some of them',
            style: _list.only.isEmpty
                ? null
                : IconButton.styleFrom(backgroundColor: p.glacier),
            icon: Icon(Icons.tune_rounded,
                color: _list.only.isEmpty ? p.glacier : p.frost),
            onPressed: _about,
          ),
        ]),
      );

  /// The tiers, right where your thumb is.
  Widget _where(HiemalPalette p, GridPick held) {
    const dark = HiemalPalette.dark;
    final last = max(1, _list.tiers.length - 1);
    final ranked = _list.ranked.contains(held.id);
    return Padding(
      key: const ValueKey('where'),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(children: [
        Expanded(child: LayoutBuilder(builder: (_, box) {
          // Too many for one line: they slide.
          final wide = max(46.0, box.maxWidth / _list.tiers.length);
          return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                for (final (i, tier) in _list.tiers.indexed)
                  SizedBox(
                    width: wide,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: HiemalPressable(
                        semanticLabel: 'put it in ${tier.label}',
                        onTap: () => _send(tier),
                        child: Container(
                          height: 44,
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color:
                                Color.lerp(dark.glacier, dark.rime, i / last),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          // The button says it already.
                          child: ExcludeSemantics(
                              child: MediaQuery.withNoTextScaling(
                            child: Text(tier.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontSize: tier.label.length > 2 ? 11 : 19,
                                  height: 1.1,
                                  fontWeight: FontWeight.w700,
                                  color: i / last < .55
                                      ? dark.frost
                                      : dark.glacier,
                                )),
                          )),
                        ),
                      ),
                    ),
                  ),
              ]));
        })),
        IconButton(
          tooltip: ranked ? 'take it out' : 'not now',
          icon: Icon(
              ranked ? Icons.arrow_downward_rounded : Icons.close_rounded,
              color: p.flurry),
          onPressed: () => ranked ? _send(null) : _hold(held.id),
        ),
      ]),
    );
  }

  Widget _waiting(GridPick pick, int i) {
    final (turn, first, far) = _closing;
    final face = SizedBox(
      key: _faces.putIfAbsent(pick.id, GlobalKey.new),
      width: _wide,
      height: _wide * 1.5,
      child: TierPoster(pick: pick, on: _held == pick.id),
    );
    final child = Align(
      alignment: Alignment.centerLeft,
      // The line scrolls sideways, so up is always a drag.
      child: Draggable<int>(
        data: pick.id,
        affinity: Axis.vertical,
        dragAnchorStrategy: tierAnchor,
        feedback: TierHand(pick: pick),
        childWhenDragging: const SizedBox(width: _wide),
        onDragStarted: () {
          HiemalHaptics.tap();
          if (_held != null) setState(() => _held = null);
        },
        child: Semantics(
          button: true,
          label: pick.title,
          child: GestureDetector(
            onTap: () => _hold(pick.id),
            // The name is already in the label.
            child: ExcludeSemantics(child: face),
          ),
        ),
      ),
    );
    if (i < first || HiemalMotion.reduceMotion(context)) return child;
    return TweenAnimationBuilder<double>(
      key: ValueKey((pick.id, turn)),
      tween: Tween(begin: far, end: 0),
      duration: HiemalMotion.large,
      curve: HiemalMotion.enter,
      builder: (_, x, child) =>
          Transform.translate(offset: Offset(x, 0), child: child),
      child: child,
    );
  }
}

/// A cloud of dots coming in from the right, behind the name. It thins out on
/// every side, so there is no edge anywhere.
class _Dots extends CustomPainter {
  const _Dots(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      paintDither(canvas, size, color: color, cell: 4, dot: 2, light: (x, y) {
        final cloud =
            .5 + .3 * sin(x * 7 + 2 * sin(y * 4)) + .2 * sin(y * 9 - x * 5 + 1);
        final high = sin(pow(y, .8) * pi);
        return high * high * (x * x * .85 + cloud * .3) - .1;
      });

  @override
  bool shouldRepaint(_Dots old) => old.color != color;
}

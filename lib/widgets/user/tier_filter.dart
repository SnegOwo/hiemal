import 'package:flutter/material.dart';
import 'package:hiemal/screens/three_by_three_screen.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';

/// What a tier list is about: "came out in 2026", "romance", "movies".
/// Any of the ones in a group is fine, and every group has to fit.
class TierFilter {
  const TierFilter([this._on = const {}]);

  factory TierFilter.fromJson(Object? json) => TierFilter({
        if (json is Map)
          for (final group in _groups.keys)
            if (json[group] case final List<dynamic> some when some.isNotEmpty)
              group: {for (final each in some) '$each'},
      });

  final Map<String, Set<String>> _on;

  static const _groups = {
    'year': 'came out in',
    'seen': 'finished in',
    'genre': 'genre',
    'kind': 'type',
  };

  static Iterable<String> _of(String group, GridPick pick) => switch (group) {
        'year' => [if (pick.year case final year?) '$year'],
        'seen' => [if (pick.seen case final year?) '$year'],
        'kind' => [if (pick.kind case final kind?) kind],
        _ => pick.genres,
      };

  Map<String, dynamic> toJson() => {
        for (final MapEntry(:key, :value) in _on.entries) key: [...value]
      };

  bool get isEmpty => _on.isEmpty;

  bool fits(GridPick pick) => _on.entries
      .every((group) => _of(group.key, pick).any(group.value.contains));

  /// "2026, romance", for the picture.
  String get says => [
        for (final group in _groups.keys)
          for (final each in _on[group] ?? const <String>{})
            group == 'seen' ? 'finished in $each' : each,
      ].join(', ');

  TierFilter _tap(String group, String value) {
    final now = {...?_on[group]};
    if (!now.remove(value)) now.add(value);
    return TierFilter({
      for (final MapEntry(:key, value: some) in _on.entries)
        if (key != group) key: some,
      if (now.isNotEmpty) group: now,
    });
  }

  /// What there is to choose from, in this list: years from the newest, the
  /// rest from the most common.
  static Map<String, List<String>> _choices(List<GridPick> all) => {
        for (final group in _groups.keys)
          group: () {
            final many = <String, int>{};
            for (final pick in all) {
              for (final value in _of(group, pick)) {
                many[value] = (many[value] ?? 0) + 1;
              }
            }
            final values = many.keys.toList();
            return values
              ..sort((a, b) => group == 'year' || group == 'seen'
                  ? b.compareTo(a)
                  : many[a] != many[b]
                      ? many[b]!.compareTo(many[a]!)
                      : a.compareTo(b));
          }(),
      };
}

/// Lets you say what the list is about. Every tap shows at once, behind it.
Future<void> chooseTierFilter(BuildContext context,
    {required List<GridPick> all,
    required TierFilter now,
    required ValueChanged<TierFilter> onChange}) {
  var filter = now;
  final choices = TierFilter._choices(all);
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    constraints:
        BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .74),
    builder: (context) => StatefulBuilder(builder: (context, redraw) {
      final p = HiemalPalette.of(context);
      void set(TierFilter next) {
        onChange(next);
        redraw(() => filter = next);
      }

      final many = all.where(filter.fits).length;
      return SafeArea(
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 10, 4),
                child: SizedBox(
                  height: 48,
                  child: Row(children: [
                    Expanded(
                      child: Text(
                          filter.isEmpty ? 'only show' : '$many of them',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 22,
                              letterSpacing: -.8,
                              fontWeight: FontWeight.w700,
                              color: p.glacier)),
                    ),
                    if (!filter.isEmpty)
                      TextButton(
                          onPressed: () => set(const TierFilter()),
                          child: const Text('show all')),
                  ]),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: 20),
                  children: [
                    for (final MapEntry(key: group, value: values)
                        in choices.entries)
                      // One choice is no choice.
                      if (values.length > 1) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                          child: Text(TierFilter._groups[group]!,
                              style: TextStyle(
                                  fontFamily: 'Geist',
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: p.flurry)),
                        ),
                        if (group == 'genre')
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Wrap(spacing: 8, runSpacing: 8, children: [
                              for (final value in values)
                                _chip(p, value, filter._on[group], () {
                                  set(filter._tap(group, value));
                                }),
                            ]),
                          )
                        else
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Row(spacing: 8, children: [
                              for (final value in values)
                                _chip(p, value, filter._on[group], () {
                                  set(filter._tap(group, value));
                                }),
                            ]),
                          ),
                      ],
                  ],
                ),
              ),
            ]),
      );
    }),
  );
}

Widget _chip(
    HiemalPalette p, String value, Set<String>? chosen, VoidCallback onTap) {
  final on = chosen?.contains(value) ?? false;
  return Semantics(
    selected: on,
    child: HiemalPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: HiemalMotion.standard,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
            color: on ? p.glacier : p.snowbank, borderRadius: HiemalShape.pill),
        child: Text(value.toLowerCase(),
            style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 14,
                height: 1.3,
                fontWeight: FontWeight.w600,
                color: on ? p.frost : p.glacier)),
      ),
    ),
  );
}

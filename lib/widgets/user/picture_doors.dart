import 'package:flutter/material.dart';
import 'package:hiemal/screens/three_by_three_screen.dart';
import 'package:hiemal/screens/tier_list_screen.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';

/// The two pictures you can make from your list, side by side in one card.
class PictureDoors extends StatelessWidget {
  const PictureDoors({super.key, required this.name, this.category = 'anime'});

  final String name;
  final String category;

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: p.drift,
        borderRadius: HiemalShape.card,
        border: Border.all(color: p.rime),
      ),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _half(context, p, 'your 3x3', 'make your 3x3', _grid(p),
              () => ThreeByThreeScreen(name: name, category: category)),
          Container(
              width: 1,
              margin: const EdgeInsets.symmetric(vertical: 14),
              color: p.rime),
          _half(context, p, 'tier list', 'make a tier list', _tiers(p),
              () => TierListScreen(name: name, category: category)),
        ]),
      ),
    );
  }

  Widget _half(BuildContext context, HiemalPalette p, String text, String says,
          Widget art, Widget Function() screen) =>
      Expanded(
        child: HiemalPressable(
          borderRadius: HiemalShape.card,
          semanticLabel: says,
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => screen())),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
            child: Row(children: [
              SizedBox(width: 30, height: 42, child: Center(child: art)),
              const SizedBox(width: 13),
              Expanded(
                // The button says it already.
                child: ExcludeSemantics(
                  child: Text(text,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 16,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.3,
                        color: p.glacier,
                      )),
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _block(double width, double height, Color color) => Container(
      width: width,
      height: height,
      decoration:
          BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)));

  Widget _grid(HiemalPalette p) => Wrap(spacing: 3, runSpacing: 3, children: [
        for (var i = 0; i < 9; i++)
          _block(8, 12, i == 4 ? p.glacier : p.rimeStrong),
      ]);

  Widget _tiers(HiemalPalette p) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, long) in const [18.0, 11.0, 15.0].indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(spacing: 2, children: [
                  _block(8, 9, i == 0 ? p.glacier : p.flurry),
                  _block(long, 9, p.rimeStrong),
                ]),
              ),
          ]);
}

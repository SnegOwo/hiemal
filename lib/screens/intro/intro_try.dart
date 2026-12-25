import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/frost_burst.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';

/// The app in one card: tap for every episode, watch the bar fill, and see
/// what happens when a series ends. Nothing here touches a real list.
class IntroTryCard extends StatefulWidget {
  const IntroTryCard({super.key});

  @override
  State<IntroTryCard> createState() => _IntroTryCardState();
}

class _IntroTryCardState extends State<IntroTryCard> {
  static const _total = 28;
  int _watched = _total - 3;

  bool get _done => _watched == _total;

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    final still = HiemalMotion.reduceMotion(context);
    final time = still ? Duration.zero : HiemalMotion.large;
    TextStyle text(double size, FontWeight weight, Color color) => TextStyle(
        fontFamily: 'Geist',
        fontSize: size,
        height: 1.25,
        fontWeight: weight,
        color: color);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.drift,
        borderRadius: HiemalShape.card,
        border: Border.all(color: p.rime),
      ),
      child: Column(children: [
        HiemalFrostBurst(
          completed: _done,
          child: Container(
            height: 210,
            width: double.infinity,
            padding: const EdgeInsets.only(top: 14),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
                color: p.snowbank, borderRadius: HiemalShape.tile),
            child: AnimatedScale(
              scale: _done ? 1.12 : 1,
              alignment: Alignment.bottomCenter,
              duration: time,
              curve: Curves.easeOutBack,
              child: Image.asset('assets/images/frieren_star.png',
                  fit: BoxFit.contain, excludeFromSemantics: true),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 4, 4),
          child: Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Sousou no Frieren',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text(17, FontWeight.w700, p.glacier)),
                  const SizedBox(height: 2),
                  Text('$_watched / $_total',
                      style: text(14, FontWeight.w500, p.flurry)),
                  const SizedBox(height: 10),
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: (_watched - _total + 8) / 8),
                    duration: time,
                    curve: HiemalMotion.air,
                    builder: (context, value, _) => ClipRRect(
                      borderRadius: HiemalShape.pill,
                      child: LinearProgressIndicator(
                        value: value,
                        minHeight: 5,
                        color: p.glacier,
                        backgroundColor: p.rime,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 18),
            HiemalPressable(
              borderRadius: HiemalShape.pill,
              semanticLabel: _done ? 'finished' : 'one more episode',
              onTap: _done ? null : () => setState(() => _watched++),
              child: AnimatedContainer(
                duration: time,
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _done ? p.snowbank : p.glacier,
                  shape: BoxShape.circle,
                ),
                child: AnimatedSwitcher(
                  duration: time,
                  transitionBuilder: (child, animation) =>
                      ScaleTransition(scale: animation, child: child),
                  child: _done
                      ? Icon(Icons.check_rounded, size: 26, color: p.glacier)
                      : Text('+1', style: text(18, FontWeight.w700, p.frost)),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: time,
          child: Text(
            switch (_total - _watched) {
              3 => 'go on, press it.',
              2 => 'see? easy.',
              1 => 'one more...',
              _ => 'finished! only took her ten years.',
            },
            key: ValueKey(_watched),
            textAlign: TextAlign.center,
            style: text(14, FontWeight.w500, p.flurry),
          ),
        ),
        const SizedBox(height: 6),
      ]),
    );
  }
}

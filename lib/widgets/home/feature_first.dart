import 'package:flutter/material.dart';
import 'package:hiemal/pages/settings/about.dart' show appVersion;
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/hiemal/dither.dart';
import 'package:hiemal/widgets/hiemal/hanabi.dart';
import 'package:hiemal/widgets/hiemal/poster_flock.dart' show paintFlake;
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _seenKey = 'whats_new_seen';

/// Once after each update. Onboarding counts as having seen it.
Future<bool> shouldShowWhatsNew() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString(_seenKey) != appVersion;
}

Future<void> markWhatsNewSeen() async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_seenKey, appVersion);
}

/// Rewrite these with each release. Three at most, a few words each: nobody
/// reads more.
const _news = [
  (_Sign.crystal, 'your year', 'on your profile. go look.'),
  (_Sign.grid, 'your 3x3', 'nine favourites, ready to post.'),
  (_Sign.dice, 'pick for me', "can't choose? spin."),
];

enum _Sign { crystal, grid, dice }

/// What's new, on one small card.
class FeatureShowCase extends StatefulWidget {
  const FeatureShowCase({super.key});

  @override
  State<FeatureShowCase> createState() => _FeatureShowCaseState();
}

class _FeatureShowCaseState extends State<FeatureShowCase> {
  @override
  void initState() {
    super.initState();
    markWhatsNewSeen();
  }

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    TextStyle text(double size, FontWeight weight, Color color) => TextStyle(
        fontFamily: 'Geist',
        fontSize: size,
        height: 1.3,
        fontWeight: weight,
        color: color);
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Material(
              color: p.drift,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(HiemalShape.radiusSheet),
                side: BorderSide(color: p.rime),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _sky(p),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 2, 24, 18),
                    child: Text(
                      'new in ${appVersion.split('-').first}',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 27,
                        height: 1.1,
                        letterSpacing: -.9,
                        fontWeight: FontWeight.w700,
                        color: p.glacier,
                      ),
                    ),
                  ),
                  for (final (sign, title, detail) in _news)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
                      child: Row(children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: p.snowbank,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: CustomPaint(
                              size: const Size.square(46),
                              painter: _SignPainter(sign, p.glacier)),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title,
                                  style: text(16, FontWeight.w700, p.glacier)),
                              Text(detail,
                                  style: text(14, FontWeight.w500, p.flurry)),
                            ],
                          ),
                        ),
                      ]),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                    child: HiemalPressable(
                      onTap: () => Navigator.of(context).pop(),
                      child: Container(
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p.glacier,
                          borderRadius: HiemalShape.pill,
                        ),
                        child: Text('got it',
                            style: text(16, FontWeight.w700, p.frost)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The wordmark of this release, over a dithered night.
  Widget _sky(HiemalPalette p) => SizedBox(
        height: MediaQuery.sizeOf(context).height < 640 ? 100 : 150,
        child: Stack(fit: StackFit.expand, children: [
          CustomPaint(painter: _SkyPainter(p.flurry)),
          const Center(
            child: Padding(
              padding: EdgeInsets.only(top: 14, left: 24, right: 24),
              child: FittedBox(child: HanabiBadge(size: 36)),
            ),
          ),
        ]),
      );
}

class _SkyPainter extends CustomPainter {
  const _SkyPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => paintDither(canvas, size,
      color: color.withValues(alpha: .5),
      cell: 4,
      dot: 2,
      // Brightest at the top edge, gone before the words.
      light: (x, y) =>
          .62 * (1 - y * 1.12) * (.7 + .3 * (1 - (2 * x - 1).abs())));

  @override
  bool shouldRepaint(_SkyPainter old) => old.color != color;
}

/// Three small drawings, so nobody has to read.
class _SignPainter extends CustomPainter {
  const _SignPainter(this.sign, this.color);

  final _Sign sign;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final fill = Paint()..color = color;
    switch (sign) {
      case _Sign.crystal:
        paintFlake(canvas, centre, 14, color, 1.8);
      case _Sign.grid:
        for (var i = 0; i < 9; i++) {
          canvas.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromCenter(
                      center: centre +
                          Offset((i % 3 - 1) * 8.5, (i ~/ 3 - 1) * 10.5),
                      width: 6.5,
                      height: 8.5),
                  const Radius.circular(1.6)),
              fill..color = color.withValues(alpha: i == 4 ? 1 : .5));
        }
      case _Sign.dice:
        canvas
          ..save()
          ..translate(centre.dx, centre.dy)
          ..rotate(.2);
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(center: Offset.zero, width: 22, height: 22),
                const Radius.circular(6)),
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.8);
        for (final spot in const [
          Offset(-5, -5), Offset(5, -5), Offset.zero, Offset(-5, 5),
          Offset(5, 5), //
        ]) {
          canvas.drawCircle(spot, 1.7, fill);
        }
        canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SignPainter old) =>
      old.sign != sign || old.color != color;
}

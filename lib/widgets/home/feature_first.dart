import 'package:flutter/material.dart';
import 'package:hiemal/pages/settings/about.dart' show appVersion;
import 'package:hiemal/theme/design_system.dart';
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
  ('new widgets', 'hold your home screen to add one.'),
  ('settings are fast now', 'no more lag going in and out.'),
  ('smoother profile', 'scrolling follows your finger.'),
];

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
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 26, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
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
                    const SizedBox(height: 18),
                    for (final (title, detail) in _news)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 14),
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
                    const SizedBox(height: 6),
                    HiemalPressable(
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
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

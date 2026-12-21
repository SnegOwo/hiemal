import 'package:flutter/material.dart';
import 'package:hiemal/constant.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/util/perf_mode.dart';

/// Performance settings, including the low-end "Potato Mode".
class PerformanceSettingsPage extends StatefulWidget {
  const PerformanceSettingsPage({super.key});

  @override
  State<PerformanceSettingsPage> createState() =>
      _PerformanceSettingsPageState();
}

class _PerformanceSettingsPageState extends State<PerformanceSettingsPage> {
  Future<void> _toggle(bool value) async {
    user.potatoMode = value;
    PerfMode.setPotato(value);
    await user.setIntance(updateAuth: false);
    if (mounted) restartApp(context);
  }

  @override
  Widget build(BuildContext context) {
    final palette = HiemalPalette.of(context);
    return Scaffold(
      backgroundColor: palette.frost,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
          children: [
            Row(
              children: [
                if (MediaQuery.sizeOf(context).width < 700 &&
                    Navigator.of(context).canPop())
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints:
                        const BoxConstraints(minWidth: 40, minHeight: 40),
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: Icon(Icons.arrow_back_rounded,
                        color: palette.glacier),
                  ),
                Expanded(
                  child: Text(
                    'Performance',
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.8,
                      color: palette.glacier,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'For older or low-RAM phones.',
              style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: palette.flurry,
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(HiemalShape.padCard),
              decoration: BoxDecoration(
                color: palette.drift,
                borderRadius: HiemalShape.card,
                border: Border.all(color: palette.rime),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Potato mode',
                              style: TextStyle(
                                fontFamily: 'Geist',
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.4,
                                color: palette.glacier,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Flat background, no blur/snow animation, '
                              'shorter transitions and smaller image decodes.',
                              style: TextStyle(
                                fontFamily: 'Geist',
                                fontSize: 12,
                                height: 1.35,
                                fontWeight: FontWeight.w500,
                                color: palette.flurry,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: user.potatoMode,
                        onChanged: _toggle,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'The app restarts when this changes.',
                    style: TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: palette.flurry,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

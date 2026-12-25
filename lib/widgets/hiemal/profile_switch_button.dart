import 'package:hiemal/api/account_provider.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal/widgets/hiemal/profile_switch_transition.dart';
import 'package:flutter/material.dart';

/// One-tap switch between the two connected profiles. Hidden until both
/// accounts are connected.
class ProfileSwitchButton extends StatelessWidget {
  const ProfileSwitchButton({super.key, this.compact = false});

  /// Drops the arrows and shortens AniList, for bars with no room to spare.
  final bool compact;

  Future<void> _switch(BuildContext context) async {
    final target = user.provider == AccountProvider.mal
        ? AccountProvider.anilist
        : AccountProvider.mal;
    await switchProfileWithWipe(context, target);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: user,
      builder: (context, _) {
        if (!user.hasBothAccounts || !user.showAccountSwitch) {
          return const SizedBox.shrink();
        }
        final palette = HiemalPalette.of(context);
        final current = user.provider == AccountProvider.mal
            ? 'MAL'
            : (compact ? 'AL' : 'AniList');
        final target = user.provider == AccountProvider.mal ? 'AniList' : 'MyAnimeList';
        return Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Tooltip(
            message: 'Switch to $target',
            child: HiemalPressable(
              borderRadius: HiemalShape.pill,
              onTap: () => _switch(context),
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: palette.drift,
                  borderRadius: HiemalShape.pill,
                  border: Border.all(color: palette.rime),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!compact) ...[
                      Icon(Icons.swap_horiz_rounded,
                          size: 15, color: palette.flurry),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      current,
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: palette.glacier,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:hiemal/api/maluser.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/user/user.dart';
import 'package:hiemal/util/local_profile_service.dart';
import 'package:hiemal/widgets/avatarwidget.dart';
import 'package:hiemal/widgets/customfuture.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';

import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:flutter/material.dart';

/// The two states of one nav glyph: an outline when idle, the filled rounded
/// glyph when selected. Both are mounted and crossfade, so lighting a tab
/// never shows an empty frame while its active icon resolves.
class _NavGlyph {
  const _NavGlyph(this.outline, this.filled);
  final IconData outline;
  final IconData filled;
}

class BottomNavBar extends StatefulWidget {
  final int startIndex;
  final ValueChanged<int>? onChanged;
  BottomNavBar({this.onChanged, this.startIndex = 0});
  @override
  _BottomNavBarState createState() => _BottomNavBarState();
}

class _BottomNavBarState extends State<BottomNavBar>
    with SingleTickerProviderStateMixin {
  int pageIndex = 0;
  // Runs once per tab change: carries the pill and stretches it on the way.
  late final AnimationController _travel = AnimationController(
    vsync: this,
    duration: HiemalMotion.tabSwitch,
    value: 1,
  );
  late double _pillFrom = widget.startIndex.toDouble();
  double get _pillAt =>
      _pillFrom +
      (pageIndex - _pillFrom) * HiemalMotion.inOut.transform(_travel.value);
  double iconSize = 20.0;
  // The profile future is created once, not in build(): a fresh future per
  // build made the FutureBuilder reset to its loading placeholder (person
  // icon) on every tab switch, then remount the image with a 500ms fade.
  Future<UserProf?>? _avatarFuture;
  String? _avatarFutureKey;
  String? _precachedAvatarUrl;

  @override
  void initState() {
    super.initState();
    pageIndex = widget.startIndex;
  }

  @override
  void didUpdateWidget(covariant BottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Follow programmatic tab changes from the parent, not only taps.
    if (widget.startIndex != oldWidget.startIndex &&
        widget.startIndex != pageIndex) {
      _movePill(widget.startIndex);
    }
  }

  @override
  void dispose() {
    _travel.dispose();
    super.dispose();
  }

  void _movePill(int index) {
    // From wherever it is now, so quick taps redirect it mid-flight.
    _pillFrom = _pillAt;
    pageIndex = index;
    if (HiemalMotion.reduceMotion(context)) {
      _travel.value = 1;
      return;
    }
    _travel.value = 0;
    // Next frame: this one may be busy building a first-visit page.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _travel.forward();
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = HiemalPalette.of(context);
    // Outline/filled pairs at one 24dp size (see _navItem); the profile tab
    // keeps the user's picture when one is available.
    const items = <_NavGlyph>[
      _NavGlyph(Icons.home_outlined, Icons.home_rounded),
      _NavGlyph(Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded),
      _NavGlyph(Icons.format_list_bulleted_outlined,
          Icons.format_list_bulleted_rounded),
      _NavGlyph(Icons.explore_outlined, Icons.explore_rounded),
      _NavGlyph(Icons.account_circle_outlined, Icons.account_circle_rounded),
    ];
    // Solid pill: blur first, then the drift fill over it (BackdropFilter
    // under the fill, so the fill is what reads — a blur over the fill lets
    // page content ghost back through). Glass off drops the blur and goes
    // fully opaque. Single outline: the 1px rime border (alpha .6) is the
    // foreground decoration on this exact capsule, shadow follows the
    // same bounds; the row keeps its 8dp side inset via padding below.
    final grain = user.pref.grainEnabled
        ? _PillGrainPainter(Theme.of(context).colorScheme.onSurface)
        : null;
    final capsule = Container(
      height: 60,
      decoration: BoxDecoration(
        borderRadius: HiemalShape.pill,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .35),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        border: Border.all(color: palette.rime.withValues(alpha: .6), width: 1),
        borderRadius: HiemalShape.pill,
      ),
      child: ClipRRect(
        borderRadius: HiemalShape.pill,
        child: RepaintBoundary(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(child: Container(color: palette.drift)),
              if (grain != null)
                // The pill slides above this layer. Without its own boundary
                // the ~3.7k dither rects were re-recorded on every slide frame.
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      isComplex: true,
                      willChange: false,
                      painter: grain,
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    // Fractions of the row width, not pixels: the row already excludes
                    // the capsule's 8dp horizontal padding, so this holds at any width.
                    final slot = constraints.maxWidth / items.length;
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        // One soft pill glides between the equal slots. It is
                        // painted underneath the icons so the selected glyph
                        // stays crisp while the fill travels.
                        AnimatedBuilder(
                          animation: _travel,
                          builder: (context, child) {
                            final pull = sin(pi * _travel.value);
                            return Positioned(
                              left: slot * (_pillAt + .5) - 17,
                              top: 13,
                              child: Transform.scale(
                                scaleX: 1 + .7 * pull,
                                scaleY: 1 - .2 * pull,
                                child: child,
                              ),
                            );
                          },
                          child: IgnorePointer(
                            child: Container(
                              key: const ValueKey('navPill'),
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: palette.glacier.withValues(alpha: .92),
                                borderRadius: HiemalShape.pill,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: .22),
                                    blurRadius: 10,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < items.length; i++)
                              Expanded(child: _navItem(i, items[i], palette)),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return RepaintBoundary(
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
          child: capsule,
        ),
      ),
    );
  }

  Widget _navItem(int index, _NavGlyph glyph, HiemalPalette palette) {
    final selected = pageIndex == index;
    final reduce = HiemalMotion.reduceMotion(context);
    final duration = reduce ? Duration.zero : HiemalMotion.reveal;
    final ink =
        selected ? palette.frost : palette.glacier.withValues(alpha: .75);
    final showAvatar = index == 4 &&
        user.status == AuthStatus.AUTHENTICATED &&
        !LocalProfileService.i.useLocal;
    final Widget visual = showAvatar
        ? _userProfileWidget(selected, palette)
        : Stack(alignment: Alignment.center, children: [
            AnimatedOpacity(
              opacity: selected ? 0 : 1,
              duration: duration,
              curve: HiemalMotion.air,
              child: Icon(glyph.outline),
            ),
            AnimatedOpacity(
              opacity: selected ? 1 : 0,
              duration: duration,
              curve: HiemalMotion.enter,
              child: Icon(glyph.filled),
            ),
          ]);
    return HiemalPressScale(
      scale: .84,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _onPageChange(index),
        // Center keeps the icon on the slot's exact center (h+v) regardless
        // of icon size — selected glyphs and the larger profile circle alike.
        child: Center(
          child: AnimatedScale(
            scale: selected ? 1.08 : 1,
            duration: duration,
            curve: HiemalMotion.enter,
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(
                begin: palette.glacier.withValues(alpha: .75),
                end: ink,
              ),
              duration: duration,
              curve: HiemalMotion.air,
              builder: (context, color, child) => IconTheme(
                data: IconThemeData(color: color, size: 24),
                child: child ?? const SizedBox.shrink(),
              ),
              child: SizedBox(
                width: 32,
                height: 32,
                child: Center(child: visual),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _userProfileWidget(bool isSelected, HiemalPalette palette) {
    if (user.status != AuthStatus.AUTHENTICATED ||
        LocalProfileService.i.useLocal) {
      return const Icon(Icons.account_circle_rounded);
    }
    // One future per account: tab switches rebuild this widget but must not
    // refetch or reset the FutureBuilder (that reset was the flicker).
    final futureKey =
        '${user.status.index}:${LocalProfileService.i.useLocal}:${user.authResponse?.accessToken}';
    if (_avatarFuture == null || _avatarFutureKey != futureKey) {
      _avatarFutureKey = futureKey;
      _avatarFuture = MalUser.getUserInfo(
              fields: ["anime_statistics", "manga_statistics"], fromCache: true)
          .then((prof) {
        // Warm the image cache once per URL so later tab switches paint
        // the picture with no placeholder frame at all.
        final pic = prof.picture;
        if (pic != null &&
            pic.isNotEmpty &&
            pic != _precachedAvatarUrl &&
            mounted) {
          _precachedAvatarUrl = pic;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              precacheImage(
                      CachedNetworkImageProvider(pic,
                          maxWidth: 96, maxHeight: 96),
                      context)
                  .then((_) {}, onError: (_) {});
            }
          });
        }
        return prof;
      });
    }
    return CFutureBuilder<UserProf?>(
      loadingChild: _buildAvatarPlaceholder(isSelected, palette),
      onError: (_) {},
      future: _avatarFuture,
      done: (userProf) {
        final pic = userProf.data?.picture;
        return Container(
          height: 27,
          width: 27,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: isSelected
                ? Border.all(
                    color: Theme.of(context).colorScheme.primary, width: 2.0)
                : null,
          ),
          // Keyed by picture URL only (never selection state): same tree
          // position, size and clip in both states, so switching tabs
          // cannot remount or resize the avatar — only the ring changes.
          child: MalCircleAvatar(
            key: ValueKey('nav-avatar-$pic'),
            url: pic,
            size: 27,
            placeholderColor: palette.drift,
          ),
        );
      },
    );
  }

  Widget _buildAvatarPlaceholder(bool isSelected, HiemalPalette palette) {
    return Container(
      height: 27,
      width: 27,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: isSelected
            ? Border.all(
                color: Theme.of(context).colorScheme.primary, width: 2.0)
            : null,
      ),
      // Plain pill-surface circle, same 27dp bounds as the loaded avatar:
      // invisible against the pill, so the first load cannot flash a glyph.
      child: Container(
        decoration: BoxDecoration(shape: BoxShape.circle, color: palette.drift),
      ),
    );
  }

  void _onPageChange(int index) {
    if (pageIndex == index) {
      // Tapping the current tab again takes its page back to the top.
      HiemalHaptics.tap();
      widget.onChanged?.call(index);
    } else {
      HiemalHaptics.select();
      widget.onChanged?.call(index);
      setState(() => _movePill(index));
    }
  }
}

/// Mirror of `_GrainPainter` (background.dart, private there): faint dot
/// grid plus ordered-dither flecks at the edges, clipped to the pill.
class _PillGrainPainter extends CustomPainter {
  final Color color;
  _PillGrainPainter(this.color);

  static const _bayer = [
    [0, 8, 2, 10],
    [12, 4, 14, 6],
    [3, 11, 1, 9],
    [15, 7, 13, 5],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();

    const spacing = 26.0;
    final dotPaint = Paint()..color = color.withValues(alpha: 0.02);
    for (double y = spacing / 2; y < size.height; y += spacing) {
      for (double x = spacing / 2; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), 0.9, dotPaint);
      }
    }

    const cell = 4.0;
    final cols = (size.width / cell).ceil();
    final rows = (size.height / cell).ceil();
    for (var row = 0; row < rows; row++) {
      for (var col = 0; col < cols; col++) {
        final dx = (col * cell - size.width / 2).abs() / (size.width / 2);
        final dy = (row * cell - size.height / 2).abs() / (size.height / 2);
        final edge = max(dx, dy);
        final intensity = (edge - 0.6).clamp(0.0, 1.0) * 0.2;
        final threshold = (_bayer[row % 4][col % 4] + 0.5) / 16;
        if (intensity > threshold) {
          paint.color = color.withValues(alpha: 0.015);
          canvas.drawRect(
              Rect.fromLTWH(col * cell, row * cell, cell, cell), paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_PillGrainPainter oldDelegate) =>
      oldDelegate.color != color;
}

import 'dart:ui' show ImageFilter;
import 'package:hiemal/main.dart';
import 'package:hiemal/widgets/background.dart';
import 'package:hiemal/widgets/hiemal/fade_strip.dart';
import 'package:hiemal/widgets/hiemal/frost_crystallisation.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/will_pop_widget.dart';
import 'package:flutter/material.dart';

class SettingsViewport extends StatelessWidget {
  const SettingsViewport({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          // Solid frost (+ grain) in both brightnesses: never a photo behind
          // the glass, so light mode gets no dark band. Glass off just drops
          // the blur layer and leaves the solid frost surface.
          RepaintBoundary(
            child: Background(context: context, forceFrost: true),
          ),
          if (user.pref.glassEnabled)
            // The blur only frosts the static background, so keep it in its own
            // repaint boundary below the content: inside the scrolling child it
            // re-blurred the whole viewport every frame.
            RepaintBoundary(
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          FrostIdleOverlay(child: child),
        ],
      );
}

class SettingHeader extends StatelessWidget {
  const SettingHeader(this.label, {super.key, this.inset = 16});
  final String label;
  final double inset;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsetsDirectional.fromSTEB(inset, 12, 0, 10),
        child: Text(label,
            style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 17,
                fontWeight: FontWeight.w700,
                letterSpacing: .2,
                color: HiemalPalette.of(context).flurry)),
      );
}

class SettingsSliverHeader extends StatelessWidget {
  final VoidCallback? onPressed;
  final String? title;
  final PreferredSizeWidget? bottom;
  final bool showBackButton;
  const SettingsSliverHeader({
    Key? key,
    this.title,
    this.showBackButton = true,
    this.bottom,
    this.onPressed,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return WillPopWidget(
      onWillPop: () async {
        if (onPressed != null) {
          onPressed!();
        }
        return true;
      },
      child: SliverAppBar(
        automaticallyImplyLeading: showBackButton,
        pinned: true,
        // Static pinned (no expandedHeight/collapse), like the other
        // tabs. Backdrop spans the FULL pinned bar height and ends flush
        // with the first content sliver (no seam, no dead gap).
        // Title lives in the toolbar slot, NOT FlexibleSpaceBar.title:
        // that title is anchored 16dp above the bar's bottom edge, i.e.
        // inside the bottom fade strip, and AppBar paints `bottom`
        // AFTER the flexible space, so the frost fade painted over the
        // glyphs below the toolbar bottom (only the strip above it was
        // visible on device). The toolbar slot ends at the toolbar
        // bottom, above the fade, so no glyph can be covered by it.
        title: Text(
          title ?? '',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontFamily: 'Geist',
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: HiemalPalette.of(context).glacier),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        bottom: bottom == null
            ? HiemalFadeStrip.bottomFade()
            : PreferredSize(
                preferredSize: Size(double.infinity,
                    bottom!.preferredSize.height + HiemalFadeStrip.defaultTail),
                child: HiemalFadeStrip(
                  pinned: true,
                  edgeFade: false,
                  child: SizedBox(
                      height: bottom!.preferredSize.height, child: bottom!),
                ),
              ),
        flexibleSpace: FlexibleSpaceBar(
          background: Stack(children: [
            HiemalTitleRowBackdrop(
              height: MediaQuery.paddingOf(context).top +
                  kToolbarHeight +
                  (bottom == null
                      ? HiemalFadeStrip.defaultTail
                      : bottom!.preferredSize.height +
                          HiemalFadeStrip.defaultTail),
            ),
          ]),
        ),
      ),
    );
  }
}

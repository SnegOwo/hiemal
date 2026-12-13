import 'dart:ui' show ImageFilter;
import 'package:hiemal/main.dart';
import 'package:hiemal/widgets/background.dart';
import 'package:hiemal/widgets/hiemal/fade_strip.dart';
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
      child,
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
    child: Text(label, style: TextStyle(fontFamily: 'Geist', fontSize: 17,
        fontWeight: FontWeight.w700, letterSpacing: .2,
        color: HiemalPalette.of(context).flurry)),
  );
}

class SettingsSliverHeader extends StatelessWidget {
  final VoidCallback? onPressed;
  final String? title;
  final PreferredSizeWidget? bottom;
  final bool showBackButton;
  final double height;
  const SettingsSliverHeader({
    Key? key,
    this.title,
    this.showBackButton = true,
    this.bottom,
    this.height = 160,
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
        expandedHeight: height,
        pinned: true,
        // Transparent: SettingsViewport's frost canvas backs the title and
        // the bottom strip's gradient fades content scrolling under it.
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        bottom: bottom == null
            ? HiemalFadeStrip.bottomFade()
            : PreferredSize(
                preferredSize: Size(double.infinity,
                    bottom!.preferredSize.height +
                        HiemalFadeStrip.defaultTail),
                child: HiemalFadeStrip(
                  pinned: true,
                  edgeFade: false,
                  child: SizedBox(
                      height: bottom!.preferredSize.height, child: bottom!),
                ),
              ),
        flexibleSpace: FlexibleSpaceBar(
          title: Text(
            title ?? '',
            textAlign: TextAlign.center,
            style: TextStyle(fontFamily: 'Geist', fontSize: 22,
                fontWeight: FontWeight.w700, color: HiemalPalette.of(context).glacier),
          ),
          centerTitle: true,
          titlePadding: EdgeInsetsDirectional.only(start: 0, bottom: 16),
        ),
      ),
    );
  }
}

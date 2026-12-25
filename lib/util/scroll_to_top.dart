import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';

/// Glides the visible page under [root] back to its top, whichever scroll
/// controller that page uses. Offstage tabs keep their position.
void scrollToTop(BuildContext root) {
  final reduce = HiemalMotion.reduceMotion(root);

  void visit(Element element) {
    final widget = element.widget;
    if (widget is Offstage && widget.offstage) return;
    if (element is StatefulElement && element.state is ScrollableState) {
      final position = (element.state as ScrollableState).position;
      if (position.axis == Axis.vertical &&
          position.hasPixels &&
          position.pixels > 0) {
        if (reduce) {
          position.jumpTo(0);
        } else {
          // Long lists start the glide nearby, so it never builds every row
          // on the way up.
          final near = position.viewportDimension * 1.5;
          if (position.pixels > near) position.jumpTo(near);
          position.animateTo(
            0,
            duration: HiemalMotion.large,
            curve: HiemalMotion.enter,
          );
        }
        // An outer nested scroll view already drives its inner lists.
        return;
      }
    }
    element.visitChildren(visit);
  }

  root.visitChildElements(visit);
}

import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/util/pathutils.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal/widgets/hiemal/stagger.dart';
import 'package:hiemal_commons/hiemal_commons.dart';

/// The same story in its other forms: what it is, then what it is called.
class AdaptationsWidget extends StatelessWidget {
  const AdaptationsWidget({super.key, required this.nodes});

  final List<Node> nodes;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: HiemalShape.padScreen),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, node) in nodes.indexed)
              Padding(
                padding:
                    EdgeInsets.only(right: index == nodes.length - 1 ? 0 : 10),
                child: HiemalStagger(index: index, child: _card(context, node)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, Node node) {
    final p = HiemalPalette.of(context);
    final kind = (node.nodeCategory ?? '').replaceAll('_', ' ').toLowerCase();
    // One card alone may use the row; more than one should peek.
    final room = MediaQuery.sizeOf(context).width - 2 * HiemalShape.padScreen;
    return HiemalPressable(
      borderRadius: HiemalShape.tile,
      semanticLabel: '${node.title}, $kind',
      onTap: () => HiemalPathUtils.navigateByNode(node),
      child: Container(
        width: nodes.length == 1 ? room.clamp(0.0, 360.0) : 264,
        constraints: const BoxConstraints(minHeight: 84),
        padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
        decoration: BoxDecoration(
          color: p.drift,
          borderRadius: HiemalShape.tile,
          border: Border.all(color: p.rime),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration:
                  BoxDecoration(color: p.snowbank, shape: BoxShape.circle),
              child: Icon(
                kind == 'anime'
                    ? Icons.live_tv_rounded
                    : Icons.auto_stories_rounded,
                size: 20,
                color: p.glacier,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    node.title ?? '?',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 15,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      color: p.glacier,
                    ),
                  ),
                  if (kind.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      kind,
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: p.flurry,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 20, color: p.flurry),
          ],
        ),
      ),
    );
  }
}

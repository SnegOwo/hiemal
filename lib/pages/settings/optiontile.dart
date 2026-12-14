import 'package:hiemal/user/user.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal/widgets/home/accordion.dart';
import 'package:flutter/material.dart';

import '../../theme/design_system.dart';
import '../../main.dart';

ButtonStyle destructiveStyle(BuildContext context) {
  final p = HiemalPalette.of(context);
  return OutlinedButton.styleFrom(
    backgroundColor: Colors.transparent,
    foregroundColor: p.glacier,
    iconColor: p.flurry,
    minimumSize: const Size(48, 48),
    padding: const EdgeInsets.symmetric(horizontal: 12),
    side: BorderSide(color: p.rimeStrong),
    shape: const StadiumBorder(),
  );
}

class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.child, this.selected = false});
  final Widget child;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    return Material(
      color: p.drift.withValues(alpha: .72),
      shape: RoundedRectangleBorder(
        borderRadius: HiemalShape.tile,
        side: BorderSide(color: selected ? p.ice : p.rime),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class OptionTile extends StatelessWidget {
  final String? text;
  final String? desc;
  final IconData? iconData;
  final VoidCallback? onPressed;
  final Widget? trailing;
  final bool authOnly;
  final bool multiLine;
  final double opacity;
  final EdgeInsetsGeometry? contentPadding;
  final Widget? subtitle;
  final bool smallTiles;
  final Color? color;
  final bool selected;

  /// Overrides the iconData leading (e.g. a reorder drag handle that
  /// needs its own gesture listener around the icon).
  final Widget? leadingWidget;

  /// Icon sits in a snowbank disc instead of bare — the richer leading
  /// used for the list-heavy full-width rows on the settings home.
  final bool discLeading;

  /// Space below the card. Reorder lists pass a taller gap so rows
  /// read as separate, draggable items.
  final double bottomPadding;
  const OptionTile({
    Key? key,
    this.text,
    this.iconData,
    this.onPressed,
    this.trailing,
    this.desc,
    this.opacity = 1,
    this.contentPadding,
    this.selected = false,
    this.multiLine = false,
    this.authOnly = false,
    this.smallTiles = false,
    this.subtitle,
    this.color,
    this.leadingWidget,
    this.discLeading = false,
    this.bottomPadding = 10,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (authOnly && user.status != AuthStatus.AUTHENTICATED) {
      return const SizedBox();
    }
    final p = HiemalPalette.of(context);
    final control = trailing ?? (onPressed == null ? null : Icon(Icons.chevron_right, size: 20, color: p.flurry));
    final card = SettingsCard(
        selected: selected,
        child: ListTile(
          onTap: onPressed,
          selected: selected,
          selectedTileColor: Colors.transparent,
          selectedColor: p.flurry,
          iconColor: p.flurry,
          minTileHeight: desc != null || subtitle != null ? 80 : trailing != null ? 66 : 56,
          minVerticalPadding: 8,
          minLeadingWidth: discLeading ? 40 : 22,
          horizontalTitleGap: 12,
          contentPadding: contentPadding ?? const EdgeInsets.symmetric(horizontal: 16),
          leading: leadingWidget ??
              (iconData == null
                  ? null
                  : discLeading
                  ? Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: p.snowbank,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.rime),
                      ),
                      child: Icon(iconData, size: 20, color: p.flurry),
                    )
                  : Icon(iconData, size: 22, color: p.flurry)),
          trailing: control,
          title: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(text ?? '', style: TextStyle(fontFamily: 'Geist', fontSize: 16,
                  fontWeight: FontWeight.w500, color: color ?? p.glacier)),
              if (subtitle != null || desc != null) ...[
                const SizedBox(height: 4),
                subtitle ?? Text(desc!, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Geist', fontSize: 13,
                        fontWeight: FontWeight.w500, color: p.flurry)),
              ],
            ],
          ),
        ),
      );
    // Press spring (0.97) on tappable tiles; Listener-based, so the
    // ListTile's own tap/ink is untouched. Untappable tiles stay bare.
    return Padding(
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: onPressed == null ? card : HiemalPressScale(child: card),
    );
  }
}

class AccordionOptionTile extends StatefulWidget {
  final bool isOpen;
  final void Function(bool)? onChanged;
  final Widget child;
  final String text;
  final String? desc;
  final IconData? leading;

  final bool multiLine;
  const AccordionOptionTile(
      {Key? key,
      this.isOpen = false,
      this.onChanged,
      required this.child,
      required this.text,
      this.desc,
      this.leading,
      this.multiLine = false})
      : super(key: key);

  @override
  _AccordionOptionTileState createState() => _AccordionOptionTileState();
}

class _AccordionOptionTileState extends State<AccordionOptionTile> {
  bool isOpen = false;
  @override
  void initState() {
    super.initState();
    isOpen = widget.isOpen;
  }

  @override
  Widget build(BuildContext context) {
    return Accordion(
        isOpen: isOpen,
        onChanged: (value) {
          if (widget.onChanged != null) {
            widget.onChanged!(value);
          }
          if (mounted)
            setState(() {
              isOpen = value;
            });
        },
        child: widget.child,
        title: OptionTile(
            selected: isOpen,
            text: widget.text,
            desc: widget.desc,
            multiLine: widget.multiLine,
            iconData: widget.leading,
            trailing: Icon(
              isOpen ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
              size: 20,
            ),
        ));
  }
}

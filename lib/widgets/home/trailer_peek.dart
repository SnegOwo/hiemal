import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:hiemal/api/anilist/anilist_user.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/widgets/common/image_preview.dart';
import 'package:hiemal/widgets/hiemal/frost_dialog.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal/widgets/user/contentlistwidget.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:webviewtube/webviewtube.dart';

/// Holding a poster plays the trailer right there, without leaving the page.
/// Off unless turned on in the settings: it loads YouTube.
void peekTrailer(BuildContext context, Node node, {String? poster}) {
  showFrostDialog<void>(
    context: context,
    label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    builder: (_) => TrailerPeek(
      node: node,
      poster: poster,
      onOpen: () => onNodeTap(node, 'anime', context),
    ),
  );
}

class TrailerPeek extends StatefulWidget {
  const TrailerPeek({
    super.key,
    required this.node,
    required this.onOpen,
    this.poster,
    this.find,
  });

  final Node node;
  final String? poster;
  final VoidCallback onOpen;

  /// Looks up the YouTube id; AniList unless told otherwise.
  final Future<String?> Function(int malId)? find;

  @override
  State<TrailerPeek> createState() => _TrailerPeekState();
}

class _TrailerPeekState extends State<TrailerPeek> {
  String? _video;
  bool _none = false;

  @override
  void initState() {
    super.initState();
    _find();
  }

  Future<void> _find() async {
    String? video;
    try {
      video =
          await (widget.find ?? AniListUser.trailerOf)(widget.node.id ?? 0);
    } catch (e) {
      logHiemal(e);
    }
    if (!mounted) return;
    setState(() {
      _video = video;
      _none = video == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    final poster = widget.poster;
    final video = _video;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Material(
            color: p.drift,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: HiemalShape.card,
              side: BorderSide(color: p.rime),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(fit: StackFit.expand, children: [
                  ColoredBox(color: p.snowbank),
                  if (poster != null)
                    Opacity(
                      opacity: .35,
                      child: CachedNetworkImage(
                          imageUrl: poster,
                          fit: BoxFit.cover,
                          memCacheWidth: 640,
                          errorWidget: (_, __, ___) => const SizedBox()),
                    ),
                  if (video != null)
                    // Muted: a poster must never start shouting.
                    WebviewtubePlayer(
                        key: ValueKey(video),
                        videoId: video,
                        options: const WebviewtubeOptions(
                            mute: true, enableCaption: false))
                  else
                    Center(
                      child: _none
                          ? Text('no trailer for this one.',
                              style: TextStyle(
                                  fontFamily: 'Geist',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: p.glacier))
                          : CircularProgressIndicator(
                              strokeWidth: 2, color: p.glacier),
                    ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
                child: Row(children: [
                  Expanded(
                    child: Text(getNodeTitle(widget.node),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontFamily: 'Geist',
                            fontSize: 16,
                            height: 1.25,
                            fontWeight: FontWeight.w700,
                            color: p.glacier)),
                  ),
                  if (poster != null)
                    IconButton(
                      tooltip: 'Poster',
                      icon: Icon(Icons.image_outlined, color: p.flurry),
                      onPressed: () => zoomInImage(context, poster),
                    ),
                  const SizedBox(width: 4),
                  HiemalPressable(
                    onTap: () {
                      Navigator.of(context).pop();
                      widget.onOpen();
                    },
                    child: Container(
                      height: 44,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: BoxDecoration(
                          color: p.glacier, borderRadius: HiemalShape.pill),
                      child: Text('open',
                          style: TextStyle(
                              fontFamily: 'Geist',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: p.frost)),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

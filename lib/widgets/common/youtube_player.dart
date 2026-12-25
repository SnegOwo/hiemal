import 'package:flutter/material.dart';
import 'package:webviewtube/webviewtube.dart';

/// YouTube refuses to play (error 153) unless it is told who is embedding it.
/// The package's own page has no address to tell, so YouTube's embed page is
/// opened in its place, with the website as the referrer.
class _Embed extends WebviewtubeController {
  _Embed(this.address);

  final Uri address;

  @override
  void onWebviewCreated(webViewController) {
    super.onWebviewCreated(webViewController);
    webViewController.loadRequest(address,
        headers: const {'Referer': 'https://hiemal.vercel.app/'});
  }

  // Talks to the page that is no longer there. Leaving stops the video anyway.
  @override
  void pause() {}
}

class YoutubePlayer extends StatefulWidget {
  const YoutubePlayer({super.key, required this.videoId, this.muted = false});

  final String videoId;
  final bool muted;

  static Uri addressOf(String videoId, {bool muted = false}) =>
      Uri.https('www.youtube.com', '/embed/$videoId', {
        'autoplay': '1',
        'playsinline': '1',
        'rel': '0',
        if (muted) 'mute': '1',
      });

  @override
  State<YoutubePlayer> createState() => _YoutubePlayerState();
}

class _YoutubePlayerState extends State<YoutubePlayer> {
  late final _Embed _embed =
      _Embed(YoutubePlayer.addressOf(widget.videoId, muted: widget.muted));

  @override
  void dispose() {
    _embed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      WebviewtubePlayer(videoId: widget.videoId, controller: _embed);
}

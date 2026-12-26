import 'dart:async';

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
    _there = true;
    webViewController.loadRequest(address,
        headers: const {'Referer': 'https://hiemal.vercel.app/'});
  }

  bool _there = false;
  Future<Object?> ask(String script) async =>
      _there ? webViewController.runJavaScriptReturningResult(script) : null;

  // Talks to the page that is no longer there. Leaving stops the video anyway.
  @override
  void pause() {}
}

class YoutubePlayer extends StatefulWidget {
  const YoutubePlayer(
      {super.key,
      required this.videoId,
      this.muted = false,
      this.autoplay = true,
      this.onStarted});

  final String videoId;
  final bool muted;
  final bool autoplay;

  /// Called once, when the video really moves.
  final VoidCallback? onStarted;

  static Uri addressOf(String videoId,
          {bool muted = false, bool autoplay = true}) =>
      // The address that sets no cookies until something plays.
      Uri.https('www.youtube-nocookie.com', '/embed/$videoId', {
        'autoplay': autoplay ? '1' : '0',
        'playsinline': '1',
        'rel': '0',
        if (muted) 'mute': '1',
      });

  @override
  State<YoutubePlayer> createState() => _YoutubePlayerState();
}

class _YoutubePlayerState extends State<YoutubePlayer>
    with WidgetsBindingObserver {
  late final _Embed _embed = _Embed(YoutubePlayer.addressOf(widget.videoId,
      muted: widget.muted, autoplay: widget.autoplay));
  Timer? _watch;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.onStarted != null) {
      _watch = Timer.periodic(const Duration(milliseconds: 250), _look);
    }
  }

  Future<void> _look(Timer timer) async {
    try {
      final moving = await _embed
          .ask("(document.querySelector('video')?.currentTime ?? 0) > 0");
      if (!mounted || !timer.isActive || '$moving' != 'true') return;
      timer.cancel();
      widget.onStarted?.call();
    } catch (_) {
      // The page is still loading; the next look will tell.
    }
  }

  /// A video nobody can see should not be heard either.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused) return;
    _embed.ask("document.querySelector('video')?.pause(); true").ignore();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _watch?.cancel();
    _embed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      WebviewtubePlayer(videoId: widget.videoId, controller: _embed);
}

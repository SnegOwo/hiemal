import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:hiemal/constant.dart';
import 'package:hiemal/screens/plainscreen.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/util/share_image.dart';
import 'package:hiemal/widgets/common/anime_share_card.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';

enum _ShareField {
  favourite,
  malScore,
  rank,
  popularity,
  members,
  episodes,
  genres,
  studios,
  synopsis,
  myScore,
  myStatus,
  myProgress,
}

class AnimeShareScreen extends StatefulWidget {
  const AnimeShareScreen({super.key, required this.data});

  final AnimeShareCardData data;

  @override
  State<AnimeShareScreen> createState() => _AnimeShareScreenState();
}

class _AnimeShareScreenState extends State<AnimeShareScreen> {
  final GlobalKey _cardKey = GlobalKey(debugLabel: 'anime-share-card');
  AnimeShareOptions _options = const AnimeShareOptions();
  bool _asJpeg = false;
  bool _busy = false;
  bool _posterReady = false;
  bool _precacheStarted = false;

  AnimeShareCardData get _data => widget.data;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precacheStarted) {
      _precacheStarted = true;
      _precachePoster();
    }
  }

  Future<void> _precachePoster() async {
    final url = _data.posterUrl;
    if (url != null && url.isNotEmpty) {
      try {
        await precacheImage(CachedNetworkImageProvider(url), context)
            .timeout(const Duration(seconds: 10));
      } catch (_) {
        // The card has its own fallback; capture can still proceed.
      }
    }
    if (mounted) {
      setState(() => _posterReady = true);
    }
  }

  List<(String, _ShareField, bool)> get _fields {
    final isAnime = _data.isAnime;
    final hasTotal = isAnime
        ? _data.totalEpisodes != null
        : _data.totalChapters != null;
    final hasCredits = isAnime
        ? _data.studios.isNotEmpty
        : _data.authors.isNotEmpty;
    return [
      ('My favourite', _ShareField.favourite, true),
      ('MAL score', _ShareField.malScore, _data.malScore != null),
      ('Rank', _ShareField.rank, _data.rank != null),
      ('Popularity', _ShareField.popularity, _data.popularity != null),
      ('Members', _ShareField.members, _data.members != null),
      (isAnime ? 'Episodes' : 'Chapters', _ShareField.episodes, hasTotal),
      ('Genres', _ShareField.genres, _data.genres.isNotEmpty),
      (isAnime ? 'Studio' : 'Author', _ShareField.studios, hasCredits),
      ('Synopsis', _ShareField.synopsis, _data.synopsis != null),
      ('My score', _ShareField.myScore, _data.myScore != null),
      ('My status', _ShareField.myStatus, _data.myStatus != null),
      ('My progress', _ShareField.myProgress, _data.myProgress != null),
    ];
  }

  bool _isEnabled(_ShareField field) {
    switch (field) {
      case _ShareField.favourite:
        return _options.favourite;
      case _ShareField.malScore:
        return _options.malScore;
      case _ShareField.rank:
        return _options.rank;
      case _ShareField.popularity:
        return _options.popularity;
      case _ShareField.members:
        return _options.members;
      case _ShareField.episodes:
        return _options.episodes;
      case _ShareField.genres:
        return _options.genres;
      case _ShareField.studios:
        return _options.studios;
      case _ShareField.synopsis:
        return _options.synopsis;
      case _ShareField.myScore:
        return _options.myScore;
      case _ShareField.myStatus:
        return _options.myStatus;
      case _ShareField.myProgress:
        return _options.myProgress;
    }
  }

  void _toggle(_ShareField field, bool value) {
    setState(() {
      switch (field) {
        case _ShareField.favourite:
          _options = _options.copyWith(favourite: value);
          break;
        case _ShareField.malScore:
          _options = _options.copyWith(malScore: value);
          break;
        case _ShareField.rank:
          _options = _options.copyWith(rank: value);
          break;
        case _ShareField.popularity:
          _options = _options.copyWith(popularity: value);
          break;
        case _ShareField.members:
          _options = _options.copyWith(members: value);
          break;
        case _ShareField.episodes:
          _options = _options.copyWith(episodes: value);
          break;
        case _ShareField.genres:
          _options = _options.copyWith(genres: value);
          break;
        case _ShareField.studios:
          _options = _options.copyWith(studios: value);
          break;
        case _ShareField.synopsis:
          _options = _options.copyWith(synopsis: value);
          break;
        case _ShareField.myScore:
          _options = _options.copyWith(myScore: value);
          break;
        case _ShareField.myStatus:
          _options = _options.copyWith(myStatus: value);
          break;
        case _ShareField.myProgress:
          _options = _options.copyWith(myProgress: value);
          break;
      }
    });
  }

  String get _baseFileName {
    return '${HiemalShareImage.safeFileName(_data.title, maxLength: 40)}_hiemal';
  }

  Future<Uint8List> _render() async {
    final png = await HiemalShareImage.capturePng(_cardKey, pixelRatio: 3.0);
    if (_asJpeg) {
      return HiemalShareImage.encodeJpeg(png, quality: 92);
    }
    return png;
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _render();
      final ext = _asJpeg ? 'jpg' : 'png';
      final name = '${_baseFileName}_${DateTime.now().millisecondsSinceEpoch}.$ext';
      final where = await HiemalShareImage.saveToGallery(
        bytes,
        fileName: name,
        asJpeg: _asJpeg,
      );
      showToast('Saved to $where');
    } catch (e) {
      debugPrint('share card save failed: $e');
      showToast('Could not save the image');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await _render();
      final ext = _asJpeg ? 'jpg' : 'png';
      final name = '${_baseFileName}_${DateTime.now().millisecondsSinceEpoch}.$ext';
      await HiemalShareImage.share(
        bytes,
        fileName: name,
        subject: '${_data.title} - Hiemal',
        text: '${_data.title} - Hiemal',
      );
    } catch (e) {
      debugPrint('share card share failed: $e');
      showToast('Could not share the image');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = HiemalPalette.of(context);
    return TitlebarScreen(
      Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 760;
                final preview = _preview(palette);
                final controls = _controls(palette);
                if (wide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 5, child: preview),
                      Container(width: 1, color: palette.rime),
                      Expanded(flex: 4, child: controls),
                    ],
                  );
                }
                return Column(
                  children: [
                    SizedBox(height: 340, child: preview),
                    Container(height: 1, color: palette.rime),
                    Expanded(child: controls),
                  ],
                );
              },
            ),
          ),
          _bottomBar(palette),
        ],
      ),
      autoIncludeSearch: false,
      appbarTitle: 'Share card',
    );
  }

  Widget _preview(HiemalPalette palette) {
    return Container(
      key: const ValueKey('share-card-preview'),
      color: palette.frost,
      padding: const EdgeInsets.all(18),
      child: Center(
        child: AnimatedOpacity(
          opacity: _posterReady ? 1 : 0.45,
          duration: HiemalMotion.standard,
          child: FittedBox(
            fit: BoxFit.contain,
            child: RepaintBoundary(
              key: _cardKey,
              child: HiemalAnimeShareCard(
                data: _data,
                options: _options,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _controls(HiemalPalette palette) {
    final available = _fields.where((e) => e.$3).toList();
    final hasPersonal = _data.hasAnyPersonal;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'CUSTOMISE',
            style: TextStyle(
              fontFamily: 'Geist',
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.6,
              color: palette.flurry,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Pick what appears on the card. The preview updates live.',
            style: TextStyle(
              fontFamily: 'Geist',
              fontSize: 12,
              height: 1.3,
              color: palette.flurry,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final field in available)
                _OptionChip(
                  label: field.$1,
                  selected: _isEnabled(field.$2),
                  onTap: () => _toggle(field.$2, !_isEnabled(field.$2)),
                ),
            ],
          ),
          if (!hasPersonal) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.snowbank,
                borderRadius: HiemalShape.tile,
                border: Border.all(color: palette.rime),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 16, color: palette.flurry),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Add this title to your list to include your score, status and progress.',
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 12,
                        height: 1.3,
                        color: palette.flurry,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Icon(Icons.aspect_ratio_rounded,
                  size: 14, color: palette.flurry),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '1080 px wide · height follows content',
                  style: TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 11,
                    color: palette.flurry,
                  ),
                ),
              ),
              Text(
                _asJpeg ? 'JPG' : 'PNG',
                style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: palette.glacier,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bottomBar(HiemalPalette palette) {
    final ready = _posterReady && !_busy;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: BoxDecoration(
          color: palette.frost,
          border: Border(top: BorderSide(color: palette.rime)),
        ),
        child: Row(
          children: [
            _FormatToggle(
              asJpeg: _asJpeg,
              enabled: !_busy,
              onChanged: (value) => setState(() => _asJpeg = value),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _ActionButton(
                icon: Icons.download_rounded,
                label: 'Save',
                enabled: ready,
                primary: false,
                onTap: _save,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ActionButton(
                icon: _busy ? null : Icons.ios_share_rounded,
                label: 'Share',
                enabled: ready,
                primary: true,
                busy: _busy,
                onTap: _share,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionChip extends StatelessWidget {
  const _OptionChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = HiemalPalette.of(context);
    return HiemalPressable(
      onTap: onTap,
      borderRadius: HiemalShape.pill,
      haptic: false,
      child: AnimatedContainer(
        duration: HiemalMotion.reveal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? palette.glacier : palette.snowbank,
          borderRadius: HiemalShape.pill,
          border: Border.all(
            color: selected ? palette.glacier : palette.rimeStrong,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? Icons.check_rounded : Icons.add_rounded,
              size: 14,
              color: selected ? palette.frost : palette.flurry,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? palette.frost : palette.glacier,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormatToggle extends StatelessWidget {
  const _FormatToggle({
    required this.asJpeg,
    required this.enabled,
    required this.onChanged,
  });

  final bool asJpeg;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = HiemalPalette.of(context);
    Widget item(String label, bool jpeg) {
      final selected = asJpeg == jpeg;
      return HiemalPressable(
        onTap: enabled ? () => onChanged(jpeg) : null,
        borderRadius: HiemalShape.pill,
        haptic: false,
        child: AnimatedContainer(
          duration: HiemalMotion.reveal,
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? palette.glacier : Colors.transparent,
            borderRadius: HiemalShape.pill,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Geist',
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
              color: selected ? palette.frost : palette.flurry,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: HiemalShape.pill,
        border: Border.all(color: palette.rimeStrong),
        color: palette.snowbank,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          item('PNG', false),
          item('JPG', true),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.primary,
    required this.onTap,
    this.busy = false,
  });

  final IconData? icon;
  final String label;
  final bool enabled;
  final bool primary;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = HiemalPalette.of(context);
    final fg = primary ? palette.frost : palette.glacier;
    return HiemalPressable(
      onTap: enabled ? onTap : null,
      borderRadius: HiemalShape.pill,
      haptic: false,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Container(
          height: 44,
          decoration: BoxDecoration(
            color: primary ? palette.glacier : palette.snowbank,
            borderRadius: HiemalShape.pill,
            border: Border.all(
              color: primary ? palette.glacier : palette.rimeStrong,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (busy)
                SizedBox(
                  width: 15,
                  height: 15,
                  child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                )
              else if (icon != null)
                Icon(icon, size: 17, color: fg),
              if (busy || icon != null) const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

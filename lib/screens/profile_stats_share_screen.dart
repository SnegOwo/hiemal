import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:hiemal/constant.dart';
import 'package:hiemal/screens/plainscreen.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/util/profile_stats_share_data.dart';
import 'package:hiemal/util/share_image.dart';
import 'package:hiemal/widgets/common/profile_stats_share_card.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';

enum _StatsField {
  identity,
  headline,
  entries,
  meanScore,
  days,
  statuses,
  formats,
  scores,
  genres,
  studios,
  sources,
  likedHated,
  monthly,
}

class ProfileStatsShareScreen extends StatefulWidget {
  const ProfileStatsShareScreen({super.key, required this.data});

  final ProfileStatsShareData data;

  @override
  State<ProfileStatsShareScreen> createState() => _ProfileStatsShareScreenState();
}

class _ProfileStatsShareScreenState extends State<ProfileStatsShareScreen> {
  final GlobalKey _cardKey = GlobalKey(debugLabel: 'profile-stats-share-card');
  ProfileStatsShareOptions _options = const ProfileStatsShareOptions();
  bool _asJpeg = false;
  bool _busy = false;
  bool _imagesReady = false;
  bool _precacheStarted = false;

  ProfileStatsShareData get _data => widget.data;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precacheStarted) {
      _precacheStarted = true;
      _precacheImages();
    }
  }

  Future<void> _precacheImages() async {
    final urls = <String>{
      if (_data.avatarUrl != null && _data.avatarUrl!.isNotEmpty)
        _data.avatarUrl!,
      for (final pick in _data.likedHated)
        if (pick.posterUrl != null && pick.posterUrl!.isNotEmpty)
          pick.posterUrl!,
      if (_data.monthly?.favoritePicture != null &&
          _data.monthly!.favoritePicture!.isNotEmpty)
        _data.monthly!.favoritePicture!,
    };
    await Future.wait([
      for (final url in urls)
        precacheImage(CachedNetworkImageProvider(url), context)
            .timeout(const Duration(seconds: 10))
            .catchError((_) {}),
    ]);
    if (mounted) setState(() => _imagesReady = true);
  }

  List<(String, _StatsField, bool)> get _fields => [
        ('Profile', _StatsField.identity, true),
        ('So far total', _StatsField.headline, _data.headlineValue != null),
        ('Entries', _StatsField.entries, _data.entries != null),
        ('Mean score', _StatsField.meanScore, _data.meanScore != null),
        ('Days', _StatsField.days, _data.days != null),
        ('Status split', _StatsField.statuses, _data.statuses.isNotEmpty),
        ('Formats', _StatsField.formats, _data.formats.isNotEmpty),
        ('Score chart', _StatsField.scores, _data.hasScores),
        ('Genres', _StatsField.genres, _data.genres.isNotEmpty),
        (
          _data.category == 'anime' ? 'Studios' : 'Authors',
          _StatsField.studios,
          _data.studios.isNotEmpty
        ),
        ('Sources', _StatsField.sources, _data.sources.isNotEmpty),
        ('Liked / hated', _StatsField.likedHated, _data.likedHated.isNotEmpty),
        ('Monthly', _StatsField.monthly, _data.monthly != null),
      ];

  bool _isEnabled(_StatsField field) {
    switch (field) {
      case _StatsField.identity:
        return _options.identity;
      case _StatsField.headline:
        return _options.headline;
      case _StatsField.entries:
        return _options.entries;
      case _StatsField.meanScore:
        return _options.meanScore;
      case _StatsField.days:
        return _options.days;
      case _StatsField.statuses:
        return _options.statuses;
      case _StatsField.formats:
        return _options.formats;
      case _StatsField.scores:
        return _options.scores;
      case _StatsField.genres:
        return _options.genres;
      case _StatsField.studios:
        return _options.studios;
      case _StatsField.sources:
        return _options.sources;
      case _StatsField.likedHated:
        return _options.likedHated;
      case _StatsField.monthly:
        return _options.monthly;
    }
  }

  void _toggle(_StatsField field, bool value) {
    setState(() {
      switch (field) {
        case _StatsField.identity:
          _options = _options.copyWith(identity: value);
          break;
        case _StatsField.headline:
          _options = _options.copyWith(headline: value);
          break;
        case _StatsField.entries:
          _options = _options.copyWith(entries: value);
          break;
        case _StatsField.meanScore:
          _options = _options.copyWith(meanScore: value);
          break;
        case _StatsField.days:
          _options = _options.copyWith(days: value);
          break;
        case _StatsField.statuses:
          _options = _options.copyWith(statuses: value);
          break;
        case _StatsField.formats:
          _options = _options.copyWith(formats: value);
          break;
        case _StatsField.scores:
          _options = _options.copyWith(scores: value);
          break;
        case _StatsField.genres:
          _options = _options.copyWith(genres: value);
          break;
        case _StatsField.studios:
          _options = _options.copyWith(studios: value);
          break;
        case _StatsField.sources:
          _options = _options.copyWith(sources: value);
          break;
        case _StatsField.likedHated:
          _options = _options.copyWith(likedHated: value);
          break;
        case _StatsField.monthly:
          _options = _options.copyWith(monthly: value);
          break;
      }
    });
  }

  String get _baseFileName =>
      '${HiemalShareImage.safeFileName(_data.name, maxLength: 40)}_hiemal_stats';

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
      debugPrint('stats share card save failed: $e');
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
        subject: 'Profile stats - Hiemal',
        text: 'Profile stats - Hiemal',
      );
    } catch (e) {
      debugPrint('stats share card share failed: $e');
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
                    Expanded(flex: 5, child: preview),
                    Container(height: 1, color: palette.rime),
                    Expanded(flex: 4, child: controls),
                  ],
                );
              },
            ),
          ),
          _bottomBar(palette),
        ],
      ),
      autoIncludeSearch: false,
      appbarTitle: 'Share stats',
    );
  }

  Widget _preview(HiemalPalette palette) {
    return Container(
      key: const ValueKey('stats-share-card-preview'),
      color: palette.frost,
      padding: const EdgeInsets.all(18),
      child: SingleChildScrollView(
        child: Center(
          child: FittedBox(
            fit: BoxFit.fitWidth,
            alignment: Alignment.topCenter,
            child: AnimatedOpacity(
              opacity: _imagesReady ? 1 : 0.45,
              duration: HiemalMotion.standard,
              child: RepaintBoundary(
                key: _cardKey,
                child: ProfileStatsShareCard(
                  data: _data,
                  options: _options,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _controls(HiemalPalette palette) {
    final available = _fields.where((e) => e.$3).toList();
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
          if (_data.monthly == null) ...[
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
                      'Monthly activity comes from the MyAnimeList history feed and is not available for this profile provider.',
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
    final ready = _imagesReady && !_busy;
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

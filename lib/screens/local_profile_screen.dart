import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:hiemal/api/auth/auth.dart';
import 'package:hiemal/constant.dart';
import 'package:hiemal/generated/l10n.dart';
import 'package:hiemal/screens/contentdetailedscreen.dart';
import 'package:hiemal/pages/settings_page.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/util/android_widget_service.dart';
import 'package:hiemal/util/local_profile_service.dart';
import 'package:hiemal/widgets/hiemal/fade_strip.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal/widgets/hiemal/stagger.dart';
import 'package:hiemal/widgets/user/stats_screen.dart';

/// Shown instead of the MAL profile when the user picked the private path.
class LocalProfileScreen extends StatefulWidget {
  /// Center nav tab: only the status-grouped entry lists, no profile card.
  final bool listOnly;

  /// Test seam for the connect row; defaults to the real MAL sign-in.
  final VoidCallback? onConnectTap;
  const LocalProfileScreen({super.key, this.listOnly = false, this.onConnectTap});

  @override
  State<LocalProfileScreen> createState() => _LocalProfileScreenState();
}

class _LocalProfileScreenState extends State<LocalProfileScreen>
    with WidgetsBindingObserver {
  final service = LocalProfileService.i;
  File? _avatar;
  Map<String, int> _counts = {};
  LocalStats? _stats;
  String _selectedStatus = 'watching';
  bool _posterMode = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    service.addListener(_onLocalChanged);
    _load();
  }

  void _onLocalChanged() {
    if (mounted) _load();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load();
    }
  }

  @override
  void dispose() {
    service.removeListener(_onLocalChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _load() async {
    // Sync stats first: the screen must render even if storage is unavailable.
    _counts = service.statusCounts();
    _stats = service.stats();
    final present = service.presentStatuses();
    if (!present.contains(_selectedStatus)) {
      _selectedStatus = present.isEmpty ? 'watching' : present.first;
    }
    if (mounted) setState(() {});
    try {
      _avatar = await service.avatarFile();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _pickPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null) return;
    await service.setPicture(picked.path);
    final avatar = await service.avatarFile();
    // The ticket reuses avatar.<ext>, so drop the old cached bytes.
    if (avatar != null) await FileImage(avatar).evict();
    await _load();
  }

  Future<void> _rename() async {
    final controller =
        TextEditingController(text: '${service.profile?['name'] ?? ''}');
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('your name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('save'),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      await service.rename(name);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = HiemalPalette.of(context);
    final name = '${service.profile?['name'] ?? 'you'}';
    final joined = '${service.profile?['createdAt'] ?? ''}'.split('T').first;

    if (widget.listOnly) {
      return Scaffold(
        backgroundColor: scheme.frost,
        appBar: AppBar(
          title: Text('your lists'),
          actions: [
            IconButton(
              tooltip: _posterMode ? 'list view' : '2-column posters',
              icon: Icon(
                _posterMode
                    ? Icons.view_list_rounded
                    : Icons.grid_view_rounded,
              ),
              onPressed: () => setState(() => _posterMode = !_posterMode),
            ),
          ],
        ),
        body: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
              children: [
                _statusTabs(scheme),
                const SizedBox(height: 10),
                if (_posterMode)
                  _posterGrid(scheme)
                else
                  ..._entryRows(scheme),
              ],
            ),
            const HiemalBelowBarFade(
                top: 0, height: HiemalFadeStrip.profileTail),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: scheme.frost,
      appBar: AppBar(
        title: Text('hiemal'),
        actions: [
          IconButton(
            tooltip: 'settings',
            icon: const Icon(Icons.settings_rounded),
            onPressed: () =>
                gotoPage(context: context, newPage: SettingsPage()),
          ),
        ],
      ),
      body: Stack(
        children: [
          ListView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
        children: [
          HiemalStagger(
            index: 0,
            child: _TicketCard(
              name: name,
              avatar: _avatar,
              avatarIcon: _avatarIcon(service.avatarKey),
              joined: joined,
              onPhoto: _pickPhoto,
            ),
          ),
          const SizedBox(height: 14),
          HiemalStagger(
            index: 1,
            child: _ConnectMalRow(
              label: S.current.intro_connect_mal,
              subtext: Localizations.localeOf(context).languageCode == 'fr'
                  ? 'synchronise ta liste locale avec myanimelist'
                  : 'syncs your local list to MyAnimeList',
              onTap: widget.onConnectTap ?? MalAuth.handleSignIn,
            ),
          ),
          const SizedBox(height: 8),
          HiemalStagger(
              index: 1,
              child: _ActionRow(
                icon: Icons.settings_rounded,
                label: 'settings',
                onTap: () =>
                    gotoPage(context: context, newPage: SettingsPage()),
              )),
          const SizedBox(height: 22),
          Text('your stuff',
              style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: scheme.flurry,
              )),
          const SizedBox(height: 10),
          HiemalStagger(
              index: 1,
              child: ProfileStatsCard(rows: [
                (
                  ProfileStat('watched', '${service.watchedCount}',
                      hint: 'all time'),
                  ProfileStat('completed', '${_counts['completed'] ?? 0}',
                      hint: 'nice')
                ),
                (
                  ProfileStat('watching', '${_counts['watching'] ?? 0}',
                      hint: 'right now'),
                  ProfileStat('planned', '${_counts['plan_to_watch'] ?? 0}',
                      hint: 'later')
                ),
                (
                  ProfileStat(
                      'mean score',
                      _stats?.meanScore?.toStringAsFixed(1) ?? '?',
                      hint: 'your scores'),
                  ProfileStat('episodes', '${_stats?.totalEpisodes ?? 0}',
                      hint: 'so far')
                ),
              ])),
          if ((_stats?.genreCounts.length ?? 0) > 0) ...[
            const SizedBox(height: 10),
            Text(
              'top genres: ${_stats!.genreCounts.keys.take(5).join(', ')}',
              style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: scheme.flurry,
              ),
            ),
          ],
          const SizedBox(height: 22),
          HiemalStagger(
              index: 2,
              child: _ActionRow(
                icon: Icons.photo_camera_rounded,
                label: 'change photo',
                onTap: _pickPhoto,
              )),
          HiemalStagger(
              index: 3,
              child: _ActionRow(
                icon: Icons.edit_rounded,
                label: 'change name',
                onTap: _rename,
              )),
          HiemalStagger(
              index: 4,
              child: _ActionRow(
                icon: Icons.ios_share_rounded,
                label: 'export my data',
                onTap: () => service.export(),
              )),
          const SizedBox(height: 22),
          Text('your lists',
              style: TextStyle(
                fontFamily: 'Geist',
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: scheme.flurry,
              )),
          const SizedBox(height: 10),
          _statusTabs(scheme),
          const SizedBox(height: 10),
          ..._entryRows(scheme),
          const SizedBox(height: 14),
          Text(
            'local profile — friends, clubs and MAL sync need a MyAnimeList account, so they stay off here. everything below lives only on this device',
            style: TextStyle(
              fontFamily: 'Geist',
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: scheme.flurry,
            ),
          ),
        ],
          ),
          const HiemalBelowBarFade(
              top: 0, height: HiemalFadeStrip.profileTail),
        ],
      ),
    );
  }

  IconData _avatarIcon(String? key) {
    switch (key) {
      case 'snow':
        return Icons.ac_unit_rounded;
      case 'penguin':
        return Icons.pets_rounded;
      case 'star':
        return Icons.star_rounded;
      default:
        return Icons.person_rounded;
    }
  }

  Widget _statusTabs(HiemalPalette scheme) {
    final statuses = service.presentStatuses();
    if (statuses.isEmpty) return const SizedBox.shrink();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final status in statuses)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: HiemalPressable(
                borderRadius: HiemalShape.pill,
                onTap: () => setState(() => _selectedStatus = status),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: status == _selectedStatus
                        ? scheme.snowbank
                        : scheme.drift,
                    borderRadius: HiemalShape.pill,
                    border: Border.all(color: scheme.rime),
                  ),
                  child: Text(
                    '$status · ${_counts[status] ?? 0}',
                    style: TextStyle(
                      fontFamily: 'Geist',
                      fontSize: 13,
                      fontWeight: status == _selectedStatus
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: scheme.glacier,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _entryRows(HiemalPalette scheme) {
    final entries = service.entriesByStatus(_selectedStatus);
    final style = TextStyle(
      fontFamily: 'Geist',
      fontSize: 14,
      fontWeight: FontWeight.w500,
      color: scheme.glacier,
    );
    if (entries.isEmpty) {
      return [
        Text(
          'nothing here yet — entries you track on this device will show up here',
          style: style.copyWith(color: scheme.flurry, fontSize: 13),
        ),
      ];
    }
    return [
      for (final entry in entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: HiemalPressable(
            borderRadius: HiemalShape.tile,
            onTap: () => _openEntry(entry),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.drift,
                borderRadius: HiemalShape.tile,
              ),
              child: Row(
                children: [
                  _posterThumb(entry, scheme),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${entry['title'] ?? 'entry #${entry['id'] ?? ''}'}',
                          style: style,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [
                            if ((entry['episodes'] as num?) != null)
                              '${entry['episodes']} eps',
                            if (((entry['score'] as num?)?.toInt() ?? 0) > 0)
                              'score ${entry['score']}',
                            if (entry['status'] != null)
                              '${entry['status']}'.replaceAll('_', ' '),
                          ].join(' · '),
                          style:
                              style.copyWith(color: scheme.flurry, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ];
  }

  Widget _posterGrid(HiemalPalette scheme) {
    final entries = service.entriesByStatus(_selectedStatus);
    if (entries.isEmpty) {
      return Text(
        'nothing here yet — entries you track on this device will show up here',
        style: TextStyle(
          fontFamily: 'Geist',
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: scheme.flurry,
        ),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: entries.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 2 / 3,
      ),
      itemBuilder: (context, index) {
        final entry = entries[index];
        return _LocalPosterTile(
          entry: entry,
          scheme: scheme,
          onTap: () => _openEntry(entry),
          onDelta: (delta) => _changeLocalEpisodes(entry, delta),
        );
      },
    );
  }

  Future<void> _changeLocalEpisodes(
      Map<String, dynamic> entry, int delta) async {
    final id = (entry['id'] as num?)?.toInt();
    if (id == null) return;
    final current = (entry['episodes'] as num?)?.toInt() ?? 0;
    final next = (current + delta).clamp(0, 1 << 30).toInt();
    final rawGenres = entry['genres'];
    final genres = rawGenres is List
        ? rawGenres
            .map((g) => g is Map ? g['name'] : g)
            .whereType<String>()
            .toList()
        : null;
    await service.recordWatched(
      id,
      entry['title'] as String?,
      episodes: next,
      status: (entry['status'] as String?) ?? 'watching',
      score: (entry['score'] as num?)?.toInt(),
      genres: genres,
      picture: entry['picture'] as String?,
      category: entry['category'] as String?,
    );
    AndroidWidgets.syncSoon();
  }

  Widget _posterThumb(Map<String, dynamic> entry, HiemalPalette scheme) {
    final picture = entry['picture'] as String?;
    final radius = BorderRadius.circular(12);
    final placeholder = Container(
      width: 56,
      height: 72,
      color: scheme.drift,
      child: Icon(Icons.movie_outlined, size: 22, color: scheme.flurry),
    );
    return ClipRRect(
      borderRadius: radius,
      child: SizedBox(
        width: 56,
        height: 72,
        child: (picture == null || picture.isEmpty || picture == 'null')
            ? placeholder
            : CachedNetworkImage(
                imageUrl: picture,
                width: 56,
                height: 72,
                fit: BoxFit.cover,
                memCacheWidth: 112,
                placeholder: (context, url) => placeholder,
                errorWidget: (context, url, error) => placeholder,
              ),
      ),
    );
  }

  Future<void> _openEntry(Map<String, dynamic> entry) async {
    final id = (entry['id'] as num?)?.toInt();
    if (id == null) return;
    final picture = entry['picture'] as String?;
    await gotoPage(
      context: context,
      newPage: ContentDetailedScreen(
        category: '${entry['category'] ?? 'anime'}',
        id: id,
        node: Node(
          id: id,
          title: entry['title'] as String?,
          mainPicture: (picture != null && picture.isNotEmpty)
              ? Picture(medium: picture, large: picture)
              : null,
        ),
      ),
    );
    if (mounted) _load();
  }
}

class _LocalPosterTile extends StatelessWidget {
  const _LocalPosterTile({
    required this.entry,
    required this.scheme,
    required this.onTap,
    required this.onDelta,
  });

  final Map<String, dynamic> entry;
  final HiemalPalette scheme;
  final VoidCallback onTap;
  final ValueChanged<int> onDelta;

  @override
  Widget build(BuildContext context) {
    final picture = entry['picture'] as String?;
    final hasPicture = picture != null && picture.isNotEmpty && picture != 'null';
    final placeholder = Container(
      color: scheme.snowbank,
      child: Icon(Icons.movie_outlined, size: 28, color: scheme.flurry),
    );
    final episodes = (entry['episodes'] as num?)?.toInt() ?? 0;
    return Stack(
      children: [
        Positioned.fill(
          child: HiemalPressable(
            borderRadius: HiemalShape.tile,
            onTap: onTap,
            child: ClipRRect(
              borderRadius: HiemalShape.tile,
              child: hasPicture
                  ? CachedNetworkImage(
                      imageUrl: picture,
                      fit: BoxFit.cover,
                      memCacheWidth: 360,
                      placeholder: (context, url) => placeholder,
                      errorWidget: (context, url, error) => placeholder,
                    )
                  : placeholder,
            ),
          ),
        ),
        Positioned(
          left: 6,
          right: 6,
          bottom: 6,
          child: _LocalEpisodeControls(
            episodes: episodes,
            onDelta: onDelta,
          ),
        ),
      ],
    );
  }
}

class _LocalEpisodeControls extends StatelessWidget {
  const _LocalEpisodeControls({
    required this.episodes,
    required this.onDelta,
  });

  final int episodes;
  final ValueChanged<int> onDelta;

  Widget _step(IconData icon, int delta, String semanticLabel) {
    return HiemalPressable(
      onTap: () => onDelta(delta),
      borderRadius: BorderRadius.circular(99),
      semanticLabel: semanticLabel,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: const Color(0xD90A0A0A),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0x40FFFFFF)),
        ),
        child: Icon(icon, size: 16, color: Colors.white),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _step(Icons.remove_rounded, -1, 'Decrease watched episodes'),
        const SizedBox(width: 4),
        Expanded(
          child: Container(
            height: 28,
            decoration: BoxDecoration(
              color: const Color(0xD90A0A0A),
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: const Color(0x40FFFFFF)),
            ),
            child: Center(
              child: Text(
                'EP $episodes',
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: const TextStyle(
                  fontFamily: 'Geist',
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        _step(Icons.add_rounded, 1, 'Increase watched episodes'),
      ],
    );
  }
}

/// Connect-MAL entry under the ticket card: same sync icon as onboarding.
class _ConnectMalRow extends StatelessWidget {
  final String label;
  final String subtext;
  final VoidCallback onTap;
  const _ConnectMalRow(
      {required this.label, required this.subtext, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = HiemalPalette.of(context);
    return HiemalPressable(
      borderRadius: HiemalShape.pill,
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: scheme.drift,
          borderRadius: HiemalShape.pill,
          border: Border.all(color: scheme.rimeStrong),
        ),
        child: Row(
          children: [
            Icon(Icons.sync_rounded, size: 20, color: scheme.glacier),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: scheme.glacier,
                      )),
                  Text(subtext,
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: scheme.flurry,
                      )),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: scheme.flurry),
          ],
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _ActionRow(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = HiemalPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scheme.drift,
        borderRadius: HiemalShape.tile,
        clipBehavior: Clip.antiAlias,
        child: HiemalPressable(
          borderRadius: HiemalShape.tile,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: scheme.snowbank,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 16, color: scheme.glacier),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(label,
                      style: TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: scheme.glacier,
                      )),
                ),
                Icon(Icons.chevron_right_rounded, color: scheme.flurry),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The local profile as a ticket stub: serrated edge, vertical label,
/// oversized watermark and a big name.
class _TicketCard extends StatelessWidget {
  final String name;
  final File? avatar;
  final IconData avatarIcon;
  final String joined;
  final VoidCallback onPhoto;

  const _TicketCard({
    required this.name,
    required this.avatar,
    required this.avatarIcon,
    required this.joined,
    required this.onPhoto,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = HiemalPalette.of(context);
    return AspectRatio(
      aspectRatio: 1.55,
      child: CustomPaint(
        painter: _TicketPainter(
          surface: scheme.drift,
          line: scheme.rime,
          background: scheme.frost,
        ),
        child: ClipRRect(
          borderRadius: HiemalShape.card,
          child: Stack(
            children: [
              Positioned(
                left: -10,
                bottom: -40,
                child: Text(
                  'h',
                  style: TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 180,
                    height: 1,
                    fontWeight: FontWeight.w800,
                    color: scheme.glacier.withValues(alpha: 0.04),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 66, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('local profile',
                        style: TextStyle(
                          fontFamily: 'Geist',
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                          color: scheme.flurry,
                        )),
                    const Spacer(),
                    HiemalPressable(
                      onTap: onPhoto,
                      child: Container(
                        width: 74,
                        height: 74,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: scheme.snowbank,
                          border: Border.all(color: scheme.rime, width: 1.5),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: avatar != null
                            ? Image.file(avatar!, fit: BoxFit.cover)
                            : Icon(avatarIcon,
                                size: 34, color: scheme.glacier),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: scheme.glacier,
                        )),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text('USR #LOCAL',
                            style: TextStyle(
                              fontFamily: 'Geist',
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: scheme.flurry,
                            )),
                        if (joined.isNotEmpty) ...[
                          const SizedBox(width: 10),
                          Text(joined,
                              style: TextStyle(
                                fontFamily: 'Geist',
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: scheme.flurry,
                              )),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 6,
                top: 0,
                bottom: 0,
                child: Center(
                  child: RotatedBox(
                    quarterTurns: 3,
                    child: Text('HIEMAL',
                        style: TextStyle(
                          fontFamily: 'Geist',
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 5,
                          color: scheme.flurry,
                        )),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TicketPainter extends CustomPainter {
  final Color surface;
  final Color line;
  final Color background;
  _TicketPainter(
      {required this.surface, required this.line, required this.background});

  @override
  void paint(Canvas canvas, Size size) {
    final card = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(HiemalShape.radiusCard),
    );
    canvas.drawRRect(card, Paint()..color = surface);

    final x = size.width - 52;
    final dash = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (double y = 18; y < size.height - 18; y += 9) {
      canvas.drawLine(Offset(x, y), Offset(x, y + 4), dash);
    }

    final notch = Paint()..color = background;
    canvas.drawCircle(Offset(x, 0), 10, notch);
    canvas.drawCircle(Offset(x, size.height), 10, notch);
  }

  @override
  bool shouldRepaint(_TicketPainter oldDelegate) =>
      oldDelegate.surface != surface ||
      oldDelegate.line != line ||
      oldDelegate.background != background;
}

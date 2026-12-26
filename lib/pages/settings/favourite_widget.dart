import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hiemal/api/maluser.dart';
import 'package:hiemal/constant.dart' show showToast;
import 'package:hiemal/pages/settings/optiontile.dart';
import 'package:hiemal/pages/settings/settingheader.dart';
import 'package:hiemal/screens/three_by_three_screen.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/util/local_profile_service.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';
import 'package:hiemal_commons/hiemal_commons.dart';
import 'package:image_picker/image_picker.dart';

/// Designs the "Hiemal Favourite" home-screen widget: which show, on what
/// background, with or without its name. The preview is the widget itself.
class FavouriteWidgetPage extends StatefulWidget {
  const FavouriteWidgetPage({super.key});

  @override
  State<FavouriteWidgetPage> createState() => _FavouriteWidgetPageState();
}

class _FavouriteWidgetPageState extends State<FavouriteWidgetPage> {
  static const _channel = MethodChannel('com.sneg.hiemal/native');
  static const _grounds = [
    ('poster', 'its poster'),
    ('photo', 'my picture'),
    ('snow', 'snow'),
  ];

  Map<String, dynamic> _design = {'background': 'poster', 'words': true};
  Uint8List? _wide, _small;
  bool _hasPhoto = false;

  /// What it is busy with, said on the page; null when it is done.
  String? _doing;
  bool get _busy => _doing != null;

  bool get _chosen => '${_design['title'] ?? ''}'.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = await _channel.invokeMethod<String>('getFavouriteWidget');
      if (raw != null) {
        _design = {..._design, ...jsonDecode(raw) as Map<String, dynamic>};
        _hasPhoto = _design['photo'] == true;
      }
      await _draw();
    } catch (e) {
      logHiemal(e);
    }
  }

  Future<void> _draw() async {
    Future<Uint8List?> draw(int width, int height) =>
        _channel.invokeMethod<Uint8List>(
            'drawFavouriteWidget', {'width': width, 'height': height});
    final wide = await draw(330, 156), small = await draw(156, 156);
    if (!mounted) return;
    setState(() {
      _wide = wide;
      _small = small;
    });
  }

  Future<void> _change(Map<String, dynamic> change,
      {Uint8List? poster, Uint8List? photo}) async {
    setState(() => _design = {..._design, ...change});
    try {
      await _channel.invokeMethod('setFavouriteWidget', {
        'design': jsonEncode(_design),
        if (poster != null) 'poster': poster,
        if (photo != null) 'photo': photo,
      });
      await _draw();
    } catch (e) {
      logHiemal(e);
      showToast("couldn't change the widget");
    }
  }

  Future<List<GridPick>> _titles() async {
    final local = LocalProfileService.i;
    if (local.useLocal) {
      return [
        for (final entry in local.watched.values)
          if (entry is Map &&
              entry['category'] != 'manga' &&
              int.tryParse('${entry['id']}') != null)
            GridPick(
              id: int.parse('${entry['id']}'),
              title: '${entry['title'] ?? ''}',
              poster: entry['picture'] as String?,
              mine: (entry['score'] as num?)?.toInt() ?? 0,
            ),
      ]..sort((a, b) => b.mine.compareTo(a.mine));
    }
    return GridPick.from(
        (await MalUser.getAllUserList('@me', 'anime')).data ?? const []);
  }

  Future<void> _pickShow() async {
    setState(() => _doing = 'getting your list...');
    List<GridPick> all = const [];
    try {
      all = await _titles();
    } catch (e) {
      logHiemal(e);
    }
    if (!mounted) return;
    setState(() => _doing = null);
    if (all.isEmpty) return showToast('nothing on your list yet');
    final pick = await showModalBottomSheet<GridPick>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => TitleChooser(all: all),
    );
    if (pick == null || !mounted) return;
    setState(() => _doing = 'getting ${pick.title}...');
    Uint8List? poster;
    try {
      final got = await Dio().get<List<int>>(pick.poster ?? '',
          options: Options(responseType: ResponseType.bytes));
      poster = Uint8List.fromList(got.data ?? const []);
    } catch (e) {
      logHiemal(e);
      showToast("couldn't get its poster");
    }
    if (poster != null) {
      await _change({
        'id': pick.id,
        'title': pick.title,
        'about': pick.mine > 0 ? '${pick.mine} / 10' : '',
      }, poster: poster);
    }
    if (mounted) setState(() => _doing = null);
  }

  Future<void> _ground(String ground) async {
    HiemalHaptics.select();
    if (ground != 'photo') return _change({'background': ground});
    // Tapping it again is how to choose another one.
    if (_hasPhoto && _design['background'] != 'photo') {
      return _change({'background': 'photo'});
    }
    final image = await ImagePicker().pickImage(
        source: ImageSource.gallery, maxWidth: 1600, maxHeight: 1600);
    if (image == null || !mounted) return;
    setState(() => _doing = 'getting your picture...');
    final bytes = await image.readAsBytes();
    _hasPhoto = true;
    await _change({'background': 'photo', 'photo': true}, photo: bytes);
    if (mounted) setState(() => _doing = null);
  }

  Future<void> _pin() async {
    final asked =
        await _channel.invokeMethod<bool>('pinFavouriteWidget') ?? false;
    if (!asked) showToast('hold your home screen, then Widgets, then Hiemal');
  }

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    Widget preview(Uint8List? picture, double ratio) => AspectRatio(
          aspectRatio: ratio,
          child: AnimatedOpacity(
            opacity: _busy ? .3 : 1,
            duration: HiemalMotion.standard,
            child: AnimatedSwitcher(
              duration: HiemalMotion.reduceMotion(context)
                  ? Duration.zero
                  : HiemalMotion.large,
              child: picture == null
                  ? const SizedBox.expand()
                  : Image.memory(picture,
                      key: ValueKey(picture),
                      gaplessPlayback: true,
                      fit: BoxFit.contain),
            ),
          ),
        );
    return Scaffold(
      body: SettingsViewport(
        child: CustomScrollView(slivers: [
          const SettingsSliverHeader(title: 'Your widget'),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
                16, 0, 16, 32 + MediaQuery.viewPaddingOf(context).bottom),
            sliver: SliverList.list(children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Stack(alignment: Alignment.center, children: [
                    Column(children: [
                      preview(_wide, 330 / 156),
                      const SizedBox(height: 12),
                      FractionallySizedBox(
                          widthFactor: 156 / 330, child: preview(_small, 1)),
                    ]),
                    if (_busy)
                      SizedBox.square(
                        dimension: 34,
                        child: CircularProgressIndicator(
                            strokeWidth: 3, color: p.glacier),
                      ),
                  ]),
                ),
              ),
              const SizedBox(height: 22),
              OptionTile(
                iconData: Icons.favorite_rounded,
                text: _chosen ? '${_design['title']}' : 'choose a show',
                desc: _doing ??
                    (_chosen ? 'tap to change it' : 'any one from your list'),
                onPressed: _busy ? null : _pickShow,
              ),
              const SettingHeader('Background', inset: 4),
              Row(children: [
                for (final (i, (id, label)) in _grounds.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: _choice(p, id, label)),
                ],
              ]),
              const SizedBox(height: 12),
              OptionTile(
                iconData: Icons.title_rounded,
                text: 'show its name',
                desc: 'and the score you gave it',
                onPressed: () => _change({'words': _design['words'] != true}),
                trailing: Switch(
                    value: _design['words'] == true,
                    onChanged: (value) => _change({'words': value})),
              ),
              const SizedBox(height: 20),
              if (Platform.isAndroid)
                HiemalPressable(
                  onTap: _chosen ? _pin : null,
                  child: Opacity(
                    opacity: _chosen ? 1 : .4,
                    child: Container(
                      height: 54,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          color: p.glacier, borderRadius: HiemalShape.pill),
                      child: Text('add to home screen',
                          style: TextStyle(
                              fontFamily: 'Geist',
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: p.frost)),
                    ),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _choice(HiemalPalette p, String id, String label) {
    final on = _design['background'] == id;
    return Semantics(
      selected: on,
      child: HiemalPressable(
        semanticLabel: label,
        onTap: () => _ground(id),
        child: AnimatedContainer(
          duration: HiemalMotion.standard,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? p.glacier : p.snowbank,
            borderRadius: HiemalShape.pill,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label,
                style: TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: on ? p.frost : p.glacier)),
          ),
        ),
      ),
    );
  }
}

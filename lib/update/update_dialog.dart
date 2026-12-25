import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:hiemal/theme/design_system.dart';
import 'package:hiemal/update/app_installer.dart';
import 'package:hiemal/update/update_check.dart';
import 'package:hiemal/widgets/hiemal/fade_blur.dart';
import 'package:hiemal/widgets/hiemal/pressable.dart';

enum _Step { offer, permission, download, check, confirm, problem }

/// Offers [update] and installs it in place. Pops with 'open' for the browser,
/// 'installing' once Android has taken over, or null when put off.
class UpdateDialog extends StatefulWidget {
  const UpdateDialog({super.key, required this.update, this.installer});

  final AppUpdate update;

  /// Null where the app cannot install itself; the browser is used instead.
  final AppInstaller? installer;

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog>
    with WidgetsBindingObserver {
  _Step _step = _Step.offer;
  double _progress = 0;
  String _problem = '';
  CancelToken? _cancel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.installer?.listen((status) {
      if (!mounted || status == 'done') return;
      setState(() {
        _step = status == 'cancelled' ? _Step.offer : _Step.problem;
        _problem = "Android couldn't finish the update. Your data is safe.";
      });
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.installer?.listen(null);
    _cancel?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from Android's settings: carry on without another tap.
    if (state == AppLifecycleState.resumed && _step == _Step.permission) {
      _start(asked: true);
    }
  }

  Future<void> _start({bool asked = false}) async {
    final installer = widget.installer;
    if (installer == null) {
      Navigator.of(context).pop('open');
      return;
    }
    try {
      if (!await installer.canInstall()) {
        if (!mounted) return;
        setState(() => _step = _Step.permission);
        return;
      }
      if (!mounted) return;
      setState(() {
        _step = _Step.download;
        _progress = 0;
      });
      final cancel = _cancel = CancelToken();
      final file = await installer.download(
        widget.update,
        cancel: cancel,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      setState(() => _step = _Step.check);
      await installer.install(file, widget.update);
      if (mounted) setState(() => _step = _Step.confirm);
    } on UpdateProblem catch (e) {
      _fail(e.message);
    } on DioException {
      // Cancelled from the button below.
      if (mounted) setState(() => _step = _Step.offer);
    } catch (_) {
      _fail('Something went wrong. Your data is safe.');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _step = _Step.problem;
      _problem = message;
    });
  }

  bool get _busy => _step == _Step.download || _step == _Step.check;

  String get _line => switch (_step) {
        _Step.offer => 'Your lists and accounts stay where they are.',
        _Step.permission =>
          'Android needs your OK first. Allow Hiemal to install apps, then '
              'come back.',
        _Step.download => 'Downloading',
        _Step.check => "Making sure it's really Hiemal",
        _Step.confirm =>
          'Say yes if Android asks. Hiemal closes when it\'s done, just open it '
              'again.',
        _Step.problem => _problem,
      };

  String get _action => switch (_step) {
        _Step.offer => widget.installer == null ? 'Get update' : 'Update now',
        _Step.permission => 'Open settings',
        _Step.download => '${(_progress * 100).round()}%',
        _Step.check || _Step.confirm => 'Almost there',
        _Step.problem => 'Try again',
      };

  VoidCallback? get _onAction => switch (_step) {
        _Step.offer || _Step.problem => _start,
        _Step.permission => () => widget.installer?.askPermission(),
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    final notes = widget.update.notes.trim();
    return PopScope(
      canPop: !_busy,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Material(
                color: p.drift,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(HiemalShape.radiusSheet),
                  side: BorderSide(color: p.rime),
                ),
                clipBehavior: Clip.antiAlias,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Fresh snow',
                          style: _text(p.flurry, 15, FontWeight.w600)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          widget.update.version,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 44,
                            height: 1.15,
                            letterSpacing: -1.8,
                            fontWeight: FontWeight.w700,
                            color: p.glacier,
                          ),
                        ),
                      ),
                      if (notes.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Text(notes,
                            style: _text(p.glacier, 15, FontWeight.w400)
                                .copyWith(height: 1.5)),
                      ],
                      const SizedBox(height: 22),
                      AnimatedSwitcher(
                        duration: HiemalMotion.standard,
                        transitionBuilder: HiemalFadeBlur.switcher,
                        child: SizedBox(
                          key: ValueKey(_line),
                          width: double.infinity,
                          child: Text(_line,
                              textAlign: TextAlign.center,
                              style: _text(p.flurry, 13, FontWeight.w500)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _FillButton(
                        label: _action,
                        onTap: _onAction,
                        fill: switch (_step) {
                          _Step.download => _progress,
                          _ => 1,
                        },
                      ),
                      const SizedBox(height: 4),
                      _secondary(p),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _secondary(HiemalPalette p) {
    final (label, tap) = switch (_step) {
      _Step.download => ('Cancel', () => _cancel?.cancel()),
      _Step.problem => (
          'Download in the browser',
          () => Navigator.of(context).pop('open')
        ),
      _Step.check => ('', null),
      _Step.confirm => ('Close', () => Navigator.of(context).pop('installing')),
      _ => ('Later', () => Navigator.of(context).pop()),
    };
    return TextButton(
      onPressed: tap,
      child: Text(label, style: _text(p.flurry, 14, FontWeight.w600)),
    );
  }

  TextStyle _text(Color color, double size, FontWeight weight) => TextStyle(
      fontFamily: 'Geist', fontSize: size, fontWeight: weight, color: color);
}

/// The button is its own progress bar: it fills from the left, and the label
/// flips ink where the fill passes under it.
class _FillButton extends StatelessWidget {
  const _FillButton({required this.label, required this.fill, this.onTap});

  final String label;
  final double fill;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = HiemalPalette.of(context);
    Widget face(Color background, Color ink) => Container(
          height: 54,
          color: background,
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Geist',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        );
    return HiemalPressable(
      onTap: onTap,
      semanticLabel: label,
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: HiemalShape.pill,
          child: Stack(children: [
            face(p.snowbank, p.glacier),
            Positioned.fill(
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: fill),
                duration: HiemalMotion.reduceMotion(context)
                    ? Duration.zero
                    : HiemalMotion.standard,
                curve: HiemalMotion.air,
                builder: (context, value, child) =>
                    ClipRect(clipper: _LeftClipper(value), child: child),
                child: face(p.glacier, p.frost),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _LeftClipper extends CustomClipper<Rect> {
  const _LeftClipper(this.fraction);
  final double fraction;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * fraction, size.height);

  @override
  bool shouldReclip(_LeftClipper old) => old.fraction != fraction;
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hiemal/constant.dart';
import 'package:hiemal/main.dart';
import 'package:hiemal/util/perf_mode.dart';
import 'package:shared_preferences/shared_preferences.dart';

const MethodChannel _native = MethodChannel('com.sneg.hiemal/native');

/// Android's ActivityManager.isLowRamDevice; false elsewhere / on failure.
Future<bool> isLowRamDevice() async {
  if (!Platform.isAndroid) return false;
  try {
    return await _native.invokeMethod<bool>('isLowRamDevice') == true;
  } catch (_) {
    return false;
  }
}

/// Ask once on a low-RAM Android device whether to enable Potato Mode.
Future<void> maybeSuggestPotato(BuildContext context) async {
  if (user.potatoMode) return;
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool('potatoSuggestionDismissed') == true) return;
  if (!await isLowRamDevice()) return;
  await prefs.setBool('potatoSuggestionDismissed', true);
  if (!context.mounted) return;
  final enable = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Enable Potato Mode?'),
      content: const Text(
        'This device reports low RAM. Potato mode removes blurs, snow and '
        'background images, shortens transitions and lowers image quality.',
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now')),
        TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Enable')),
      ],
    ),
  );
  if (enable != true) return;
  user.potatoMode = true;
  PerfMode.setPotato(true);
  await user.setIntance(updateAuth: false);
  if (context.mounted) restartApp(context);
}

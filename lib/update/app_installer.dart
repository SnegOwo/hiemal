import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:hiemal/update/update_check.dart';
import 'package:path_provider/path_provider.dart';

/// Why an update could not be installed. [message] is shown as is.
class UpdateProblem implements Exception {
  const UpdateProblem(this.message);
  final String message;
}

/// Downloads a release and passes it to Android's installer. Android keeps the
/// app's data because the package and the signing key stay the same, and both
/// are checked before the installer opens.
class AppInstaller {
  AppInstaller({MethodChannel? channel, Dio? dio, this.directory})
      : _channel = channel ?? const MethodChannel('com.sneg.hiemal/update'),
        _dio = dio ?? Dio();

  final MethodChannel _channel;
  final Dio _dio;

  /// Test seam; the app cache otherwise.
  final Directory? directory;

  Future<bool> canInstall() async =>
      await _channel.invokeMethod<bool>('canInstall') ?? false;

  Future<void> askPermission() => _channel.invokeMethod('openInstallSettings');

  /// 'done', 'cancelled' or 'failed', once the installer has been opened.
  void listen(void Function(String status)? onStatus) {
    _channel.setMethodCallHandler(onStatus == null
        ? null
        : (call) async {
            if (call.method == 'installStatus') {
              onStatus('${call.arguments}');
            }
          });
  }

  Future<File> download(
    AppUpdate update, {
    required void Function(double progress) onProgress,
    CancelToken? cancel,
  }) async {
    if (!isTrustedUpdateUrl(update.url)) {
      throw const UpdateProblem("This download isn't from Hiemal's releases.");
    }
    final cache = directory ?? await getTemporaryDirectory();
    final folder = Directory('${cache.path}/update');
    // Also clears whatever an earlier update left behind.
    if (folder.existsSync()) folder.deleteSync(recursive: true);
    folder.createSync(recursive: true);
    final file = File('${folder.path}/hiemal.apk');
    try {
      await _dio.download(
        update.url,
        file.path,
        cancelToken: cancel,
        options: Options(receiveTimeout: const Duration(seconds: 30)),
        onReceiveProgress: (got, total) {
          if (total > 0) onProgress((got / total).clamp(0.0, 1.0));
        },
      );
    } on DioException catch (e) {
      if (CancelToken.isCancel(e)) rethrow;
      throw const UpdateProblem(
          'The download stopped. Check your connection and try again.');
    }
    return file;
  }

  Future<void> install(File file, AppUpdate update) async {
    final problem = await _channel.invokeMethod<String>(
        'problemWith', {'path': file.path, 'sha256': update.sha256});
    if (problem != null) throw UpdateProblem(_explain(problem));
    try {
      await _channel.invokeMethod('install', {'path': file.path});
    } on PlatformException {
      throw const UpdateProblem("Android couldn't open the installer.");
    }
  }

  static String _explain(String problem) => switch (problem) {
        'damaged' || 'missing' => 'The download is damaged. Try again.',
        'other_signer' ||
        'other_app' =>
          "This copy of Hiemal can't be updated from here, because it was "
              'signed by someone else. Nothing was changed.',
        'not_newer' => 'You already have this version.',
        _ => "The update couldn't be checked.",
      };
}

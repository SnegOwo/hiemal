import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hiemal/constant.dart' show showToast;
import 'package:hiemal/util/file_service.dart';
import 'package:hiemal_commons/hiemal_commons.dart' show logHiemal;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';

/// Captures a [RepaintBoundary] and moves the bytes to the gallery/share sheet.
///
/// Android work (JPEG encoding and saving into `Pictures/Hiemal`) goes through
/// the `com.sneg.hiemal/native` channel in MainActivity. Other platforms fall
/// back to the app's documents folder used by the existing image preview.
class HiemalShareImage {
  HiemalShareImage._();

  static const MethodChannel _channel = MethodChannel('com.sneg.hiemal/native');

  /// Rasterises [boundaryKey] to PNG bytes.
  ///
  /// [pixelRatio] is capped so the longest side never exceeds [maxDimension].
  static Future<Uint8List> capturePng(
    GlobalKey boundaryKey, {
    double pixelRatio = 3.0,
    int maxDimension = 4096,
  }) async {
    final context = boundaryKey.currentContext;
    if (context == null) {
      throw StateError('share card is not mounted');
    }
    final object = context.findRenderObject();
    if (object is! RenderRepaintBoundary) {
      throw StateError('share card is not a RepaintBoundary');
    }
    if (object.debugNeedsPaint) {
      await WidgetsBinding.instance.endOfFrame;
    }
    final longest = object.size.longestSide;
    final ratio = pixelRatio.clamp(1.0, maxDimension / longest).toDouble();
    final image = await object.toImage(pixelRatio: ratio);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('could not encode image');
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  /// Converts PNG bytes to JPEG on Android. Elsewhere the PNG is returned,
  /// since there is no JPEG encoder in Flutter's standard library.
  static Future<Uint8List> encodeJpeg(
    Uint8List png, {
    int quality = 92,
  }) async {
    if (!Platform.isAndroid) return png;
    final result = await _channel.invokeMethod<Uint8List>('encodeJpeg', {
      'bytes': png,
      'quality': quality,
    });
    return result ?? png;
  }

  /// Saves to the Android gallery (`Pictures/Hiemal`).
  ///
  /// Returns the user-visible location on success. Android 9 and below ask
  /// for the storage permission when MediaStore cannot write directly.
  static Future<String> saveToGallery(
    Uint8List bytes, {
    required String fileName,
    bool asJpeg = true,
  }) async {
    if (Platform.isAndroid) {
      try {
        final ok = await _channel.invokeMethod<bool>('saveToGallery', {
          'bytes': bytes,
          'fileName': fileName,
          'mimeType': asJpeg ? 'image/jpeg' : 'image/png',
        });
        if (ok == true) return 'Pictures/Hiemal/$fileName';
      } on PlatformException catch (e) {
        if (e.code != 'permission_required') rethrow;
        final status = await Permission.storage.request();
        if (!status.isGranted) {
          throw StateError('storage permission denied');
        }
        final ok = await _channel.invokeMethod<bool>('saveToGallery', {
          'bytes': bytes,
          'fileName': fileName,
          'mimeType': asJpeg ? 'image/jpeg' : 'image/png',
        });
        if (ok == true) return 'Pictures/Hiemal/$fileName';
      }
    }
    final directory = Platform.isAndroid
        ? await getApplicationDocumentsDirectory()
        : Directory(await FileStorage.getExternalDocumentPath());
    final file = File('${directory.path}/$fileName');
    await file.writeAsBytes(bytes);
    return file.path;
  }

  /// Opens the Android share sheet, with the picture in the gallery where
  /// every app can read it. Before Android 10 it goes out as a cache file.
  static Future<void> share(
    Uint8List bytes, {
    required String fileName,
    String? text,
    String? subject,
  }) async {
    if (Platform.isAndroid) {
      final shared = await _channel.invokeMethod<bool>(
          'shareImage', {'bytes': bytes, 'fileName': fileName});
      if (shared == true) return;
    }
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/$fileName');
    await file.writeAsBytes(bytes);
    await Share.shareXFiles(
      [XFile(file.path)],
      text: text,
      subject: subject,
    );
  }

  /// Renders [card] and shares it, or saves it and says where. Never throws:
  /// what went wrong is told to the user here.
  static Future<void> export(
    GlobalKey card, {
    required String name,
    required bool share,
  }) async {
    try {
      final bytes = await encodeJpeg(await capturePng(card));
      final fileName =
          'hiemal_${name}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      if (share) {
        await HiemalShareImage.share(bytes, fileName: fileName);
      } else {
        showToast('Saved to ${await saveToGallery(bytes, fileName: fileName)}');
      }
    } catch (e) {
      logHiemal(e);
      showToast('Could not make the image');
    }
  }

  static String safeFileName(String value, {int maxLength = 60}) {
    final cleaned = value
        .replaceAll(RegExp(r'[^\w\s-]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '_');
    if (cleaned.isEmpty) return 'hiemal';
    return cleaned.length <= maxLength
        ? cleaned
        : cleaned.substring(0, maxLength);
  }
}

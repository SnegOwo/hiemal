import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Profile-only frame timing logger. Compile-time off unless the build passes
/// `--dart-define=HIEMAL_FRAME_STATS=true`, and never active in release mode.
///
/// Logs one line per collected batch so profile builds can be compared on a
/// real phone or emulator without DevTools attached.
class FrameStats {
  FrameStats._();

  static const bool enabled = bool.fromEnvironment('HIEMAL_FRAME_STATS');
  static bool _installed = false;

  // 60Hz budget. Profile builds still show the device's real frame times; this
  // threshold is only the "missed a vsync" line used in the summary.
  static const double _budgetMs = 16.667;

  static void install() {
    if (!enabled || !kProfileMode || _installed) return;
    _installed = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  static void _onTimings(List<FrameTiming> timings) {
    if (timings.isEmpty) return;
    final build = <double>[];
    final raster = <double>[];
    final total = <double>[];
    var janky = 0;
    for (final t in timings) {
      final b = t.buildDuration.inMicroseconds / 1000;
      final r = t.rasterDuration.inMicroseconds / 1000;
      final s = t.totalSpan.inMicroseconds / 1000;
      build.add(b);
      raster.add(r);
      total.add(s);
      if (b > _budgetMs || r > _budgetMs) janky++;
    }
    double maxOf(List<double> v) => v.fold<double>(0, (m, e) => e > m ? e : m);
    double avgOf(List<double> v) =>
        v.fold<double>(0, (s, e) => s + e) / v.length;
    debugPrint(
      'HIEMAL_FRAMES frames=${timings.length} jank=$janky '
      'build.avg=${avgOf(build).toStringAsFixed(1)} '
      'build.max=${maxOf(build).toStringAsFixed(1)} '
      'raster.avg=${avgOf(raster).toStringAsFixed(1)} '
      'raster.max=${maxOf(raster).toStringAsFixed(1)} '
      'total.max=${maxOf(total).toStringAsFixed(1)}',
    );
  }
}

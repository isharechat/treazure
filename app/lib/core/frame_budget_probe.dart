import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:ui';

import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/widgets.dart';

/// Opt-in local benchmark only. No app data, network, per-frame logs, polling
/// or production callback. Frame timings are batched by the engine.
/// flutter build apk --release --dart-define=TREAZURE_FRAME_PROBE=true
class FrameBudgetProbe with WidgetsBindingObserver {
  FrameBudgetProbe._();
  final _buildUs = <int>[];
  final _rasterUs = <int>[];
  double _refreshHz = 60;

  static void enableIfRequested() {
    if (!const bool.fromEnvironment('TREAZURE_FRAME_PROBE')) return;
    final probe = FrameBudgetProbe._();
    WidgetsBinding.instance
      ..addObserver(probe)
      ..addTimingsCallback(probe._onTimings);
  }

  void _onTimings(List<FrameTiming> timings) {
    final views = PlatformDispatcher.instance.views;
    if (views.isNotEmpty && views.first.display.refreshRate > 0) {
      _refreshHz = views.first.display.refreshRate;
    }
    for (final t in timings) {
      if (_buildUs.length == 2048) _report();
      _buildUs.add(t.buildDuration.inMicroseconds);
      _rasterUs.add(t.rasterDuration.inMicroseconds);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _report();
  }

  void _report() {
    if (_buildUs.isEmpty) return;
    final budget = 1000000 / _refreshHz;
    final count = _buildUs.length;
    var misses = 0;
    for (int i = 0; i < count; i++) {
      if (_buildUs[i] > budget || _rasterUs[i] > budget) misses++;
    }
    _buildUs.sort();
    _rasterUs.sort();
    final i95 = (count * .95).ceil() - 1;
    final payload = jsonEncode({
      'frames': count,
      'display_hz': _refreshHz,
      'build_p95_us': _buildUs[i95],
      'raster_p95_us': _rasterUs[i95],
      'build_max_us': _buildUs.last,
      'raster_max_us': _rasterUs.last,
      'over_stage_budget': misses,
    });
    // Produces a local Android/iOS profiling log even in a release build.
    debugPrintSynchronously('TREAZURE_FRAME_BUDGET $payload');
    developer.Timeline.instantSync(
      'TreazureFrameBudget',
      arguments: {'summary': payload},
    );
    _buildUs.clear();
    _rasterUs.clear();
  }
}

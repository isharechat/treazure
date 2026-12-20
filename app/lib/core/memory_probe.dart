import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:flutter/foundation.dart';

/// SHARE-31 后台内存诊断插桩。
///
/// 只在自建诊断包（`--dart-define=TZ_MEMORY_PROBE=1`）里启用：普通发布包该常量
/// 为 false，调用点被常量折叠后整块裁剪，不进入验收产物（验收仍用普通包）。
///
/// 用途：把「常驻分配成分」拆成两半对照——应用内可见的 Dart 常驻结构与
/// [ProcessInfo.currentRss] / `smaps_rollup`，与宿主机侧 `showmap` 的映射级
/// 数字按时间轴对齐，用来确认成分后再决定改法，而不是先猜后改。
const bool kMemoryProbe = bool.fromEnvironment('TZ_MEMORY_PROBE');

/// 诊断包内的归属实验：`TZ_PROBE_ALLOC_MB` 指定在启动若干秒后**保留**这么多
/// MiB 的 Dart 对象，用来对照宿主机 `showmap` 判断某个匿名池是否就是 Dart 堆。
const int kProbeAllocMb = int.fromEnvironment('TZ_PROBE_ALLOC_MB');

/// 尝试写 Dart 堆快照（`dart:developer`）；product 模式下运行时会报
/// UnsupportedError，诊断包据此判断该口径是否可用。
const bool kProbeSnapshot = bool.fromEnvironment('TZ_PROBE_SNAPSHOT');

/// 实验保留对象，避免被优化掉。
final List<Object?> _probeRetained = <Object?>[];

/// Dart 侧常驻结构取值回调（由入口注入，避免本文件依赖控制器）。
typedef DartResidentReport = Map<String, Object?> Function();

class MemoryProbe {
  MemoryProbe._();

  static final MemoryProbe instance = MemoryProbe._();

  Timer? _timer;
  DartResidentReport? _dartReport;
  int _seq = 0;

  void install({DartResidentReport? dartReport}) {
    if (!kMemoryProbe) return;
    _dartReport = dartReport;
    emit('install');
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => emit('tick'));
    if (kProbeAllocMb > 0) {
      Timer(const Duration(seconds: 10), () {
        emit('alloc-before');
        // 每块 8 MiB 的 Dart old-space 保留对象（元素为装箱整数）。
        final chunk = List<int>.generate(1 << 20, (i) => i + 1);
        for (var i = 0; i < kProbeAllocMb ~/ 8; i += 1) {
          _probeRetained.add(chunk);
        }
        emit('alloc-after');
        Timer(const Duration(seconds: 8), () => emit('alloc-settled'));
      });
    }
    if (kProbeSnapshot) {
      Timer(const Duration(seconds: 12), () {
        const path =
            '/data/data/com.isharechat.treazure/app_flutter/tz-heap.json';
        try {
          developer.NativeRuntime.writeHeapSnapshotToFile(path);
          final size = File(path).lengthSync();
          debugPrintSynchronously('TZMEM snapshot-ok bytes=$size');
        } on Object catch (error) {
          debugPrintSynchronously('TZMEM snapshot-failed $error');
        }
      });
    }
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }

  /// 输出一行 `TZMEM <tag> …`：RSS、smaps_rollup 汇总与 Dart 侧计数。
  void emit(String tag) {
    if (!kMemoryProbe) return;
    final buffer = StringBuffer('TZMEM ')
      ..write(tag)
      ..write(' #${_seq++}')
      ..write(' rss=${ProcessInfo.currentRss}');
    rollup().forEach((key, value) => buffer.write(' $key=$value'));
    _dartReport?.call().forEach((key, value) => buffer.write(' $key=$value'));
    debugPrintSynchronously(buffer.toString());
  }
}

final _rollupKeys = <String, int>{
  'Rss': 0,
  'Pss': 0,
  'Private_Dirty': 0,
  'Shared_Clean': 0,
  'Private_Clean': 0,
  'Swap': 0,
};

/// `/proc/self/smaps_rollup` 的进程级汇总（KiB）；读取开销极小。
Map<String, int> rollup() {
  final result = <String, int>{};
  if (!Platform.isAndroid && !Platform.isLinux) return result;
  try {
    for (final line in File('/proc/self/smaps_rollup')
        .readAsStringSync()
        .split('\n')) {
      final index = line.indexOf(':');
      if (index <= 0) continue;
      final key = line.substring(0, index).trim();
      if (!_rollupKeys.containsKey(key)) continue;
      final value =
          int.tryParse(line.substring(index + 1).trim().split(' ').first) ?? 0;
      result[key] = value;
    }
    return result;
  } on Object {
    return result;
  }
}
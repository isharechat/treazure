/// 带抖动的指数退避。纯 Dart。
library;

import 'dart:math';

/// 可重试错误的退避计划：`5s → 15s → 60s → 5min（封顶）`，每次 ±20% 随机抖动。
///
/// 服务端返回 `Retry-After` 时以其为准。计划写入
/// `sync_outbox.next_attempt_at_ms`，重启后延续。
class SyncBackoff {
  const SyncBackoff({this.jitter = 0.2});

  /// 抖动幅度（±20%）。
  final double jitter;

  /// 阶梯（毫秒）。
  static const List<int> stepsMs = [
    5000,
    15000,
    60000,
    300000,
  ];

  /// 第 [attempt] 次失败（从 0 开始）后的等待时长。
  ///
  /// [random] 缺省用全局随机源；测试注入固定种子保证可断言。
  int delayMs(int attempt, {Random? random}) {
    final index = attempt < 0
        ? 0
        : (attempt >= stepsMs.length ? stepsMs.length - 1 : attempt);
    final base = stepsMs[index];
    if (jitter <= 0) return base;
    final rng = random ?? Random();
    final factor = 1 + (rng.nextDouble() * 2 - 1) * jitter;
    final delay = (base * factor).round();
    return delay < 0 ? 0 : delay;
  }

  /// 下一次尝试的时刻。`Retry-After`（秒或 HTTP 日期由调用方换算成毫秒）优先。
  int nextAttemptAtMs({
    required int nowMs,
    required int attempt,
    int? retryAfterMs,
    Random? random,
  }) {
    final wait = retryAfterMs ?? delayMs(attempt, random: random);
    return nowMs + (wait < 0 ? 0 : wait);
  }
}

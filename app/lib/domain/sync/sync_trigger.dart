/// 同步触发来源。纯 Dart。
library;

/// 一轮同步的触发原因（写进结构化日志的 `trigger` 字段）。
enum SyncTrigger {
  /// App 回到前台：立即一轮，遍历全部 ACTIVE 账本。
  foreground('FOREGROUND'),

  /// 本地写入：防抖 2 秒后一轮（仅该账本）。
  localWrite('LOCAL_WRITE'),

  /// 前台定时：每 5 分钟。
  periodic('PERIODIC'),

  /// 网络恢复：立即一轮。
  networkRecovered('NETWORK_RECOVERED'),

  /// 后台任务（WorkManager / BGTaskScheduler）：必须先获取租约，逐账本不并发。
  background('BACKGROUND'),

  /// 用户手动点击「立即同步」。
  manual('MANUAL'),

  /// 重置 / 还原流程内部的收尾同步。
  postReset('POST_RESET');

  const SyncTrigger(this.wireName);

  final String wireName;
}

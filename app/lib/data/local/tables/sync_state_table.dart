import 'package:drift/drift.dart';

/// 每个账本文件中只有一行：账本 = 同步租户。
@DataClassName('SyncState')
class SyncStates extends Table {
  /// 主键：账本 = 同步租户。
  TextColumn get bookId => text()();

  /// 冗余，仅诊断 / 导出。
  TextColumn get userId => text()();

  /// 安装级设备 ID（安全存储中生成一次后写入）。
  TextColumn get deviceId => text()();

  IntColumn get syncEpoch => integer().withDefault(const Constant(1))();
  IntColumn get lastSyncSeq => integer().withDefault(const Constant(0))();
  IntColumn get lastSyncAtMs => integer().nullable()();

  /// 熔断开关：为 true 时阻断该账本一切自动 Push / Pull。
  BoolColumn get syncPaused => boolean().withDefault(const Constant(false))();

  /// RESTORE_PREVIEW / EPOCH_MISMATCH / CLIENT_TOO_OLD / STORAGE_FULL /
  /// APPLY_FAILED / RESETTING_SOFT / RESETTING_HARD
  /// / MEMBER_REMOVED / NOT_A_MEMBER / INVITE_NOT_ACCEPTED / FORBIDDEN_ROLE
  /// （后四个是终态，不退避重试）。
  ///
  /// `AUTH_REQUIRED` 是**账号级**，落目录库而不是本表。
  TextColumn get pauseReason => text().nullable()();

  /// 连续 Apply 失败次数，达到 2 次触发 Soft Reset。
  IntColumn get applyFailureCount => integer().withDefault(const Constant(0))();

  /// 跨 isolate 同步租约（前台 App 与后台任务互斥），按账本。
  TextColumn get leaseOwner => text().nullable()();
  IntColumn get leaseExpiresAtMs => integer().nullable()();

  /// 角色与成员状态缓存：DAO 事务内断言角色必须读**本库**列
  /// （目录库是另一个文件，跨库事务不可靠）。服务端仍是权威。
  TextColumn get role => text().withDefault(const Constant('OWNER'))();

  /// ACTIVE / LEFT / REMOVED / INVITED。
  TextColumn get membershipStatus =>
      text().withDefault(const Constant('ACTIVE'))();

  /// 冲突与事件的增量游标（冲突不进 seq 流）。
  IntColumn get lastEventId => integer().withDefault(const Constant(0))();

  /// `changed_since` 锚点。
  IntColumn get conflictsSyncedAtMs => integer().nullable()();

  /// 账本已在服务端注册（`POST /api/v1/books` 成功）的时刻。
  ///
  /// **不允许 Push 隐式建账**：首次 Push 之前必须先注册。`null` 表示尚未注册，
  /// SyncEngine 会在冻结批次之前先走注册接口。加入已有账本的成员在建立本地文件时
  /// 直接写入该值（服务端已存在这本账）。
  IntColumn get registeredAtMs => integer().nullable()();

  @override
  Set<Column> get primaryKey => {bookId};
}

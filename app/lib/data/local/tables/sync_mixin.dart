import 'package:drift/drift.dart';

import '../../../domain/ledger/ledger_rules.dart' show SyncStatus;

export '../../../domain/ledger/ledger_rules.dart' show SyncStatus;

/// 所有参与同步的业务表统一混入此 Mixin。
///
/// 租户边界是**账本**：每本账本一个独立 SQLite 文件，因此本 Mixin **不含 `book_id`
/// 之外的租户列**——隔离由文件边界保证，而不是靠 `WHERE book_id = ?`。
mixin SyncableTable on Table {
  /// UUIDv7；系统种子数据为确定性 UUIDv5。
  TextColumn get id => text()();

  /// 最后一次确认的服务端版本号（base version）。
  ///
  /// 0 = 从未被服务端接受（新建）。只能由 Push ACCEPTED 回写、Pull Apply 或
  /// **用户显式合并**修改，本地编辑绝不改它。
  IntColumn get version => integer().withDefault(const Constant(0))();

  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  IntColumn get deletedAtMs => integer().nullable()();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();

  /// 仅客户端维护，不上传。
  IntColumn get syncStatus =>
      integer().withDefault(const Constant(SyncStatus.pending))();

  /// 本地写入修订号：每次本地变更 +1，用于 Push 期间并发修改的条件回写。
  /// 仅客户端维护，不上传。
  IntColumn get localRev => integer().withDefault(const Constant(1))();

  /// 连续收到 `REJECTED / MISSING_PARENT` 的轮数；达到 5 轮置 `sync_status = 3`。
  ///
  /// 必须**持久化**：只在内存里计数的话，App 重启会重置，父记录始终缺失的毒丸行
  /// 会永远重试。仅客户端维护，不上传。
  IntColumn get missingParentAttempts =>
      integer().withDefault(const Constant(0))();

  // —— 归属（服务端写入，客户端只读不上传）——
  TextColumn get createdBy => text().nullable()(); // 创建者 userId，创建后不可变
  TextColumn get createdByName => text().nullable()(); // 昵称缓存
  TextColumn get updatedBy => text().nullable()(); // 最后修改者 userId
  TextColumn get updatedByName => text().nullable()();
  TextColumn get lastDeviceId => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

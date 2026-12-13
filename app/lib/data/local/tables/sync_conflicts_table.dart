import 'package:drift/drift.dart';

/// 冲突工单缓存：服务端 `sync_conflicts` 的本地镜像 + 离线可见层。
///
/// **权威在服务端**：本地状态可被 `changed_since` 增量查询覆盖；
/// GONE 冲突服务端不留记录，因此 `serverConflictId` 允许为空。
///
/// 这张表同时是「待处理」列表的**唯一数据来源**（冲突、孤儿、被清理记录统一
/// 收口），不再需要第二张审计表——`sync_conflict_logs` 已删除。
@DataClassName('SyncConflict')
@TableIndex.sql(
  "CREATE INDEX idx_conflicts_open ON sync_conflicts (state, opened_at_ms) "
  "WHERE state = 'OPEN'",
)
@TableIndex(name: 'idx_conflicts_row', columns: {#entity, #rowId})
class SyncConflicts extends Table {
  /// 本地 UUIDv7。
  TextColumn get id => text()();

  /// 服务端 `conflict_id`；GONE 时为 null。
  TextColumn get serverConflictId => text().nullable()();

  TextColumn get entity => text()(); // books / accounts / categories / transactions
  TextColumn get rowId => text()();

  /// VERSION_MISMATCH / GONE / ORPHANED。
  TextColumn get kind => text()();

  /// OPEN / RESOLVED / INVALIDATED（与服务端三态一致）。
  TextColumn get state => text()();

  /// KEEP_SERVER / KEEP_INCOMING / MERGED / RECREATED / DISCARDED。
  TextColumn get resolution => text().nullable()();

  /// EPOCH_CHANGED。
  TextColumn get invalidatedReason => text().nullable()();

  /// 我方推送时的 `base_version`。
  IntColumn get baseVersion => integer()();

  /// `server_row.version`；GONE 时为空。
  IntColumn get serverVersion => integer().nullable()();

  /// 我方完整行快照（本地字段原样）。
  TextColumn get localRowJson => text()();

  /// 对端完整行快照；GONE 时为空。
  TextColumn get serverRowJson => text().nullable()();

  /// 冲突字段名数组，供 UI 只展示差异。
  TextColumn get diffFieldsJson => text().withDefault(const Constant('[]'))();

  // —— 对端归属：必须由服务端提供，客户端不猜 ——
  TextColumn get remoteActorUserId => text().nullable()();
  TextColumn get remoteActorName => text().nullable()();
  TextColumn get remoteDeviceId => text().nullable()();
  IntColumn get remoteUpdatedAtMs => integer().nullable()();

  IntColumn get openedAtMs => integer()();
  IntColumn get resolvedAtMs => integer().nullable()();
  TextColumn get resolvedByName => text().nullable()();

  /// 服务端 `updated_at`，`changed_since` 游标。
  IntColumn get serverUpdatedAtMs => integer()();

  /// 用户合并备注，可选。
  TextColumn get note => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

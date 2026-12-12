import 'package:drift/drift.dart';

/// Pull / Snapshot 下载的原始数据。
///
/// **数据到齐前绝不改动业务表**。SyncEngine 获取同步租约后删除 `session_id`
/// 不等于当前会话的残留（游标从未推进，重新拉取即可）；Apply 时只处理当前
/// `session_id` 的行。
@DataClassName('SyncInboxEntry')
class SyncInbox extends Table {
  IntColumn get seqNo => integer().autoIncrement()();
  TextColumn get sessionId => text()();
  TextColumn get kind => text()(); // PULL / SNAPSHOT
  TextColumn get entity => text()(); // books / accounts / categories / transactions
  TextColumn get rowId => text()();
  TextColumn get payloadJson => text()();

  /// PULL: `next_cursor`；SNAPSHOT: `snapshot_watermark`。
  IntColumn get watermark => integer()();
}

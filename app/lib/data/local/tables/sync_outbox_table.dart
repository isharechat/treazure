import 'package:drift/drift.dart';

/// 在途 Push 批次。
///
/// 同一时间最多一个在途批次（一个批次只属于一本账）。冻结后原样重发，
/// 直到收到任何一个确定性响应——重试必须逐字节相同（同一 `batch_id`）。
@DataClassName('SyncOutboxBatch')
class SyncOutbox extends Table {
  /// UUIDv7。
  TextColumn get batchId => text()();

  IntColumn get syncEpoch => integer()();

  /// 冻结的请求体，重试时逐字节相同。
  TextColumn get payloadJson => text()();

  /// `{"transactions:<id>": localRev, ...}`，用于条件回写。
  TextColumn get revMapJson => text()();

  IntColumn get attemptCount => integer().withDefault(const Constant(0))();
  IntColumn get nextAttemptAtMs => integer().nullable()();
  IntColumn get createdAtMs => integer()();

  @override
  Set<Column> get primaryKey => {batchId};
}

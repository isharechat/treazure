import 'package:drift/drift.dart';
import 'package:drift/internal/versioned_schema.dart';

import 'app_database.steps.dart';
import 'daos/ledger_dao.dart';
import 'daos/sync_dao.dart';
import 'tables/accounts_table.dart';
import 'tables/books_table.dart';
import 'tables/categories_table.dart';
import 'tables/sync_conflicts_table.dart';
import 'tables/sync_inbox_table.dart';
import 'tables/sync_mixin.dart';
import 'tables/sync_outbox_table.dart';
import 'tables/sync_state_table.dart';
import 'tables/transactions_table.dart';

part 'app_database.g.dart';

/// 纯 Dart 判断，避免为 `kDebugMode` 引入 `package:flutter`。
const bool _isRelease = bool.fromEnvironment('dart.vm.product');

/// 账本库：**每本账本一个独立 SQLite 文件**，文件 = 账本 = 同步租户 = 权限边界。
///
/// 本文件与 `tables/` 下的表定义**禁止引入 `package:flutter/...`**：
/// `drift_dev make-migrations` 会在纯 Dart VM 中解析 / 运行数据库定义，
/// 引入 Flutter 会导致导出失败。
@DriftDatabase(
  tables: [
    SyncStates,
    SyncOutbox,
    SyncInbox,
    SyncConflicts,
    Books,
    Accounts,
    LocalAccountBalances,
    Categories,
    Transactions,
  ],
  daos: [LedgerDao, SyncDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// 连接层在打开数据库前读取它，用于判断是否需要迁移前备份。
  static const int latestSchemaVersion = 4;

  /// 迁移完成后的外键异常钩子（由应用层注入）。
  ///
  /// 个人使用、不上架：**写本地结构化日志，不引入 Sentry 等外部 SaaS**。
  static void Function(List<Map<String, Object?>> violations)?
  onForeignKeyViolation;

  @override
  int get schemaVersion => latestSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      // 不在这里写业务种子数据：默认账本 / 分类由业务层用确定性 UUIDv5 写入，
      // 且只有创建该账本的设备生成（见 LedgerDao.createBook）。
    },
    onUpgrade: (m, from, to) async {
      // 1. 外键开关不能在事务内修改，必须在事务外关闭
      await customStatement('PRAGMA foreign_keys = OFF;');

      // 2. 整个升级放进一个事务：要么从 from 完整升级到 to，要么保持原样。
      await transaction(() async {
        await VersionedSchema.runMigrationSteps(
          migrator: m,
          from: from,
          to: to,
          steps: migrationSteps(
            from1To2: (m, schema) async {
              // v2：MISSING_PARENT 连续轮数持久化 + 账本注册时刻。
              // 两列都是**客户端专用**，不上传、不参与冲突判定。
              await m.addColumn(
                schema.books,
                schema.books.missingParentAttempts,
              );
              await m.addColumn(
                schema.accounts,
                schema.accounts.missingParentAttempts,
              );
              await m.addColumn(
                schema.categories,
                schema.categories.missingParentAttempts,
              );
              await m.addColumn(
                schema.transactions,
                schema.transactions.missingParentAttempts,
              );
              await m.addColumn(
                schema.syncStates,
                schema.syncStates.registeredAtMs,
              );
            },
            from2To3: (m, schema) async {
              // v3：信用卡额度（SHARE-30 资产阶段 1）。
              await m.addColumn(schema.accounts, schema.accounts.creditLimit);
            },
            from3To4: (m, schema) async {
              // v4：信用卡每月还款日，进入端云同步协议。
              await m.addColumn(schema.accounts, schema.accounts.repaymentDay);
            },
          ),
        );
      });

      // 3. 外键完整性校验：Debug / 测试直接失败；Release 写本地日志但不阻断启动
      final violations = await customSelect('PRAGMA foreign_key_check;').get();
      if (violations.isNotEmpty) {
        final data = violations.map((r) => r.data).toList();
        if (!_isRelease) {
          throw StateError('迁移破坏了外键约束: $data');
        }
        onForeignKeyViolation?.call(data);
      }

      await customStatement('PRAGMA foreign_keys = ON;');
    },
    beforeOpen: (details) async {
      // 连接级 PRAGMA 已在 NativeDatabase setup 中设置，这里做幂等兜底
      await customStatement('PRAGMA foreign_keys = ON;');
      // 注意：不要在这里清空 sync_inbox。后台 isolate 可能正持有同步租约下载数据；
      // 残留会话由 SyncEngine 在获取租约后按 session_id 清理。
    },
  );
}

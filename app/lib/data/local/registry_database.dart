import 'package:drift/drift.dart';
import 'package:drift/internal/versioned_schema.dart';

import 'registry/account_auth_state_table.dart';
import 'registry/book_registry_table.dart';
import 'registry_database.steps.dart';

part 'registry_database.g.dart';

/// 纯 Dart 判断，避免为 `kDebugMode` 引入 `package:flutter`。
const bool _isRelease = bool.fromEnvironment('dart.vm.product');

/// 目录库：纯本地，不同步、不进快照。
///
/// 仅包含账本目录（`BookRegistry`）与账号级认证暂停状态（`AccountAuthStates`），
/// 不含任何业务数据，因此任何账本库的 Hard Reset、还原、损坏重建都不会波及它。
/// `schemaVersion` 与账本库各自独立。
@DriftDatabase(tables: [BookRegistry, AccountAuthStates])
class RegistryDatabase extends _$RegistryDatabase {
  RegistryDatabase(super.e);

  /// 连接层在打开数据库前读取它，用于判断是否需要迁移前备份。
  static const int latestSchemaVersion = 2;

  static void Function(List<Map<String, Object?>> violations)?
  onForeignKeyViolation;

  @override
  int get schemaVersion => latestSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      await customStatement('PRAGMA foreign_keys = OFF;');
      await transaction(() async {
        await VersionedSchema.runMigrationSteps(
          migrator: m,
          from: from,
          to: to,
          steps: migrationSteps(
            from1To2: (m, schema) async {
              await m.createTable(schema.accountAuthStates);
            },
          ),
        );
      });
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
      await customStatement('PRAGMA foreign_keys = ON;');
    },
  );
}

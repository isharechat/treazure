/// 种子分类清单与确定性行构造。纯 Dart。
library;

import '../ledger/ledger_exceptions.dart';
import '../ledger/ledger_rules.dart';
import 'seed_ids.dart';

/// 一条默认分类的种子规格。
///
/// [seedKey] 是**稳定契约**（如 `expense:food`），ID 由
/// `UUIDv5(ns, '<bookId>:category:<seedKey>')` 推导，因此同一本账本的所有设备
/// 算出同一 ID，多端各自生成种子时自然合并、不重复。
class SeedCategorySpec {
  const SeedCategorySpec({
    required this.seedKey,
    required this.name,
    required this.txType,
    required this.icon,
    this.colorHex,
    this.parentSeedKey,
    this.sortOrder = 0,
  });

  /// 稳定种子键，形如 `expense:food` / `income:salary`。
  final String seedKey;

  final String name;

  /// 1 支出 / 2 收入（见 [CategoryTxType]）。
  final int txType;

  /// 图标字符串键（表定义禁止引入 Flutter）。
  final String icon;

  final String? colorHex;

  /// 父分类的 [seedKey]；一级分类为 null。
  final String? parentSeedKey;

  final int sortOrder;
}

/// 一条待写入的种子分类行（已解析出确定性 ID 与父 ID）。
class SeedCategoryRow {
  const SeedCategoryRow({
    required this.id,
    required this.parentId,
    required this.name,
    required this.txType,
    required this.icon,
    required this.colorHex,
    required this.sortOrder,
  });

  final String id;
  final String? parentId;
  final String name;
  final int txType;
  final String icon;
  final String? colorHex;
  final int sortOrder;
}

/// 把种子规格解析成确定性行。
///
/// 父分类必须先于子分类出现在 [specs] 中；父分类缺失时抛
/// [LedgerValidationException]，避免生成悬空 `parent_id`。
List<SeedCategoryRow> buildSeedCategoryRows(
  String bookId,
  List<SeedCategorySpec> specs,
) {
  final idsBySeedKey = <String, String>{};
  final rows = <SeedCategoryRow>[];

  for (final spec in specs) {
    checkInSet(spec.txType, CategoryTxType.values, field: 'seed.${spec.seedKey}.txType');
    checkTextLength(spec.name, FieldLength.name, field: 'seed.${spec.seedKey}.name');
    checkTextLength(spec.icon, FieldLength.icon, field: 'seed.${spec.seedKey}.icon');
    checkNullableTextLength(
      spec.colorHex,
      FieldLength.colorHex,
      field: 'seed.${spec.seedKey}.colorHex',
    );

    String? parentId;
    if (spec.parentSeedKey != null) {
      parentId = idsBySeedKey[spec.parentSeedKey];
      if (parentId == null) {
        throw LedgerValidationException(
          '种子分类 ${spec.seedKey} 的父分类 ${spec.parentSeedKey} 未在清单中先出现',
        );
      }
    }

    final id = seedCategoryId(bookId, spec.seedKey);
    idsBySeedKey[spec.seedKey] = id;
    rows.add(
      SeedCategoryRow(
        id: id,
        parentId: parentId,
        name: spec.name,
        txType: spec.txType,
        icon: spec.icon,
        colorHex: spec.colorHex,
        sortOrder: spec.sortOrder,
      ),
    );
  }

  return rows;
}

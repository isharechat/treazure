import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/daos/ledger_dao.dart';
import 'package:treazure/data/local/daos/sync_dao.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/ledger/money.dart';
import 'package:treazure/domain/seed/seed_ids.dart';
import 'package:treazure/domain/sync/sync_entity.dart';
import 'package:treazure/domain/sync/sync_models.dart';

/// SHARE-32 同步回填：自定义外观分类经 Push 冻结 → Inbox → Apply
/// 在第二客户端原样落库；wire 缺键时不得抹掉本地已有颜色。
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  const bookId = '0193a0aa-0000-7000-8000-000000000001';
  const userId = '0193a0aa-0000-7000-8000-0000000000aa';
  var now = 1_700_000_000_000;

  late AppDatabase dbA;
  late LedgerDao daoA;
  late SyncDao syncA;

  setUp(() async {
    now = 1_700_000_000_000;
    dbA = AppDatabase(NativeDatabase.memory());
    daoA = LedgerDao(dbA, clock: () => now);
    syncA = SyncDao(dbA, clock: () => now);
  });

  tearDown(() async {
    await dbA.close();
  });

  test('第二客户端同步回填：自定义图标与颜色原样落库，缺键不抹值', () async {
    // 设备 A：全新安装（真实默认种子）+ 新增带自定义外观的分类。
    await daoA.bootstrapBook(
      bookId: bookId,
      userId: userId,
      deviceId: 'dev-a',
      name: '家庭账本',
      seedCategories: kDefaultBookSeedCategories,
    );
    final parentSeed = seedCategoryId(bookId, 'expense:food');
    final catId = await daoA.createCategory(
      name: '旅行基金',
      txType: CategoryTxType.expense,
      icon: 'flight',
      colorHex: '#123ABC',
    );
    final childId = await daoA.createCategory(
      name: '机票',
      txType: CategoryTxType.expense,
      icon: 'medical_services',
      colorHex: '#0A1B2C',
      parentId: parentSeed,
    );

    // 冻结上传批次：wire 契约必须携带 icon / color_hex。
    final batch = await syncA.freezeBatch();
    expect(batch, isNotNull);
    final decoded = jsonDecode(batch!.payloadJson) as Map<String, Object?>;
    final changes = (decoded['changes'] as List).cast<Map<String, Object?>>();
    final catWire = changes.firstWhere(
      (c) => c['table'] == 'categories' && c['id'] == catId,
    );
    expect((catWire['fields'] as Map)['icon'], 'flight');
    expect((catWire['fields'] as Map)['color_hex'], '#123ABC');

    // 服务端接受全部变更（模拟）：设备 A 的行转为 synced。
    await syncA.applyPushResponse(
      batchId: batch.batchId,
      revMap: SyncDao.decodeRevMap(batch.revMapJson),
      response: PushResponse(
        epoch: 1,
        currentSeq: changes.length,
        results: [
          for (var i = 0; i < changes.length; i++)
            PushRowResult(
              entity: SyncEntity.fromWire(changes[i]['table'] as String),
              id: changes[i]['id'] as String,
              status: PushRowStatus.accepted,
              version: 1,
              syncSeq: i + 1,
            ),
        ],
      ),
    );

    // 设备 B：新加入客户端，经 Inbox 收到与 A 完全相同的 wire 行。
    final dbB = AppDatabase(NativeDatabase.memory());
    addTearDown(dbB.close);
    final syncB = SyncDao(dbB, clock: () => now);
    await syncB.initJoinedBookState(
      bookId: bookId,
      userId: userId,
      deviceId: 'dev-b',
      role: BookRole.editor,
    );
    await syncB.writeInbox(
      sessionId: 'pull-1',
      kind: 'PULL',
      rows: [
        for (var i = 0; i < changes.length; i++)
          RemoteRow(
            entity: SyncEntity.fromWire(changes[i]['table'] as String),
            id: changes[i]['id'] as String,
            version: 1,
            syncSeq: i + 1,
            fields: (changes[i]['fields'] as Map).cast<String, Object?>(),
          ),
      ],
      watermark: changes.length,
    );
    final summary = await syncB.applyInboxSession(
      sessionId: 'pull-1',
      nextCursor: changes.length,
    );
    expect(summary.inserted, changes.length);

    // B 端落库：外观与层级原样回填。
    final rowB = await (dbB.select(
      dbB.categories,
    )..where((t) => t.id.equals(catId))).getSingle();
    expect(rowB.icon, 'flight');
    expect(rowB.colorHex, '#123ABC');
    expect(rowB.syncStatus, SyncStatus.synced);

    final childB = await (dbB.select(
      dbB.categories,
    )..where((t) => t.id.equals(childId))).getSingle();
    expect(childB.parentId, parentSeed);
    expect(childB.icon, 'medical_services');
    expect(childB.colorHex, '#0A1B2C');

    // 后续更新缺 color_hex（旧服务端场景）：本地已有颜色不得被抹成 NULL。
    await syncB.writeInbox(
      sessionId: 'pull-2',
      kind: 'PULL',
      rows: [
        RemoteRow(
          entity: SyncEntity.categories,
          id: catId,
          version: 2,
          syncSeq: changes.length + 1,
          fields: const {
            'book_id': bookId,
            'parent_id': null,
            'name': '旅行基金（改名）',
            'tx_type': CategoryTxType.expense,
            'icon': 'flight',
            'is_deleted': false,
            'updated_at': '2026-12-18T00:00:00Z',
            // 有意缺失 color_hex / sort_order：验证按字段存在性回填。
          },
        ),
      ],
      watermark: changes.length + 1,
    );
    await syncB.applyInboxSession(
      sessionId: 'pull-2',
      nextCursor: changes.length + 1,
    );

    final rowB2 = await (dbB.select(
      dbB.categories,
    )..where((t) => t.id.equals(catId))).getSingle();
    expect(rowB2.name, '旅行基金（改名）');
    expect(rowB2.version, 2);
    expect(rowB2.colorHex, '#123ABC', reason: 'wire 缺失键时必须保留本地原值（同步回填语义）');
  });
}

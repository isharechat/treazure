import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/daos/ledger_dao.dart';
import 'package:treazure/domain/ledger/category_appearance.dart';
import 'package:treazure/domain/ledger/ledger_exceptions.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/ledger/money.dart';
import 'package:treazure/domain/seed/seed_ids.dart';

/// SHARE-32 分类外观持久化：全新安装、两级新增/编辑、重启回显与层级守卫。
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  const bookId = '0193a0aa-0000-7000-8000-000000000001';
  const userId = '0193a0aa-0000-7000-8000-0000000000aa';
  const deviceId = 'device-1';
  var now = 1_700_000_000_000;

  late Directory tmp;

  setUp(() async {
    now = 1_700_000_000_000;
    tmp = await Directory.systemTemp.createTemp('treazure_cat_appearance_');
  });

  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  /// 全新安装：真实默认种子分类（kDefaultBookSeedCategories）。
  Future<({AppDatabase db, LedgerDao dao})> bootstrapFresh({File? file}) async {
    final db = AppDatabase(
      file == null ? NativeDatabase.memory() : NativeDatabase(file),
    );
    final dao = LedgerDao(db, clock: () => now);
    await dao.bootstrapBook(
      bookId: bookId,
      userId: userId,
      deviceId: deviceId,
      name: '家庭账本',
      seedCategories: kDefaultBookSeedCategories,
    );
    return (db: db, dao: dao);
  }

  Future<void> setRole(AppDatabase db, String role) {
    return (db.update(db.syncStates)..where((t) => t.bookId.equals(bookId)))
        .write(SyncStatesCompanion(role: Value(role)));
  }

  test('全新安装：默认种子两级分类齐备且外观可解析', () async {
    final env = await bootstrapFresh();
    addTearDown(env.db.close);

    final cats = await env.db.select(env.db.categories).get();
    expect(cats, hasLength(kDefaultBookSeedCategories.length));
    final food = cats.firstWhere(
      (c) => c.id == seedCategoryId(bookId, 'expense:food'),
    );
    expect(food.parentId, isNull);
    expect(categoryIconSpecOf(food.icon), isNotNull);
    final meal = cats.firstWhere(
      (c) => c.id == seedCategoryId(bookId, 'expense:food.meal'),
    );
    expect(meal.parentId, food.id);

    // 每个种子分类的图标/颜色都能被集中解析。
    for (final c in cats) {
      expect(categoryIconData(c.icon), isNotNull);
      expect(categoryCandyColor(c.colorHex, c.icon), isA<Color>());
    }
  });

  test('两级分类可分别新增并独立编辑图标与颜色', () async {
    final env = await bootstrapFresh();
    addTearDown(env.db.close);
    final dao = env.dao;

    final parentId = await dao.createCategory(
      name: '宠物开销',
      txType: CategoryTxType.expense,
      icon: 'pets',
      colorHex: '#F4978E',
    );
    final childId = await dao.createCategory(
      name: '猫粮',
      txType: CategoryTxType.expense,
      icon: 'local_florist',
      colorHex: '#123ABC',
      parentId: parentId,
    );

    final parent = await (env.db.select(
      env.db.categories,
    )..where((t) => t.id.equals(parentId))).getSingle();
    final child = await (env.db.select(
      env.db.categories,
    )..where((t) => t.id.equals(childId))).getSingle();
    expect(parent.icon, 'pets');
    expect(parent.colorHex, '#F4978E');
    expect(child.icon, 'local_florist');
    expect(child.colorHex, '#123ABC');
    expect(child.parentId, parentId);
    expect(parent.syncStatus, SyncStatus.pending);

    // 独立编辑二级：改图标与颜色，不影响一级。
    now += 1000;
    await dao.updateCategory(
      childId,
      icon: 'fitness_center',
      colorHex: '#248EA6',
    );
    final childAfter = await (env.db.select(
      env.db.categories,
    )..where((t) => t.id.equals(childId))).getSingle();
    final parentAfter = await (env.db.select(
      env.db.categories,
    )..where((t) => t.id.equals(parentId))).getSingle();
    expect(childAfter.icon, 'fitness_center');
    expect(childAfter.colorHex, '#248EA6');
    expect(childAfter.localRev, 2);
    expect(parentAfter.icon, 'pets', reason: '两级外观独立：编辑二级不得波及一级');
    expect(parentAfter.colorHex, '#F4978E');
    expect(parentAfter.localRev, 1);
  });

  test('重启回显：文件库重开后图标与颜色原样恢复', () async {
    final file = File('${tmp.path}/book.sqlite');
    final first = await bootstrapFresh(file: file);
    final dao = first.dao;

    final catId = await dao.createCategory(
      name: '旅行基金',
      txType: CategoryTxType.expense,
      icon: 'flight',
      colorHex: '#A799F5',
    );
    final childId = await dao.createCategory(
      name: '机票',
      txType: CategoryTxType.expense,
      icon: 'flight',
      colorHex: '#0A1B2C',
      parentId: catId,
    );
    await first.db.close();

    // 模拟 App 重启：同一文件重新打开。
    final second = AppDatabase(NativeDatabase(file));
    addTearDown(second.close);
    final reopened = await (second.select(
      second.categories,
    )..where((t) => t.id.equals(catId))).getSingle();
    final reopenedChild = await (second.select(
      second.categories,
    )..where((t) => t.id.equals(childId))).getSingle();
    expect(reopened.icon, 'flight');
    expect(reopened.colorHex, '#A799F5');
    expect(reopenedChild.icon, 'flight');
    expect(reopenedChild.colorHex, '#0A1B2C');
    expect(reopenedChild.parentId, catId);
  });

  test('层级守卫：已有子分类的一级不能降为二级（防止三级）', () async {
    final env = await bootstrapFresh();
    addTearDown(env.db.close);
    final dao = env.dao;

    final parentA = seedCategoryId(bookId, 'expense:food');
    final parentB = seedCategoryId(bookId, 'expense:transport');
    final childId = seedCategoryId(bookId, 'expense:food.meal');

    await expectLater(
      dao.updateCategory(parentA, parentId: parentB),
      throwsA(
        isA<LedgerValidationException>().having(
          (e) => e.message,
          'message',
          contains('子分类'),
        ),
      ),
    );

    final parentAfter = await (env.db.select(
      env.db.categories,
    )..where((t) => t.id.equals(parentA))).getSingle();
    expect(parentAfter.parentId, isNull, reason: '被拒绝后不得改动层级');
    final childAfter = await (env.db.select(
      env.db.categories,
    )..where((t) => t.id.equals(childId))).getSingle();
    expect(childAfter.parentId, parentA);

    // 无子分类的一级仍可自由改挂。
    final solo = await dao.createCategory(
      name: '临时分类',
      txType: CategoryTxType.expense,
      icon: kDefaultCategoryIconKey,
    );
    await dao.updateCategory(solo, parentId: parentB);
    final soloAfter = await (env.db.select(
      env.db.categories,
    )..where((t) => t.id.equals(solo))).getSingle();
    expect(soloAfter.parentId, parentB);
  });

  test('权限：EDITOR 不能新增或编辑分类外观', () async {
    final env = await bootstrapFresh();
    addTearDown(env.db.close);
    await setRole(env.db, BookRole.editor);

    await expectLater(
      env.dao.createCategory(
        name: '越权分类',
        txType: CategoryTxType.expense,
        icon: 'movie',
        colorHex: '#FFC233',
      ),
      throwsA(isA<InsufficientRoleException>()),
    );
    await expectLater(
      env.dao.updateCategory(
        seedCategoryId(bookId, 'expense:food'),
        icon: 'movie',
        colorHex: '#FFC233',
      ),
      throwsA(isA<InsufficientRoleException>()),
    );
  });
}

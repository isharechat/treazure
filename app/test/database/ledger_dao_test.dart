import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/daos/ledger_dao.dart';
import 'package:treazure/domain/ledger/ledger_exceptions.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/seed/seed_categories.dart';
import 'package:treazure/domain/seed/seed_ids.dart';

const String _bookId = '0193a0aa-0000-7000-8000-000000000001';
const String _userId = '0193a0aa-0000-7000-8000-0000000000aa';
const String _deviceId = 'device-1';

List<SeedCategorySpec> get _seeds => const [
  SeedCategorySpec(
    seedKey: 'expense:food',
    name: '餐饮美食',
    txType: CategoryTxType.expense,
    icon: 'food',
  ),
  SeedCategorySpec(
    seedKey: 'expense:food:breakfast',
    name: '早餐',
    txType: CategoryTxType.expense,
    icon: 'breakfast',
    parentSeedKey: 'expense:food',
  ),
  SeedCategorySpec(
    seedKey: 'income:salary',
    name: '工资',
    txType: CategoryTxType.income,
    icon: 'salary',
  ),
];

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late LedgerDao dao;
  var now = 1_700_000_000_000;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    dao = LedgerDao(db, clock: () => now);
    await dao.bootstrapBook(
      bookId: _bookId,
      userId: _userId,
      deviceId: _deviceId,
      name: '家庭账本',
      seedCategories: _seeds,
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> setRole(String role, {String status = MembershipStatus.active}) {
    return (db.update(db.syncStates)..where((t) => t.bookId.equals(_bookId)))
        .write(
          SyncStatesCompanion(
            role: Value(role),
            membershipStatus: Value(status),
          ),
        );
  }

  Future<int> dirtyRowCount() async {
    final row = await db
        .customSelect(
          'SELECT '
          '(SELECT COUNT(*) FROM books WHERE sync_status <> 0) + '
          '(SELECT COUNT(*) FROM accounts WHERE sync_status <> 0) + '
          '(SELECT COUNT(*) FROM categories WHERE sync_status <> 0) + '
          '(SELECT COUNT(*) FROM transactions WHERE sync_status <> 0) '
          'AS c',
        )
        .getSingle();
    return row.read<int>('c');
  }

  group('建账与种子', () {
    test('bootstrap 写入 sync_states / books / 种子分类', () async {
      final state = await db.select(db.syncStates).getSingle();
      expect(state.bookId, _bookId);
      expect(state.role, BookRole.owner);
      expect(state.membershipStatus, MembershipStatus.active);

      final book = await db.select(db.books).getSingle();
      expect(book.id, _bookId);
      expect(book.version, 0);
      expect(book.syncStatus, SyncStatus.pending);

      final categories = await db.select(db.categories).get();
      expect(categories, hasLength(3));
      expect(
        categories.map((c) => c.id),
        containsAll([
          seedCategoryId(_bookId, 'expense:food'),
          seedCategoryId(_bookId, 'expense:food:breakfast'),
          seedCategoryId(_bookId, 'income:salary'),
        ]),
      );
      final child = categories.firstWhere(
        (c) => c.id == seedCategoryId(_bookId, 'expense:food:breakfast'),
      );
      expect(child.parentId, seedCategoryId(_bookId, 'expense:food'));
    });

    test('种子 ID 确定性：命名空间是 bookId 不是 userId', () {
      expect(
        seedCategoryId(_bookId, 'expense:food'),
        seedCategoryId(_bookId, 'expense:food'),
      );
      expect(
        seedCategoryId(_bookId, 'expense:food'),
        isNot(seedCategoryId('other-book', 'expense:food')),
      );
      expect(
        defaultBookId(_userId),
        defaultBookId(_userId),
      );
      expect(defaultBookId(_userId), isNot(defaultBookId('other-user')));
      // 默认账本 ID 与账本内分类 ID 命名空间不同，互不碰撞
      expect(
        defaultBookId(_userId),
        isNot(seedCategoryId(_bookId, 'expense:food')),
      );
    });

    test('重复 bootstrap 被拒绝：加入已有账本的成员不得生成种子', () async {
      await expectLater(
        dao.bootstrapBook(
          bookId: _bookId,
          userId: _userId,
          deviceId: _deviceId,
          name: '重复',
        ),
        throwsA(isA<LedgerValidationException>()),
      );
      expect(await db.select(db.categories).get(), hasLength(3));
    });
  });

  group('角色断言（数据层安全边界）', () {
    test('EDITOR 不能新增账户，且不产生任何脏行', () async {
      await setRole(BookRole.editor);
      final before = await dirtyRowCount();

      await expectLater(
        dao.createAccount(name: '现金', accountType: 'CASH'),
        throwsA(isA<InsufficientRoleException>()),
      );

      expect(await db.select(db.accounts).get(), isEmpty);
      expect(await dirtyRowCount(), before);
    });

    test('EDITOR 不能新增 / 编辑 / 删除分类与账本元数据', () async {
      await setRole(BookRole.editor);
      final categoryId = seedCategoryId(_bookId, 'expense:food');

      await expectLater(
        dao.createCategory(name: '新分类', txType: 1, icon: 'x'),
        throwsA(isA<InsufficientRoleException>()),
      );
      await expectLater(
        dao.updateCategory(categoryId, name: '改名'),
        throwsA(isA<InsufficientRoleException>()),
      );
      await expectLater(
        dao.softDeleteCategory(categoryId),
        throwsA(isA<InsufficientRoleException>()),
      );
      await expectLater(
        dao.updateBook(name: '改名'),
        throwsA(isA<InsufficientRoleException>()),
      );
      await expectLater(
        dao.softDeleteBook(),
        throwsA(isA<InsufficientRoleException>()),
      );

      final category = await (db.select(db.categories)
            ..where((t) => t.id.equals(categoryId)))
          .getSingle();
      expect(category.name, '餐饮美食');
      expect(category.isDeleted, isFalse);
    });

    test('EDITOR 可以记账、改账、删账', () async {
      await setRole(BookRole.editor);
      const accountId = 'acc-1';
      await db
          .into(db.accounts)
          .insert(
            AccountsCompanion.insert(
              id: accountId,
              bookId: _bookId,
              name: '现金',
              accountType: 'CASH',
              createdAtMs: now,
              updatedAtMs: now,
            ),
          );

      final txId = await dao.createTransaction(
        accountId: accountId,
        txType: TxType.expense,
        amount: 1200,
        occurredAtMs: now,
      );
      expect(txId, isNotEmpty);

      await dao.updateTransaction(txId, amount: 1500);
      final updated = await (db.select(db.transactions)
            ..where((t) => t.id.equals(txId)))
          .getSingle();
      expect(updated.amount, 1500);
      expect(updated.localRev, 2);
      expect(updated.version, 0, reason: '本地编辑绝不改 version');

      await dao.softDeleteTransaction(txId);
      final deleted = await (db.select(db.transactions)
            ..where((t) => t.id.equals(txId)))
          .getSingle();
      expect(deleted.isDeleted, isTrue);
      expect(deleted.deletedAtMs, now);
    });

    test('非 ACTIVE 成员（LEFT / REMOVED / INVITED）一律不可写', () async {
      for (final status in [
        MembershipStatus.left,
        MembershipStatus.removed,
        MembershipStatus.invited,
      ]) {
        await setRole(BookRole.owner, status: status);
        await expectLater(
          dao.createAccount(name: '现金', accountType: 'CASH'),
          throwsA(isA<InsufficientRoleException>()),
          reason: 'status=$status 仍可写',
        );
      }
    });

    test('权限失败不走冲突通道：不写 sync_conflicts', () async {
      await setRole(BookRole.editor);
      await expectLater(
        dao.createAccount(name: '现金', accountType: 'CASH'),
        throwsA(isA<InsufficientRoleException>()),
      );
      expect(await db.select(db.syncConflicts).get(), isEmpty);
    });
  });

  group('脏标记规则', () {
    test('新建：version = 0、localRev = 1、syncStatus = PENDING', () async {
      final id = await dao.createAccount(name: '现金', accountType: 'CASH');
      final row = await (db.select(db.accounts)..where((t) => t.id.equals(id)))
          .getSingle();
      expect(row.version, 0);
      expect(row.localRev, 1);
      expect(row.syncStatus, SyncStatus.pending);
      expect(row.createdAtMs, now);
      expect(row.updatedAtMs, now);
    });

    test('修改：localRev + 1、version 不变、updatedAtMs 前进', () async {
      final id = await dao.createAccount(name: '现金', accountType: 'CASH');
      now += 1000;
      await dao.updateAccount(id, name: '现金账户');

      final row = await (db.select(db.accounts)..where((t) => t.id.equals(id)))
          .getSingle();
      expect(row.localRev, 2);
      expect(row.version, 0);
      expect(row.updatedAtMs, now);
      expect(row.createdAtMs, now - 1000);
    });

    test('软删除与恢复', () async {
      final id = await dao.createAccount(name: '现金', accountType: 'CASH');
      now += 1000;
      await dao.softDeleteAccount(id);
      var row = await (db.select(db.accounts)..where((t) => t.id.equals(id)))
          .getSingle();
      expect(row.isDeleted, isTrue);
      expect(row.deletedAtMs, now);

      now += 1000;
      await dao.restoreAccount(id);
      row = await (db.select(db.accounts)..where((t) => t.id.equals(id)))
          .getSingle();
      expect(row.isDeleted, isFalse);
      expect(row.deletedAtMs, isNull);
      expect(row.syncStatus, SyncStatus.pending);
    });

    test('冲突行（sync_status = 2）不允许直接编辑', () async {
      final id = await dao.createAccount(name: '现金', accountType: 'CASH');
      await (db.update(db.accounts)..where((t) => t.id.equals(id))).write(
        const AccountsCompanion(syncStatus: Value(SyncStatus.conflict)),
      );

      await expectLater(
        dao.updateAccount(id, name: '改名'),
        throwsA(isA<ConflictRowFrozenException>()),
      );
      await expectLater(
        dao.softDeleteAccount(id),
        throwsA(isA<ConflictRowFrozenException>()),
      );

      final row = await (db.select(db.accounts)..where((t) => t.id.equals(id)))
          .getSingle();
      expect(row.name, '现金');
      expect(row.isDeleted, isFalse);
    });
  });

  group('余额 SUM 重算', () {
    late String cash;
    late String bank;

    setUp(() async {
      cash = await dao.createAccount(
        name: '现金',
        accountType: 'CASH',
        initialBalance: 10000,
      );
      bank = await dao.createAccount(
        name: '储蓄卡',
        accountType: 'DEBIT',
        initialBalance: 50000,
      );
    });

    Future<int> balanceOf(String accountId) async {
      final row = await (db.select(db.localAccountBalances)
            ..where((t) => t.accountId.equals(accountId)))
          .getSingle();
      return row.computedBalance;
    }

    test('期初余额 + 收入 − 支出 − 转出 + 转入', () async {
      expect(await balanceOf(cash), 10000);

      await dao.createTransaction(
        accountId: cash,
        txType: TxType.expense,
        amount: 2000,
        occurredAtMs: now,
      );
      expect(await balanceOf(cash), 8000);

      await dao.createTransaction(
        accountId: cash,
        txType: TxType.income,
        amount: 3000,
        occurredAtMs: now,
      );
      expect(await balanceOf(cash), 11000);

      await dao.createTransaction(
        accountId: cash,
        toAccountId: bank,
        txType: TxType.transfer,
        amount: 1000,
        occurredAtMs: now,
      );
      expect(await balanceOf(cash), 10000);
      expect(await balanceOf(bank), 51000);
    });

    test('跨币种转账按 to_amount 计入转入方', () async {
      await dao.createTransaction(
        accountId: cash,
        toAccountId: bank,
        txType: TxType.transfer,
        amount: 1000,
        toAmount: 150,
        occurredAtMs: now,
      );
      expect(await balanceOf(cash), 9000);
      expect(await balanceOf(bank), 50150);
    });

    test('改账后新旧账户都重算', () async {
      final txId = await dao.createTransaction(
        accountId: cash,
        txType: TxType.expense,
        amount: 2000,
        occurredAtMs: now,
      );
      expect(await balanceOf(cash), 8000);

      await dao.updateTransaction(txId, accountId: bank);
      expect(await balanceOf(cash), 10000);
      expect(await balanceOf(bank), 48000);
    });

    test('软删除的账单不计入余额，恢复后重新计入', () async {
      final txId = await dao.createTransaction(
        accountId: cash,
        txType: TxType.expense,
        amount: 2000,
        occurredAtMs: now,
      );
      await dao.softDeleteTransaction(txId);
      expect(await balanceOf(cash), 10000);

      await dao.restoreTransaction(txId);
      expect(await balanceOf(cash), 8000);
    });

    test('冲突冻结行照常计入余额（本机显示用户自己改的版本）', () async {
      final txId = await dao.createTransaction(
        accountId: cash,
        txType: TxType.expense,
        amount: 2000,
        occurredAtMs: now,
      );
      await (db.update(db.transactions)..where((t) => t.id.equals(txId))).write(
        const TransactionsCompanion(syncStatus: Value(SyncStatus.conflict)),
      );
      await dao.recalculateAllBalances();
      expect(await balanceOf(cash), 8000);
    });

    test('期初余额校准后余额随之变化', () async {
      await dao.updateAccount(cash, initialBalance: 20000);
      expect(await balanceOf(cash), 20000);
    });
  });

  group('领域校验', () {
    test('金额超过 10^13 不允许保存', () async {
      final id = await dao.createAccount(name: '现金', accountType: 'CASH');
      await expectLater(
        dao.createTransaction(
          accountId: id,
          txType: TxType.expense,
          amount: kMaxAmount + 1,
          occurredAtMs: now,
        ),
        throwsA(isA<LedgerValidationException>()),
      );
      await expectLater(
        dao.createTransaction(
          accountId: id,
          txType: TxType.expense,
          amount: -1,
          occurredAtMs: now,
        ),
        throwsA(isA<LedgerValidationException>()),
      );
    });

    test('转账形态非法被拒绝', () async {
      final cash = await dao.createAccount(name: '现金', accountType: 'CASH');
      final bank = await dao.createAccount(name: '储蓄卡', accountType: 'DEBIT');

      // 转账缺转入账户
      await expectLater(
        dao.createTransaction(
          accountId: cash,
          txType: TxType.transfer,
          amount: 100,
          occurredAtMs: now,
        ),
        throwsA(isA<LedgerValidationException>()),
      );
      // 转入账户等于转出账户
      await expectLater(
        dao.createTransaction(
          accountId: cash,
          toAccountId: cash,
          txType: TxType.transfer,
          amount: 100,
          occurredAtMs: now,
        ),
        throwsA(isA<LedgerValidationException>()),
      );
      // 收支带转入账户
      await expectLater(
        dao.createTransaction(
          accountId: cash,
          toAccountId: bank,
          txType: TxType.expense,
          amount: 100,
          occurredAtMs: now,
        ),
        throwsA(isA<LedgerValidationException>()),
      );
    });

    test('名称长度按 Unicode 码点计（emoji 不误伤）', () async {
      // 64 个 emoji = 64 码点但 128 个 UTF-16 码元，服务端 VARCHAR(64) 合法
      final name = '🍜' * 64;
      final id = await dao.createAccount(name: name, accountType: 'CASH');
      final row = await (db.select(db.accounts)..where((t) => t.id.equals(id)))
          .getSingle();
      expect(row.name, name);

      await expectLater(
        dao.createAccount(name: '🍜' * 65, accountType: 'CASH'),
        throwsA(isA<LedgerValidationException>()),
      );
    });

    test('账户类型白名单', () async {
      await expectLater(
        dao.createAccount(name: '现金', accountType: 'CRYPTO'),
        throwsA(isA<LedgerValidationException>()),
      );
    });
  });

  group('删除语义', () {
    test('删除账户 / 分类不级联删除账单', () async {
      final accountId = await dao.createAccount(
        name: '现金',
        accountType: 'CASH',
      );
      final categoryId = seedCategoryId(_bookId, 'expense:food');
      final txId = await dao.createTransaction(
        accountId: accountId,
        categoryId: categoryId,
        txType: TxType.expense,
        amount: 100,
        occurredAtMs: now,
      );

      await dao.softDeleteAccount(accountId);
      await dao.softDeleteCategory(categoryId);

      final tx = await (db.select(db.transactions)
            ..where((t) => t.id.equals(txId)))
          .getSingle();
      expect(tx.isDeleted, isFalse);
      expect(tx.accountId, accountId);
      expect(tx.categoryId, categoryId);
    });

    test('删除账本级联软删除账户、分类、账单', () async {
      final accountId = await dao.createAccount(
        name: '现金',
        accountType: 'CASH',
      );
      await dao.createTransaction(
        accountId: accountId,
        txType: TxType.expense,
        amount: 100,
        occurredAtMs: now,
      );

      await dao.softDeleteBook();

      expect((await db.select(db.books).getSingle()).isDeleted, isTrue);
      expect(
        (await db.select(db.accounts).get()).every((r) => r.isDeleted),
        isTrue,
      );
      expect(
        (await db.select(db.categories).get()).every((r) => r.isDeleted),
        isTrue,
      );
      expect(
        (await db.select(db.transactions).get()).every((r) => r.isDeleted),
        isTrue,
      );
    });

    test('账本下存在冲突冻结行时拒绝级联删除', () async {
      final accountId = await dao.createAccount(
        name: '现金',
        accountType: 'CASH',
      );
      final txId = await dao.createTransaction(
        accountId: accountId,
        txType: TxType.expense,
        amount: 100,
        occurredAtMs: now,
      );
      await (db.update(db.transactions)..where((t) => t.id.equals(txId))).write(
        const TransactionsCompanion(syncStatus: Value(SyncStatus.conflict)),
      );

      await expectLater(
        dao.softDeleteBook(),
        throwsA(isA<ConflictRowFrozenException>()),
      );
      expect((await db.select(db.books).getSingle()).isDeleted, isFalse);
    });
  });

  test('分类层级最多两级', () async {
    final parent = seedCategoryId(_bookId, 'expense:food');
    final child = await dao.createCategory(
      name: '早餐',
      txType: CategoryTxType.expense,
      icon: 'breakfast',
      parentId: parent,
    );
    await expectLater(
      dao.createCategory(
        name: '三级',
        txType: CategoryTxType.expense,
        icon: 'x',
        parentId: child,
      ),
      throwsA(isA<LedgerValidationException>()),
    );
  });

  group('信用卡额度与每月还款日（F09 / v4）', () {
    test('createAccount 支持可选 repaymentDay 与 null，且拒绝非法值与非信用卡账户', () async {
      final creditWithDay = await dao.createAccount(
        name: '招行信用卡',
        accountType: 'CREDIT',
        creditLimit: 2000000,
        repaymentDay: 5,
      );
      final row1 =
          await (db.select(db.accounts)
                ..where((t) => t.id.equals(creditWithDay)))
              .getSingle();
      expect(row1.creditLimit, 2000000);
      expect(row1.repaymentDay, 5);

      final creditNullDay = await dao.createAccount(
        name: '工行信用卡',
        accountType: 'CREDIT',
        creditLimit: null,
        repaymentDay: null,
      );
      final row2 =
          await (db.select(db.accounts)
                ..where((t) => t.id.equals(creditNullDay)))
              .getSingle();
      expect(row2.creditLimit, isNull);
      expect(row2.repaymentDay, isNull);

      for (final invalidDay in [0, -1, 32, 100]) {
        await expectLater(
          dao.createAccount(
            name: '非法还款日',
            accountType: 'CREDIT',
            repaymentDay: invalidDay,
          ),
          throwsA(isA<LedgerValidationException>()),
        );
      }

      await expectLater(
        dao.createAccount(
          name: '储蓄卡不可设还款日',
          accountType: 'DEBIT',
          repaymentDay: 10,
        ),
        throwsA(isA<LedgerValidationException>()),
      );
    });

    test('updateAccount 支持更新/清空 repaymentDay 与 creditLimit，且转非信用卡自动清空', () async {
      final id = await dao.createAccount(
        name: '招行信用卡',
        accountType: 'CREDIT',
        creditLimit: 1000000,
        repaymentDay: 5,
      );

      // 不传时保持原值（向后兼容）
      await dao.updateAccount(id, name: '招行白金卡');
      var row = await (db.select(db.accounts)..where((t) => t.id.equals(id)))
          .getSingle();
      expect(row.name, '招行白金卡');
      expect(row.creditLimit, 1000000);
      expect(row.repaymentDay, 5);

      // 更新合法还款日与额度
      await dao.updateAccount(id, creditLimit: 3000000, repaymentDay: 31);
      row = await (db.select(db.accounts)..where((t) => t.id.equals(id)))
          .getSingle();
      expect(row.creditLimit, 3000000);
      expect(row.repaymentDay, 31);

      // 非法还款日被拒绝
      await expectLater(
        dao.updateAccount(id, repaymentDay: 0),
        throwsA(isA<LedgerValidationException>()),
      );
      await expectLater(
        dao.updateAccount(id, repaymentDay: 32),
        throwsA(isA<LedgerValidationException>()),
      );

      // 显式清空
      await dao.updateAccount(
        id,
        clearCreditLimit: true,
        clearRepaymentDay: true,
      );
      row = await (db.select(db.accounts)..where((t) => t.id.equals(id)))
          .getSingle();
      expect(row.creditLimit, isNull);
      expect(row.repaymentDay, isNull);

      // 再次设置后切换为 DEBIT，自动清空 creditLimit 与 repaymentDay
      await dao.updateAccount(id, creditLimit: 500000, repaymentDay: 15);
      await dao.updateAccount(id, accountType: 'DEBIT');
      row = await (db.select(db.accounts)..where((t) => t.id.equals(id)))
          .getSingle();
      expect(row.accountType, 'DEBIT');
      expect(row.creditLimit, isNull);
      expect(row.repaymentDay, isNull);
    });
  });
}

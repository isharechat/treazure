import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../domain/ledger/ledger_exceptions.dart';
import '../../../domain/ledger/ledger_rules.dart';
import '../../../domain/seed/seed_categories.dart';
import '../../../domain/seed/seed_ids.dart';
import '../app_database.dart';
import '../tables/accounts_table.dart';
import '../tables/books_table.dart';
import '../tables/categories_table.dart';
import '../tables/sync_state_table.dart';
import '../tables/transactions_table.dart';

part 'ledger_dao.g.dart';

/// 业务读写 + 脏标记 + **角色断言** + 受影响账户余额 `SUM` 重算。
///
/// 所有写入都在**同一个 SQLite 事务**内完成：
/// 角色断言 → 业务行写入 → 同步元数据更新 → 受影响账户余额重算。
///
/// 角色断言是**安全边界，不靠 UI**：受限操作在事务内读本库
/// `sync_states.role` / `membership_status`，不满足即抛
/// [InsufficientRoleException]，事务回滚，**不产生任何脏行**。
///
/// 权限失败与版本冲突走**不同通道**：本 DAO 永不写 `sync_conflicts`，
/// 权限不足一律抛异常而不是开冲突工单（见 03 §6.5）。
@DriftAccessor(
  tables: [
    Books,
    Accounts,
    Categories,
    Transactions,
    LocalAccountBalances,
    SyncStates,
  ],
)
class LedgerDao extends DatabaseAccessor<AppDatabase> with _$LedgerDaoMixin {
  LedgerDao(super.attachedDatabase, {int Function()? clock})
    : _clock = clock ?? _systemClock;

  final int Function() _clock;

  static int _systemClock() => DateTime.now().toUtc().millisecondsSinceEpoch;

  int get _now => _clock();

  // ------------------------------------------------------------------
  // 建账（只有创建该账本的设备调用）
  // ------------------------------------------------------------------

  /// 创建账本：写 `sync_states` 初始行 + `books` 行 + 种子分类，**同一事务**。
  ///
  /// **只有创建该账本的设备调用**。加入已有账本的成员走 Snapshot 路径，
  /// 绝不调用本方法——否则每个成员都会往同一本账里塞一套默认分类（S8）。
  ///
  /// [seedCategories] 的 ID 由 `UUIDv5(ns, '<bookId>:category:<seedKey>')` 推导，
  /// 因此同一本账本的多台设备算出同一 ID，自然合并、不重复。
  Future<void> bootstrapBook({
    required String bookId,
    required String userId,
    required String deviceId,
    required String name,
    String currency = 'CNY',
    String? icon,
    int sortOrder = 0,
    List<SeedCategorySpec> seedCategories = const [],
  }) {
    return transaction(() async {
      checkTextLength(name, FieldLength.name, field: 'books.name');
      checkTextLength(currency, FieldLength.currency, field: 'books.currency');
      checkNullableTextLength(icon, FieldLength.icon, field: 'books.icon');

      final existing = await (select(syncStates)..limit(1)).getSingleOrNull();
      if (existing != null) {
        throw LedgerValidationException(
          '账本文件已初始化（bookId=${existing.bookId}），'
          '禁止重复 bootstrap：加入已有账本的成员不得生成种子数据',
        );
      }

      final now = _now;
      await into(syncStates).insert(
        SyncStatesCompanion.insert(
          bookId: bookId,
          userId: userId,
          deviceId: deviceId,
          role: const Value(BookRole.owner),
          membershipStatus: const Value(MembershipStatus.active),
        ),
      );

      await into(books).insert(
        BooksCompanion.insert(
          id: bookId,
          name: name,
          currency: Value(currency),
          icon: Value(icon),
          sortOrder: Value(sortOrder),
          createdAtMs: now,
          updatedAtMs: now,
        ),
      );

      for (final row in buildSeedCategoryRows(bookId, seedCategories)) {
        await into(categories).insert(
          CategoriesCompanion.insert(
            id: row.id,
            bookId: bookId,
            parentId: Value(row.parentId),
            name: row.name,
            txType: row.txType,
            icon: row.icon,
            colorHex: Value(row.colorHex),
            sortOrder: Value(row.sortOrder),
            createdAtMs: now,
            updatedAtMs: now,
          ),
        );
      }
    });
  }

  // ------------------------------------------------------------------
  // 账本元数据（仅 OWNER）
  // ------------------------------------------------------------------

  /// 修改账本元数据。仅 OWNER。
  Future<void> updateBook({
    String? name,
    String? currency,
    String? icon,
    int? sortOrder,
  }) {
    return transaction(() async {
      await _assertOwner('books.update');
      final book = await _requireBook();

      if (name != null) {
        checkTextLength(name, FieldLength.name, field: 'books.name');
      }
      if (currency != null) {
        checkTextLength(
          currency,
          FieldLength.currency,
          field: 'books.currency',
        );
      }
      if (icon != null) {
        checkTextLength(icon, FieldLength.icon, field: 'books.icon');
      }

      await (update(books)..where((t) => t.id.equals(book.id))).write(
        BooksCompanion(
          name: name == null ? const Value.absent() : Value(name),
          currency: currency == null ? const Value.absent() : Value(currency),
          icon: icon == null ? const Value.absent() : Value(icon),
          sortOrder: sortOrder == null
              ? const Value.absent()
              : Value(sortOrder),
          updatedAtMs: Value(_now),
          localRev: Value(book.localRev + 1),
          syncStatus: const Value(SyncStatus.pending),
        ),
      );
    });
  }

  /// 软删除账本：同一事务内级联软删除其下账户、分类、账单（每行都是一次「删除」）。
  ///
  /// 存在冲突冻结行时拒绝执行——级联删除会静默丢弃用户未合并的版本。
  Future<void> softDeleteBook() {
    return transaction(() async {
      await _assertOwner('books.softDelete');
      final book = await _requireBook();
      final now = _now;

      await _assertNoConflictRows('books.softDelete');

      final accountRows = await (select(
        accounts,
      )..where((t) => t.isDeleted.equals(false))).get();
      final categoryRows = await (select(
        categories,
      )..where((t) => t.isDeleted.equals(false))).get();
      final txRows = await (select(
        transactions,
      )..where((t) => t.isDeleted.equals(false))).get();

      await (update(books)..where((t) => t.id.equals(book.id))).write(
        BooksCompanion(
          isDeleted: const Value(true),
          deletedAtMs: Value(now),
          updatedAtMs: Value(now),
          localRev: Value(book.localRev + 1),
          syncStatus: const Value(SyncStatus.pending),
        ),
      );

      for (final row in accountRows) {
        await (update(accounts)..where((t) => t.id.equals(row.id))).write(
          AccountsCompanion(
            isDeleted: const Value(true),
            deletedAtMs: Value(now),
            updatedAtMs: Value(now),
            localRev: Value(row.localRev + 1),
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
      }
      for (final row in categoryRows) {
        await (update(categories)..where((t) => t.id.equals(row.id))).write(
          CategoriesCompanion(
            isDeleted: const Value(true),
            deletedAtMs: Value(now),
            updatedAtMs: Value(now),
            localRev: Value(row.localRev + 1),
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
      }
      for (final row in txRows) {
        await (update(transactions)..where((t) => t.id.equals(row.id))).write(
          TransactionsCompanion(
            isDeleted: const Value(true),
            deletedAtMs: Value(now),
            updatedAtMs: Value(now),
            localRev: Value(row.localRev + 1),
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
      }

      await _recalculateBalances(
        {
          for (final row in accountRows) row.id,
          for (final row in txRows) ...[row.accountId, row.toAccountId],
        }.whereType<String>(),
      );
    });
  }

  // ------------------------------------------------------------------
  // 账户（仅 OWNER）
  // ------------------------------------------------------------------

  void _checkRepaymentDay(int? repaymentDay, {required String accountType}) {
    if (repaymentDay == null) return;
    if (accountType != 'CREDIT') {
      throw const LedgerValidationException(
        'accounts.repaymentDay 仅 CREDIT 账户可设置',
      );
    }
    if (repaymentDay < 1 || repaymentDay > 31) {
      throw LedgerValidationException(
        'accounts.repaymentDay 必须在 1..31 之间，实际为 $repaymentDay',
      );
    }
  }

  /// 新增账户。仅 OWNER。返回新行 ID。
  Future<String> createAccount({
    required String name,
    required String accountType,
    String currency = 'CNY',
    int initialBalance = 0,
    bool includeInNet = true,
    int sortOrder = 0,
    String? id,
    int? creditLimit,
    int? repaymentDay,
  }) {
    return transaction(() async {
      await _assertOwner('accounts.insert');
      final bookId = await _requireBookId();

      checkTextLength(name, FieldLength.name, field: 'accounts.name');
      checkTextLength(
        accountType,
        FieldLength.accountType,
        field: 'accounts.accountType',
      );
      checkInSet(accountType, kAccountTypes, field: 'accounts.accountType');
      checkTextLength(
        currency,
        FieldLength.currency,
        field: 'accounts.currency',
      );
      checkAccountInitialBalance(
        initialBalance,
        accountType: accountType,
        field: 'accounts.initialBalance',
      );
      checkCreditLimit(
        creditLimit,
        accountType: accountType,
        field: 'accounts.creditLimit',
      );
      _checkRepaymentDay(repaymentDay, accountType: accountType);

      final now = _now;
      final rowId = id ?? newUuidV7();
      await into(accounts).insert(
        AccountsCompanion.insert(
          id: rowId,
          bookId: bookId,
          name: name,
          accountType: accountType,
          currency: Value(currency),
          initialBalance: Value(initialBalance),
          includeInNet: Value(includeInNet),
          sortOrder: Value(sortOrder),
          createdAtMs: now,
          updatedAtMs: now,
          creditLimit: Value(creditLimit),
          repaymentDay: Value(repaymentDay),
        ),
      );

      await _recalculateBalances({rowId});
      return rowId;
    });
  }

  /// 编辑账户（含期初余额校准、计入净资产开关）。仅 OWNER。
  Future<void> updateAccount(
    String id, {
    String? name,
    String? accountType,
    String? currency,
    int? initialBalance,
    bool? includeInNet,
    int? sortOrder,
    int? creditLimit,
    int? repaymentDay,
    bool clearCreditLimit = false,
    bool clearRepaymentDay = false,
  }) {
    return transaction(() async {
      await _assertOwner('accounts.update');
      final row = await _requireAccount(id);
      final effectiveType = accountType ?? row.accountType;

      if (name != null) {
        checkTextLength(name, FieldLength.name, field: 'accounts.name');
      }
      if (accountType != null) {
        checkTextLength(
          accountType,
          FieldLength.accountType,
          field: 'accounts.accountType',
        );
        checkInSet(accountType, kAccountTypes, field: 'accounts.accountType');
      }
      if (currency != null) {
        checkTextLength(
          currency,
          FieldLength.currency,
          field: 'accounts.currency',
        );
      }
      if (initialBalance != null) {
        checkAccountInitialBalance(
          initialBalance,
          accountType: effectiveType,
          field: 'accounts.initialBalance',
        );
      }
      if (creditLimit != null) {
        checkCreditLimit(
          creditLimit,
          accountType: effectiveType,
          field: 'accounts.creditLimit',
        );
      }
      if (repaymentDay != null) {
        _checkRepaymentDay(repaymentDay, accountType: effectiveType);
      }

      final clearingForNonCredit =
          accountType != null && accountType != 'CREDIT';

      await (update(accounts)..where((t) => t.id.equals(id))).write(
        AccountsCompanion(
          name: name == null ? const Value.absent() : Value(name),
          accountType: accountType == null
              ? const Value.absent()
              : Value(accountType),
          currency: currency == null ? const Value.absent() : Value(currency),
          initialBalance: initialBalance == null
              ? const Value.absent()
              : Value(initialBalance),
          includeInNet: includeInNet == null
              ? const Value.absent()
              : Value(includeInNet),
          sortOrder: sortOrder == null
              ? const Value.absent()
              : Value(sortOrder),
          creditLimit: (clearCreditLimit || clearingForNonCredit)
              ? const Value(null)
              : (creditLimit == null
                    ? const Value.absent()
                    : Value(creditLimit)),
          repaymentDay: (clearRepaymentDay || clearingForNonCredit)
              ? const Value(null)
              : (repaymentDay == null
                    ? const Value.absent()
                    : Value(repaymentDay)),
          updatedAtMs: Value(_now),
          localRev: Value(row.localRev + 1),
          syncStatus: const Value(SyncStatus.pending),
        ),
      );

      await _recalculateBalances({id});
    });
  }

  /// 软删除账户。仅 OWNER。**不级联删除账单**——账单在 UI 中归入「已删除账户」。
  Future<void> softDeleteAccount(String id) {
    return transaction(() async {
      await _assertOwner('accounts.softDelete');
      final row = await _requireAccount(id);
      final now = _now;

      await (update(accounts)..where((t) => t.id.equals(id))).write(
        AccountsCompanion(
          isDeleted: const Value(true),
          deletedAtMs: Value(now),
          updatedAtMs: Value(now),
          localRev: Value(row.localRev + 1),
          syncStatus: const Value(SyncStatus.pending),
        ),
      );

      await _recalculateBalances({id});
    });
  }

  /// 恢复已软删除的账户。仅 OWNER。
  Future<void> restoreAccount(String id) {
    return transaction(() async {
      await _assertOwner('accounts.restore');
      final row = await _requireAccount(id);
      final now = _now;

      await (update(accounts)..where((t) => t.id.equals(id))).write(
        AccountsCompanion(
          isDeleted: const Value(false),
          deletedAtMs: const Value(null),
          updatedAtMs: Value(now),
          localRev: Value(row.localRev + 1),
          syncStatus: const Value(SyncStatus.pending),
        ),
      );

      await _recalculateBalances({id});
    });
  }

  // ------------------------------------------------------------------
  // 分类（仅 OWNER）
  // ------------------------------------------------------------------

  /// 新增分类。仅 OWNER。返回新行 ID。
  Future<String> createCategory({
    required String name,
    required int txType,
    required String icon,
    String? colorHex,
    String? parentId,
    int sortOrder = 0,
    String? id,
  }) {
    return transaction(() async {
      await _assertOwner('categories.insert');
      final bookId = await _requireBookId();

      checkTextLength(name, FieldLength.name, field: 'categories.name');
      checkInSet(txType, CategoryTxType.values, field: 'categories.txType');
      checkTextLength(icon, FieldLength.icon, field: 'categories.icon');
      checkNullableTextLength(
        colorHex,
        FieldLength.colorHex,
        field: 'categories.colorHex',
      );
      await _assertCategoryDepth(parentId);

      final now = _now;
      final rowId = id ?? newUuidV7();
      await into(categories).insert(
        CategoriesCompanion.insert(
          id: rowId,
          bookId: bookId,
          parentId: Value(parentId),
          name: name,
          txType: txType,
          icon: icon,
          colorHex: Value(colorHex),
          sortOrder: Value(sortOrder),
          createdAtMs: now,
          updatedAtMs: now,
        ),
      );
      return rowId;
    });
  }

  /// 编辑分类。仅 OWNER。
  Future<void> updateCategory(
    String id, {
    String? name,
    int? txType,
    String? icon,
    String? colorHex,
    String? parentId,
    bool clearParent = false,
    int? sortOrder,
  }) {
    return transaction(() async {
      await _assertOwner('categories.update');
      final row = await _requireCategory(id);

      if (name != null) {
        checkTextLength(name, FieldLength.name, field: 'categories.name');
      }
      if (txType != null) {
        checkInSet(txType, CategoryTxType.values, field: 'categories.txType');
      }
      if (icon != null) {
        checkTextLength(icon, FieldLength.icon, field: 'categories.icon');
      }
      if (colorHex != null) {
        checkTextLength(
          colorHex,
          FieldLength.colorHex,
          field: 'categories.colorHex',
        );
      }
      if (parentId != null) {
        if (parentId == id) {
          throw const LedgerValidationException('分类不能以自己为父分类');
        }
        await _assertCategoryDepth(parentId);
        // 防止把「已有子分类的分类」降级为二级而形成三级层级（层级上限 2）。
        final hasActiveChildren =
            await (select(categories)..where(
                  (t) => t.parentId.equals(id) & t.isDeleted.equals(false),
                ))
                .get();
        if (hasActiveChildren.isNotEmpty) {
          throw const LedgerValidationException('该分类下已有子分类，不能改为二级分类');
        }
      }

      await (update(categories)..where((t) => t.id.equals(id))).write(
        CategoriesCompanion(
          name: name == null ? const Value.absent() : Value(name),
          txType: txType == null ? const Value.absent() : Value(txType),
          icon: icon == null ? const Value.absent() : Value(icon),
          colorHex: colorHex == null ? const Value.absent() : Value(colorHex),
          parentId: clearParent
              ? const Value(null)
              : (parentId == null ? const Value.absent() : Value(parentId)),
          sortOrder: sortOrder == null
              ? const Value.absent()
              : Value(sortOrder),
          updatedAtMs: Value(_now),
          localRev: Value(row.localRev + 1),
          syncStatus: const Value(SyncStatus.pending),
        ),
      );
    });
  }

  /// 软删除分类。仅 OWNER。**不级联删除账单**——账单在 UI 中归入「未分类」。
  Future<void> softDeleteCategory(String id) {
    return transaction(() async {
      await _assertOwner('categories.softDelete');
      final row = await _requireCategory(id);
      final now = _now;

      await (update(categories)..where((t) => t.id.equals(id))).write(
        CategoriesCompanion(
          isDeleted: const Value(true),
          deletedAtMs: Value(now),
          updatedAtMs: Value(now),
          localRev: Value(row.localRev + 1),
          syncStatus: const Value(SyncStatus.pending),
        ),
      );
    });
  }

  /// 恢复已软删除的分类。仅 OWNER。
  Future<void> restoreCategory(String id) {
    return transaction(() async {
      await _assertOwner('categories.restore');
      final row = await _requireCategory(id);
      final now = _now;

      await (update(categories)..where((t) => t.id.equals(id))).write(
        CategoriesCompanion(
          isDeleted: const Value(false),
          deletedAtMs: const Value(null),
          updatedAtMs: Value(now),
          localRev: Value(row.localRev + 1),
          syncStatus: const Value(SyncStatus.pending),
        ),
      );
    });
  }

  /// 单事务批量更新分类排序，避免逐条开事务造成的磁盘同步开销。仅 OWNER。
  Future<void> reorderCategories(List<String> orderedIds) {
    if (orderedIds.isEmpty) return Future.value();
    return transaction(() async {
      await _assertOwner('categories.reorder');
      final now = _now;
      final existing = await (select(
        categories,
      )..where((t) => t.id.isIn(orderedIds))).get();
      final byId = {for (final row in existing) row.id: row};
      for (var i = 0; i < orderedIds.length; i++) {
        final id = orderedIds[i];
        final row = byId[id];
        if (row == null) continue;
        _assertNotFrozen('categories', id, row.syncStatus);
        final nextSort = i * 10;
        if (row.sortOrder == nextSort) continue;
        await (update(categories)..where((t) => t.id.equals(id))).write(
          CategoriesCompanion(
            sortOrder: Value(nextSort),
            updatedAtMs: Value(now),
            localRev: Value(row.localRev + 1),
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
      }
    });
  }

  /// 单事务批量将已删除账户下的历史账单迁移到目标账户，仅重算受影响的两个账户余额。
  Future<int> migrateAccountTransactions({
    required String fromAccountId,
    required String toAccountId,
  }) {
    if (fromAccountId == toAccountId) return Future.value(0);
    return transaction(() async {
      await _assertActiveMember('transactions.migrateAccount');
      await _requireAccount(toAccountId);
      final rows =
          await (select(transactions)..where(
                (t) =>
                    t.isDeleted.equals(false) &
                    (t.accountId.equals(fromAccountId) |
                        t.toAccountId.equals(fromAccountId)),
              ))
              .get();
      if (rows.isEmpty) return 0;

      final now = _now;
      var migrated = 0;
      for (final row in rows) {
        _assertNotFrozen('transactions', row.id, row.syncStatus);
        final newAccountId = row.accountId == fromAccountId
            ? toAccountId
            : row.accountId;
        final newToAccountId = row.toAccountId == fromAccountId
            ? toAccountId
            : row.toAccountId;
        await (update(transactions)..where((t) => t.id.equals(row.id))).write(
          TransactionsCompanion(
            accountId: Value(newAccountId),
            toAccountId: Value(newToAccountId),
            updatedAtMs: Value(now),
            localRev: Value(row.localRev + 1),
            syncStatus: const Value(SyncStatus.pending),
          ),
        );
        migrated++;
      }

      if (migrated > 0) {
        await _recalculateBalances({fromAccountId, toAccountId});
      }
      return migrated;
    });
  }

  // ------------------------------------------------------------------
  // 账单（OWNER / EDITOR 均可）
  // ------------------------------------------------------------------

  /// 记一笔。OWNER / EDITOR 均可。返回新行 ID。
  Future<String> createTransaction({
    required String accountId,
    required int txType,
    required int amount,
    required int occurredAtMs,
    String? toAccountId,
    String? categoryId,
    int? toAmount,
    int? tzOffsetMin,
    String? note,
    String metadataJson = '{}',
    String? id,
  }) {
    return transaction(() async {
      await _assertActiveMember('transactions.insert');
      final bookId = await _requireBookId();

      _validateTransaction(
        txType: txType,
        accountId: accountId,
        toAccountId: toAccountId,
        categoryId: categoryId,
        amount: amount,
        toAmount: toAmount,
        tzOffsetMin: tzOffsetMin,
        note: note,
      );

      final now = _now;
      final rowId = id ?? newUuidV7();
      await _checkRefundLink(
        accountId: accountId,
        amount: amount,
        txType: txType,
        metadata: metadataJson,
      );
      await into(transactions).insert(
        TransactionsCompanion.insert(
          id: rowId,
          bookId: bookId,
          accountId: accountId,
          toAccountId: Value(toAccountId),
          categoryId: Value(categoryId),
          txType: txType,
          amount: amount,
          toAmount: Value(toAmount),
          occurredAtMs: occurredAtMs,
          tzOffsetMin: Value(tzOffsetMin),
          note: Value(note),
          metadataJson: Value(metadataJson),
          createdAtMs: now,
          updatedAtMs: now,
        ),
      );

      await _recalculateBalances({accountId, toAccountId});
      return rowId;
    });
  }

  /// 改账。OWNER / EDITOR 均可（含他人记录）。
  Future<void> updateTransaction(
    String id, {
    String? accountId,
    int? txType,
    int? amount,
    int? occurredAtMs,
    String? toAccountId,
    bool clearToAccount = false,
    String? categoryId,
    bool clearCategory = false,
    int? toAmount,
    bool clearToAmount = false,
    int? tzOffsetMin,
    bool clearTzOffset = false,
    String? note,
    bool clearNote = false,
    String? metadataJson,
  }) {
    return transaction(() async {
      await _assertActiveMember('transactions.update');
      final row = await _requireTransaction(id);

      final newAccountId = accountId ?? row.accountId;
      final newTxType = txType ?? row.txType;
      final newToAccountId = clearToAccount
          ? null
          : (toAccountId ?? row.toAccountId);
      final newCategoryId = clearCategory
          ? null
          : (categoryId ?? row.categoryId);
      final newAmount = amount ?? row.amount;
      final newToAmount = clearToAmount ? null : (toAmount ?? row.toAmount);
      final newTzOffsetMin = clearTzOffset
          ? null
          : (tzOffsetMin ?? row.tzOffsetMin);
      final newNote = clearNote ? null : (note ?? row.note);
      if (row.isDeleted) {
        throw const LedgerValidationException('账单已删除，请先恢复');
      }

      _validateTransaction(
        txType: newTxType,
        accountId: newAccountId,
        toAccountId: newToAccountId,
        categoryId: newCategoryId,
        amount: newAmount,
        toAmount: newToAmount,
        tzOffsetMin: newTzOffsetMin,
        note: newNote,
      );

      await _checkRefundLink(
        previous: row,
        accountId: newAccountId,
        amount: newAmount,
        txType: newTxType,
        metadata: metadataJson ?? row.metadataJson,
      );

      await (update(transactions)..where((t) => t.id.equals(id))).write(
        TransactionsCompanion(
          accountId: Value(newAccountId),
          toAccountId: Value(newToAccountId),
          categoryId: Value(newCategoryId),
          txType: Value(newTxType),
          amount: Value(newAmount),
          toAmount: Value(newToAmount),
          occurredAtMs: occurredAtMs == null
              ? const Value.absent()
              : Value(occurredAtMs),
          tzOffsetMin: Value(newTzOffsetMin),
          note: Value(newNote),
          metadataJson: metadataJson == null
              ? const Value.absent()
              : Value(metadataJson),
          updatedAtMs: Value(_now),
          localRev: Value(row.localRev + 1),
          syncStatus: const Value(SyncStatus.pending),
        ),
      );

      await _recalculateBalances({
        row.accountId,
        row.toAccountId,
        newAccountId,
        newToAccountId,
      });
    });
  }

  /// 软删除账单。OWNER / EDITOR 均可（含他人记录）。
  Future<void> softDeleteTransaction(String id) {
    return transaction(() async {
      await _assertActiveMember('transactions.softDelete');
      final row = await _requireTransaction(id);
      if (row.isDeleted) return;
      final now = _now;

      await (update(transactions)..where((t) => t.id.equals(id))).write(
        TransactionsCompanion(
          isDeleted: const Value(true),
          deletedAtMs: Value(now),
          updatedAtMs: Value(now),
          localRev: Value(row.localRev + 1),
          syncStatus: const Value(SyncStatus.pending),
        ),
      );

      await _recalculateBalances({row.accountId, row.toAccountId});
    });
  }

  /// 恢复已软删除的账单。OWNER / EDITOR 均可。
  Future<void> restoreTransaction(String id) {
    return transaction(() async {
      await _assertActiveMember('transactions.restore');
      final row = await _requireTransaction(id);
      if (!row.isDeleted) return;
      await _checkRefundLink(
        previous: row,
        accountId: row.accountId,
        amount: row.amount,
        txType: row.txType,
        metadata: row.metadataJson,
      );
      final now = _now;

      await (update(transactions)..where((t) => t.id.equals(id))).write(
        TransactionsCompanion(
          isDeleted: const Value(false),
          deletedAtMs: const Value(null),
          updatedAtMs: Value(now),
          localRev: Value(row.localRev + 1),
          syncStatus: const Value(SyncStatus.pending),
        ),
      );

      await _recalculateBalances({row.accountId, row.toAccountId});
    });
  }

  // ------------------------------------------------------------------
  // 余额重算
  // ------------------------------------------------------------------

  /// 全量重算所有账户余额。
  ///
  /// Soft / Hard Reset 后与每日首次同步完成后执行一次作为校准。
  Future<void> recalculateAllBalances() {
    return transaction(() async {
      final rows = await select(accounts).get();
      await _recalculateBalances(rows.map((r) => r.id));
    });
  }

  /// 受影响账户余额 `SUM` 重算（不做增量加减）。
  ///
  /// 冲突冻结行照常计入余额——本机显示的永远是用户自己改的版本。
  Future<void> _recalculateBalances(Iterable<String?> accountIds) async {
    final ids = accountIds.whereType<String>().toSet();
    if (ids.isEmpty) return;

    final now = _now;
    for (final id in ids) {
      await customUpdate(
        '''
INSERT INTO local_account_balances (account_id, computed_balance, recalculated_at_ms)
SELECT a.id,
       a.initial_balance
     + COALESCE((SELECT SUM(CASE t.tx_type WHEN 2 THEN t.amount ELSE -t.amount END)
                 FROM transactions t
                 WHERE t.account_id = a.id AND t.is_deleted = 0), 0)
     + COALESCE((SELECT SUM(COALESCE(t.to_amount, t.amount))
                 FROM transactions t
                 WHERE t.to_account_id = a.id AND t.is_deleted = 0 AND t.tx_type = 3), 0),
       ?
FROM accounts a
WHERE a.id = ?
ON CONFLICT (account_id) DO UPDATE
SET computed_balance = excluded.computed_balance,
    recalculated_at_ms = excluded.recalculated_at_ms;
''',
        variables: [Variable.withInt(now), Variable.withString(id)],
        updates: {localAccountBalances},
      );
    }
  }

  // ------------------------------------------------------------------
  // 断言与读取
  // ------------------------------------------------------------------

  /// 断言当前成员可写（ACTIVE 成员，OWNER / EDITOR 均可）。
  Future<SyncState> _assertActiveMember(String operation) async {
    final state = await _requireSyncState();
    if (state.membershipStatus != MembershipStatus.active) {
      throw InsufficientRoleException(
        operation: operation,
        requiredRole: '${BookRole.owner} / ${BookRole.editor}（ACTIVE 成员）',
        actualRole: state.role,
        membershipStatus: state.membershipStatus,
      );
    }
    return state;
  }

  /// 断言当前成员是 OWNER。账本骨架（books / accounts / categories）仅 OWNER 可写。
  Future<SyncState> _assertOwner(String operation) async {
    final state = await _requireSyncState();
    if (state.membershipStatus != MembershipStatus.active ||
        state.role != BookRole.owner) {
      throw InsufficientRoleException(
        operation: operation,
        requiredRole: BookRole.owner,
        actualRole: state.role,
        membershipStatus: state.membershipStatus,
      );
    }
    return state;
  }

  Future<SyncState> _requireSyncState() async {
    final state = await (select(syncStates)..limit(1)).getSingleOrNull();
    if (state == null) {
      throw const InsufficientRoleException(
        operation: 'sync_states',
        requiredRole: BookRole.owner,
        actualRole: 'UNKNOWN',
        membershipStatus: 'UNKNOWN',
      );
    }
    return state;
  }

  Future<String> _requireBookId() async {
    final state = await _requireSyncState();
    return state.bookId;
  }

  Future<Book> _requireBook() async {
    final book = await (select(books)..limit(1)).getSingleOrNull();
    if (book == null) {
      throw const LedgerValidationException('账本文件内没有 books 行');
    }
    _assertNotFrozen('books', book.id, book.syncStatus);
    return book;
  }

  Future<Account> _requireAccount(String id) async {
    final row = await (select(
      accounts,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) {
      throw LedgerValidationException('账户不存在：$id');
    }
    _assertNotFrozen('accounts', id, row.syncStatus);
    return row;
  }

  Future<Category> _requireCategory(String id) async {
    final row = await (select(
      categories,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) {
      throw LedgerValidationException('分类不存在：$id');
    }
    _assertNotFrozen('categories', id, row.syncStatus);
    return row;
  }

  Future<LedgerTransaction> _requireTransaction(String id) async {
    final row = await (select(
      transactions,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) {
      throw LedgerValidationException('账单不存在：$id');
    }
    _assertNotFrozen('transactions', id, row.syncStatus);
    return row;
  }

  /// 冲突行（`sync_status = 2`）**不允许直接编辑**，只能走显式合并。
  void _assertNotFrozen(String entity, String rowId, int syncStatus) {
    if (syncStatus == SyncStatus.conflict) {
      throw ConflictRowFrozenException(entity: entity, rowId: rowId);
    }
  }

  Future<void> _assertNoConflictRows(String operation) async {
    final frozenAccounts =
        await (select(accounts)
              ..where((t) => t.syncStatus.equals(SyncStatus.conflict))
              ..limit(1))
            .getSingleOrNull();
    if (frozenAccounts != null) {
      throw ConflictRowFrozenException(
        entity: 'accounts',
        rowId: frozenAccounts.id,
      );
    }
    final frozenCategories =
        await (select(categories)
              ..where((t) => t.syncStatus.equals(SyncStatus.conflict))
              ..limit(1))
            .getSingleOrNull();
    if (frozenCategories != null) {
      throw ConflictRowFrozenException(
        entity: 'categories',
        rowId: frozenCategories.id,
      );
    }
    final frozenTransactions =
        await (select(transactions)
              ..where((t) => t.syncStatus.equals(SyncStatus.conflict))
              ..limit(1))
            .getSingleOrNull();
    if (frozenTransactions != null) {
      throw ConflictRowFrozenException(
        entity: 'transactions',
        rowId: frozenTransactions.id,
      );
    }
  }

  /// 层级深度限制为 2：父分类本身必须是一级分类。
  Future<void> _assertCategoryDepth(String? parentId) async {
    if (parentId == null) return;
    final parent = await (select(
      categories,
    )..where((t) => t.id.equals(parentId))).getSingleOrNull();
    if (parent == null) {
      throw LedgerValidationException('父分类不存在：$parentId');
    }
    if (parent.parentId != null) {
      throw const LedgerValidationException('分类层级最多两级');
    }
  }

  // 与余额重算共用写事务。UI 的剩余额度只是预览，两次提交可能读到同一快照。
  Future<void> _checkRefundLink({
    LedgerTransaction? previous,
    required String accountId,
    required int amount,
    required int txType,
    required String metadata,
  }) async {
    final parentId = _refundParent(metadata);
    if (previous != null && _refundParent(previous.metadataJson) != parentId) {
      throw const LedgerValidationException('不能改变退款与原账单的关联');
    }
    if (parentId != null) {
      if (txType != TxType.income || amount <= 0) {
        throw const LedgerValidationException('退款必须为正数到账流水');
      }
      final parent = await _requireTransaction(parentId);
      _assertNotFrozen('transactions', parent.id, parent.syncStatus);
      if (parent.isDeleted ||
          parent.txType != TxType.expense ||
          _refundParent(parent.metadataJson) != null) {
        throw const LedgerValidationException('原支出账单不可用');
      }
      final target = await _requireAccount(accountId);
      final source = await _requireAccount(parent.accountId);
      if (target.isDeleted || source.currency != target.currency) {
        throw const LedgerValidationException('请选择与原支出同币种的可用账户');
      }
      final other = await _refundedTotal(parentId, exclude: previous?.id);
      if (amount > parent.amount - other) {
        throw const LedgerValidationException('退款超过当前剩余可退金额，请重新核对');
      }
    } else if (previous != null &&
        previous.txType == TxType.expense &&
        (previous.isDeleted ||
            amount < previous.amount ||
            previous.accountId != accountId ||
            previous.txType != txType)) {
      final refunded = await _refundedTotal(previous.id);
      if (refunded == 0) return;
      if (txType != TxType.expense || amount < refunded) {
        throw const LedgerValidationException('已退款的原账单须保留支出类型，金额不能低于已退总额');
      }
      if (accountId != previous.accountId &&
          (await _requireAccount(previous.accountId)).currency !=
              (await _requireAccount(accountId)).currency) {
        throw const LedgerValidationException('已退款的原账单不能更换币种');
      }
    }
  }

  String? _refundParent(String raw) {
    if (raw == '{}') return null;
    final Object? metadata;
    try {
      metadata = jsonDecode(raw);
    } on FormatException {
      // 历史记录可能带有非 JSON 扩展字段。读取时与视图层一样忽略。
      return null;
    }
    if (metadata is! Map ||
        metadata[kTxMetadataRecordKind] != TxRecordKind.refund) {
      return null;
    }
    final parent = metadata[kTxMetadataRefundOf];
    if (parent is! String || parent.isEmpty) {
      throw const LedgerValidationException('退款缺少原账单');
    }
    return parent;
  }

  Future<int> _refundedTotal(String parentId, {String? exclude}) async {
    final row = await customSelect(
      '''
      SELECT coalesce(sum(amount), 0) AS total
        FROM transactions
       WHERE is_deleted = 0 AND id <> ? AND metadata_json <> '{}'
         AND CASE WHEN json_valid(metadata_json) THEN
           json_extract(metadata_json, '\$.$kTxMetadataRecordKind') = ?
           AND json_extract(metadata_json, '\$.$kTxMetadataRefundOf') = ?
         ELSE 0 END
      ''',
      variables: [
        Variable.withString(exclude ?? ''),
        Variable.withString(TxRecordKind.refund),
        Variable.withString(parentId),
      ],
    ).getSingle();
    return row.read<int>('total');
  }

  void _validateTransaction({
    required int txType,
    required String accountId,
    required String? toAccountId,
    required String? categoryId,
    required int amount,
    required int? toAmount,
    required int? tzOffsetMin,
    required String? note,
  }) {
    checkInSet(txType, TxType.values, field: 'transactions.txType');
    checkAmount(amount, field: 'transactions.amount');
    checkNullableAmount(toAmount, field: 'transactions.toAmount');
    checkTzOffset(tzOffsetMin);
    checkNullableTextLength(note, FieldLength.note, field: 'transactions.note');
    checkTransactionShape(
      txType: txType,
      accountId: accountId,
      toAccountId: toAccountId,
      categoryId: categoryId,
      toAmount: toAmount,
    );
  }
}

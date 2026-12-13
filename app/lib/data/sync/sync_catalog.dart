/// 目录库写入：账本 → 文件 / 角色 / 成员状态 / 只读标记。
///
/// **目录不是唯一真相，服务端才是**：这里只是 `GET /api/v1/books` 的本地镜像，
/// 丢失可从文件名扫描 + 服务端重建。
library;

import 'package:drift/drift.dart';

import '../../domain/ledger/ledger_rules.dart';
import '../../domain/sync/sync_models.dart';
import '../local/registry_database.dart';

/// 目录刷新与只读标记。
class SyncCatalogStore {
  SyncCatalogStore(this.registry, {int Function()? clock})
    : _clock = clock ?? _systemClock;

  final RegistryDatabase registry;
  final int Function() _clock;

  static int _systemClock() => DateTime.now().toUtc().millisecondsSinceEpoch;

  /// 用服务端账本列表刷新目录。
  ///
  /// 返回本机仍需同步的账本 ID（ACTIVE 且非只读）。
  Future<List<String>> refresh(String userId, List<RemoteBook> books) {
    return registry.transaction(() async {
      final now = _now;
      final active = <String>[];

      for (final book in books) {
        final existing = await (registry.select(registry.bookRegistry)
              ..where((t) => t.bookId.equals(book.bookId)))
            .getSingleOrNull();

        final readOnly = book.isReadOnly;
        if (!readOnly && book.membershipStatus == MembershipStatus.active) {
          active.add(book.bookId);
        }

        if (existing == null) {
          await registry.into(registry.bookRegistry).insert(
            BookRegistryCompanion.insert(
              bookId: book.bookId,
              fileName: bookFileName(userId, book.bookId),
              displayName: book.name,
              currency: Value(book.currency),
              role: book.role,
              membershipStatus: book.membershipStatus,
              readOnly: Value(readOnly),
              memberCount: Value(book.memberCount),
              removedAtMs: Value(book.removedAtMs),
              removedByName: Value(book.removedBy),
              membershipUpdatedAtMs: now,
            ),
          );
          continue;
        }

        await (registry.update(registry.bookRegistry)
              ..where((t) => t.bookId.equals(book.bookId)))
            .write(
              BookRegistryCompanion(
                displayName: Value(book.name),
                currency: Value(book.currency),
                role: Value(book.role),
                membershipStatus: Value(book.membershipStatus),
                readOnly: Value(readOnly),
                memberCount: Value(book.memberCount),
                removedAtMs: Value(book.removedAtMs),
                removedByName: Value(book.removedBy),
                membershipUpdatedAtMs: Value(now),
              ),
            );
      }

      return active;
    });
  }

  /// 标记只读副本（成员被移除 / 主动退出 / 账本已删除）。
  Future<void> markReadOnly({
    required String bookId,
    required String membershipStatus,
    int? removedAtMs,
    String? removedByName,
  }) async {
    await (registry.update(registry.bookRegistry)
          ..where((t) => t.bookId.equals(bookId)))
        .write(
          BookRegistryCompanion(
            membershipStatus: Value(membershipStatus),
            readOnly: const Value(true),
            removedAtMs: Value(removedAtMs),
            removedByName: Value(removedByName),
            membershipUpdatedAtMs: Value(_now),
          ),
        );
  }

  /// 刷新列表角标（OPEN 冲突数）。
  Future<void> updateOpenConflictCount(String bookId, int count) async {
    await (registry.update(registry.bookRegistry)
          ..where((t) => t.bookId.equals(bookId)))
        .write(BookRegistryCompanion(openConflictCount: Value(count)));
  }

  /// 本机需要同步的账本（ACTIVE 且非只读），按排序。
  Future<List<BookEntry>> syncableBooks() {
    return (registry.select(registry.bookRegistry)
          ..where(
            (t) =>
                t.readOnly.equals(false) &
                t.membershipStatus.equals(MembershipStatus.active),
          )
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();
  }

  /// 查询账号级 `AUTH_REQUIRED` 暂停状态（重启不丢失）。
  Future<bool> isAuthRequired(String userId) async {
    final row = await (registry.select(registry.accountAuthStates)
          ..where((t) => t.userId.equals(userId)))
        .getSingleOrNull();
    return row?.authRequired ?? false;
  }

  /// 写入或清除账号级 `AUTH_REQUIRED` 暂停状态。
  Future<void> setAuthRequired(String userId, {required bool required}) async {
    await registry.into(registry.accountAuthStates).insertOnConflictUpdate(
      AccountAuthStatesCompanion(
        userId: Value(userId),
        authRequired: Value(required),
        pausedAtMs: Value(required ? _now : null),
      ),
    );
  }

  int get _now => _clock();
}

/// 账本文件名：`treazure_<userId>__b_<bookId>.sqlite`。
String bookFileName(String userId, String bookId) =>
    'treazure_${userId}__b_$bookId.sqlite';

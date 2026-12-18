import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/daos/ledger_dao.dart';
import 'package:treazure/domain/ledger/ledger_exceptions.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';

void main() {
  late Directory dir;
  late AppDatabase db;
  late LedgerDao dao;
  late String account;
  late String original;
  final dec = DateTime(2026, 12, 31, 23, 59, 59, 999).millisecondsSinceEpoch;
  final jan = dec + 1;

  void open() {
    db = AppDatabase(NativeDatabase(File('${dir.path}/guest.sqlite')));
    dao = LedgerDao(db);
  }

  String link(String id) => jsonEncode({
    kTxMetadataRecordKind: TxRecordKind.refund,
    kTxMetadataRefundOf: id,
    'extra': 'preserved',
  });
  Future<String> refund(int amount, {String? parent}) => dao.createTransaction(
    accountId: account,
    txType: TxType.income,
    amount: amount,
    occurredAtMs: jan,
    metadataJson: link(parent ?? original),
  );

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('treazure-refund-');
    open();
    await dao.bootstrapBook(
      bookId: '0193a0aa-0000-7000-8000-000000000001',
      userId: 'guest',
      deviceId: 'local',
      name: '合成样本',
    );
    account = await dao.createAccount(name: '现金', accountType: 'CASH');
    original = await dao.createTransaction(
      accountId: account,
      txType: TxType.expense,
      amount: 1001,
      occurredAtMs: dec,
    );
  });

  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  test('并发退款在同一个事务中检查剩余额度，跨年重开可读', () async {
    Future<bool> attempt() async {
      try {
        await refund(501);
        return true;
      } on LedgerValidationException {
        return false;
      }
    }

    final ok = await Future.wait([attempt(), attempt()]);
    expect(ok.where((e) => e), hasLength(1));
    final second = await refund(500);
    await db.close();
    open();
    final rows = await db.select(db.transactions).get();
    expect(rows, hasLength(3));
    expect(rows.singleWhere((t) => t.id == original).occurredAtMs, dec);
    expect(rows.singleWhere((t) => t.id == second).occurredAtMs, jan);
    expect(
      rows
          .where((t) => t.occurredAtMs == jan)
          .fold<int>(0, (n, t) => n + t.amount),
      1001,
    );
    expect(
      (await db.select(db.localAccountBalances).getSingle()).computedBalance,
      0,
    );
  });

  test('删除再补退后，恢复超额失败保留删除状态和余额，释放额度可重试', () async {
    final id = await refund(701);
    await dao.softDeleteTransaction(id);
    final replacement = await refund(1001);
    await expectLater(
      dao.restoreTransaction(id),
      throwsA(isA<LedgerValidationException>()),
    );
    final row = (await db.select(db.transactions).get()).singleWhere(
      (r) => r.id == id,
    );
    expect(row.isDeleted, isTrue);
    expect(
      (await db.select(db.localAccountBalances).getSingle()).computedBalance,
      0,
    );
    await dao.softDeleteTransaction(replacement);
    await dao.restoreTransaction(id);
    await dao.updateTransaction(id, amount: 700);
    expect(
      (await db.select(db.localAccountBalances).getSingle()).computedBalance,
      -301,
    );
    await db
        .update(db.syncStates)
        .write(
          const SyncStatesCompanion(
            membershipStatus: Value(MembershipStatus.removed),
          ),
        );
    await expectLater(
      dao.softDeleteTransaction(id),
      throwsA(isA<InsufficientRoleException>()),
    );
    expect(
      (await db.select(db.localAccountBalances).getSingle()).computedBalance,
      -301,
    );
  });

  test('退款不能改绑或变收入，原支出不能小于已退或改成其他类型', () async {
    final id = await refund(701);
    final other = await dao.createTransaction(
      accountId: account,
      txType: TxType.expense,
      amount: 800,
      occurredAtMs: dec,
    );
    final invalid = throwsA(isA<LedgerValidationException>());
    await expectLater(
      dao.updateTransaction(id, metadataJson: link(other)),
      invalid,
    );
    await expectLater(dao.updateTransaction(id, metadataJson: '{}'), invalid);
    await expectLater(dao.updateTransaction(original, amount: 700), invalid);
    await expectLater(
      dao.updateTransaction(original, txType: TxType.income),
      invalid,
    );
    await expectLater(refund(1, parent: id), invalid);
    await dao.softDeleteTransaction(original);
    await expectLater(refund(1), invalid);
    await dao.restoreTransaction(original);
    await refund(300);
    final saved = (await db.select(db.transactions).get()).singleWhere(
      (r) => r.id == id,
    );
    expect(saved.metadataJson, link(original));
  });
}

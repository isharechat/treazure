// Standalone measurement entry point. Never imported by lib/main.dart.
import 'dart:convert';
import 'dart:ui';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/widgets.dart';
import 'package:treazure/app/treazure_controller.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/main.dart' as app;

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  binding.addTimingsCallback((frames) {
    for (var i = 0; i < frames.length; i += 16) {
      final samples = frames
          .skip(i)
          .take(16)
          .map(
            (t) => [
              t.timestampInMicroseconds(FramePhase.rasterFinishWallTime),
              t.buildDuration.inMicroseconds,
              t.rasterDuration.inMicroseconds,
              t.totalSpan.inMicroseconds,
            ],
          )
          .toList();
      final hz = PlatformDispatcher.instance.views.first.display.refreshRate;
      debugPrintSynchronously('TZQA $hz ${jsonEncode(samples)}');
    }
  });
  if (!const bool.fromEnvironment('ISOLATED_EMPTY_GUEST')) {
    app.main();
    return;
  }
  final c = await TreazureController.createDefault();
  await c.initialize(autoSync: false);
  if (!c.isGuest || c.books.isNotEmpty) {
    throw StateError('Use an empty, isolated simulator only');
  }
  final book = await c.createBook(
    name: '本地测试',
    defaultAccountName: '日用卡',
    initialBalanceMinorUnits: 5000000,
    autoSync: false,
  );
  final first = c.activeAccounts.first.id;
  final second = await c.createAccount(
    name: '零钱',
    currency: 'CNY',
    accountType: 'EWALLET',
    initialBalance: 100000,
  );
  final db = await c.dbManager.openBook(c.currentUserId, book);
  final now = DateTime.now();
  final anchor = DateTime(now.year, now.month, now.day, 12);
  final rows = List.generate(1000, (i) {
    final income = i % 7 == 5;
    final cats = c.topCategoriesForTxType(
      income ? CategoryTxType.income : CategoryTxType.expense,
    );
    final parent = cats[i % cats.length];
    final cat = c.subCategoriesOf(parent.id).firstOrNull ?? parent;
    final time = anchor
        .subtract(Duration(seconds: 25 * i))
        .millisecondsSinceEpoch;
    return TransactionsCompanion.insert(
      id: 'local-qa-$i',
      bookId: book,
      accountId: i.isEven ? first : second,
      categoryId: Value(cat.id),
      txType: income ? TxType.income : TxType.expense,
      amount: 4217 + i,
      occurredAtMs: time,
      tzOffsetMin: Value(now.timeZoneOffset.inMinutes),
      note: Value('离线测试 #$i'),
      createdAtMs: time,
      updatedAtMs: time,
    );
  });
  await db.batch((b) => b.insertAll(db.transactions, rows));
  await c.activeLedgerDao!.recalculateAllBalances();
  await c.reloadActiveBook();
  for (final amount in [201, 309]) {
    await c.createRefundTransaction(
      originalTxId: 'local-qa-0',
      amount: amount,
      occurredAtMs: anchor.millisecondsSinceEpoch + amount,
      note: '退差价',
    );
  }
  await c.setMonthlyBudget(book, 5000000);
  debugPrintSynchronously('TZ_SEEDED ${c.activeTransactions.length}');
  runApp(app.TreazureApp(controller: c));
}

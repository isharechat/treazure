import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:treazure/core/logging/structured_log.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('treazure_log_test');
  });

  tearDown(() async {
    if (await tmp.exists()) {
      await tmp.delete(recursive: true);
    }
  });

  SyncLogRecord record({String session = 's1'}) => SyncLogRecord(
    session: session,
    trigger: 'FOREGROUND',
    bookId: 'book-1',
    epoch: 3,
    role: 'EDITOR',
    cursorFrom: 1200,
    cursorTo: 1834,
    pushed: 12,
    accepted: 11,
    conflicts: 1,
    rejected: 0,
    pulled: 37,
    openConflicts: 1,
    durationMs: 842,
  );

  test('同步日志字段与 03 §8 口径一致', () {
    expect(record().toJson(), {
      'session': 's1',
      'trigger': 'FOREGROUND',
      'book_id': 'book-1',
      'epoch': 3,
      'role': 'EDITOR',
      'cursor_from': 1200,
      'cursor_to': 1834,
      'pushed': 12,
      'accepted': 11,
      'conflicts': 1,
      'rejected': 0,
      'pulled': 37,
      'open_conflicts': 1,
      'duration_ms': 842,
      'error': null,
    });
  });

  test('写入后可导出，缺陷日志同通道落盘', () async {
    final log = LocalStructuredLog(tmp);
    await log.appendSync(record());
    await log.appendSync(record(session: 's2'));
    await log.appendDefect(
      kind: 'FOREIGN_KEY_VIOLATION',
      detail: {'table': 'transactions'},
    );

    final exported = await log.export();
    expect(exported, contains('"session":"s1"'));
    expect(exported, contains('"session":"s2"'));
    expect(exported, contains('FOREIGN_KEY_VIOLATION'));
  });

  test('滚动保留 7 天：过期文件被清理', () async {
    var now = DateTime.utc(2026, 12, 13);
    final log = LocalStructuredLog(tmp, clock: () => now);

    await log.appendSync(record(session: 'old'));
    now = DateTime.utc(2026, 12, 22);
    await log.appendSync(record(session: 'new'));

    await log.prune();

    final exported = await log.export();
    expect(exported, isNot(contains('"session":"old"')));
    expect(exported, contains('"session":"new"'));
  });
}

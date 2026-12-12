import 'dart:convert';
import 'dart:io';

/// 一轮同步的结构化日志记录（字段口径见 docs/sync/03 §8）。
class SyncLogRecord {
  const SyncLogRecord({
    required this.session,
    required this.trigger,
    required this.bookId,
    required this.epoch,
    required this.role,
    required this.cursorFrom,
    required this.cursorTo,
    required this.pushed,
    required this.accepted,
    required this.conflicts,
    required this.rejected,
    required this.pulled,
    required this.openConflicts,
    required this.durationMs,
    this.error,
  });

  final String session;
  final String trigger;
  final String bookId;
  final int epoch;
  final String role;
  final int cursorFrom;
  final int cursorTo;
  final int pushed;
  final int accepted;
  final int conflicts;
  final int rejected;
  final int pulled;
  final int openConflicts;
  final int durationMs;
  final String? error;

  Map<String, Object?> toJson() => {
    'session': session,
    'trigger': trigger,
    'book_id': bookId,
    'epoch': epoch,
    'role': role,
    'cursor_from': cursorFrom,
    'cursor_to': cursorTo,
    'pushed': pushed,
    'accepted': accepted,
    'conflicts': conflicts,
    'rejected': rejected,
    'pulled': pulled,
    'open_conflicts': openConflicts,
    'duration_ms': durationMs,
    'error': error,
  };
}

/// 本地结构化日志：JSON Lines，按天分文件滚动保留 7 天，「高级诊断」可导出。
///
/// 个人使用、不上架：**不引入 Sentry 等外部 SaaS**，日志不外发。
/// 外键违例、迁移失败、`CROSS_BOOK_REFERENCE` 等客户端缺陷同样写这里。
class LocalStructuredLog {
  LocalStructuredLog(
    this.directory, {
    this.retentionDays = 7,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// 日志目录（由连接层解析后注入，本类不依赖 `path_provider`）。
  final Directory directory;

  /// 滚动保留天数。
  final int retentionDays;

  final DateTime Function() _clock;

  static const String _syncPrefix = 'sync_log';
  static const String _defectPrefix = 'client_defects';

  /// 追加一条同步日志。
  Future<void> appendSync(SyncLogRecord record) =>
      _append(_syncPrefix, record.toJson());

  /// 追加一条客户端缺陷记录（如外键违例、迁移失败）。
  Future<void> appendDefect({
    required String kind,
    required Map<String, Object?> detail,
  }) {
    return _append(_defectPrefix, {
      'at_ms': _clock().toUtc().millisecondsSinceEpoch,
      'kind': kind,
      'detail': detail,
    });
  }

  /// 导出全部日志内容（「高级诊断」入口）。
  Future<String> export() async {
    if (!await directory.exists()) return '';
    final buffer = StringBuffer();
    final files = await _logFiles();
    for (final file in files) {
      buffer.writeln('# ${file.uri.pathSegments.last}');
      await for (final line in file.openRead()
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
        if (line.isEmpty) continue;
        buffer.writeln(line);
      }
    }
    return buffer.toString();
  }

  /// 删除超过保留期的日志文件。
  Future<void> prune() async {
    if (!await directory.exists()) return;
    final cutoff = _clock().toUtc().subtract(Duration(days: retentionDays));
    for (final file in await _logFiles()) {
      final day = _dayOf(file.uri.pathSegments.last);
      if (day != null && day.isBefore(cutoff)) {
        await file.delete();
      }
    }
  }

  Future<List<File>> _logFiles() async {
    final files = <File>[];
    await for (final entity in directory.list()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (name.startsWith('$_syncPrefix.') ||
          name.startsWith('$_defectPrefix.')) {
        files.add(entity);
      }
    }
    files.sort((a, b) => a.path.compareTo(b.path));
    return files;
  }

  /// 文件名形如 `sync_log.2026-12-13.jsonl`。
  DateTime? _dayOf(String fileName) {
    final parts = fileName.split('.');
    if (parts.length < 3) return null;
    return DateTime.tryParse(parts[parts.length - 2])?.toUtc();
  }

  String _today() {
    final now = _clock().toUtc();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<void> _append(String prefix, Map<String, Object?> json) async {
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    final file = File('${directory.path}/$prefix.${_today()}.jsonl');
    await file.writeAsString(
      '${jsonEncode(json)}\n',
      mode: FileMode.append,
      flush: true,
    );
  }
}

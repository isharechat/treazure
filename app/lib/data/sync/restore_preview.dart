/// 还原预览：流式下载快照、SHA-256 校验、可选 AES-256-GCM 解密、写入独立预览库。
///
/// 预览库与主账本库完全隔离（`treazure_<userId>__b_<bookId>_preview.sqlite`），
/// 取消还原只需关闭并删除预览库、解除熔断，绝不碰主账本的未同步数据。
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:drift/native.dart';

import '../../domain/sync/sync_entity.dart';
import '../../domain/sync/sync_models.dart';
import '../local/app_database.dart';
import '../local/daos/sync_dao.dart';

/// 预览下载 / 解密 / 格式异常。
class RestorePreviewException implements Exception {
  const RestorePreviewException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => 'RestorePreviewException($code): $message';
}

/// 预览库写入与清理工具。
class RestorePreviewHelper {
  const RestorePreviewHelper._();

  static const int maxSupportedFormatVersion = 1;
  static const int _gcmNonceLength = 12;
  static const int _gcmMacLength = 16;

  /// 把下载的快照流校验、解密并写入 [previewFile]。
  static Future<({int epoch, int snapshotSeq, int formatVersion})>
  materializePreview({
    required SnapshotDownload download,
    required File previewFile,
    required String bookId,
    required String userId,
    required String deviceId,
    List<int>? encryptionKey,
    int maxFormatVersion = maxSupportedFormatVersion,
    int Function()? clock,
  }) async {
    if (download.formatVersion > maxFormatVersion) {
      throw RestorePreviewException(
        'UNSUPPORTED_FORMAT_VERSION',
        '快照格式版本（${download.formatVersion}）高于客户端支持上限（$maxFormatVersion），请升级 App',
      );
    }

    final builder = BytesBuilder(copy: false);
    await for (final chunk in download.bytes) {
      builder.add(chunk);
    }
    final rawBytes = builder.takeBytes();

    if (download.checksumSha256.isNotEmpty) {
      final hash = await Sha256().hash(rawBytes);
      final actualHex = _toHex(hash.bytes);
      if (actualHex != download.checksumSha256.toLowerCase()) {
        throw const RestorePreviewException(
          'CHECKSUM_MISMATCH',
          '快照文件 SHA-256 校验失败',
        );
      }
    }

    final plainBytes = encryptionKey != null
        ? await _decryptAesGcm(rawBytes, encryptionKey)
        : rawBytes;

    final decoded = jsonDecode(utf8.decode(plainBytes));
    if (decoded is! Map) {
      throw const RestorePreviewException('INVALID_SNAPSHOT', '快照文件不是有效 JSON 对象');
    }
    final doc = decoded.map((k, v) => MapEntry('$k', v));
    final docFormat = (doc['format_version'] as num?)?.toInt() ?? download.formatVersion;
    if (docFormat > maxFormatVersion) {
      throw RestorePreviewException(
        'UNSUPPORTED_FORMAT_VERSION',
        '快照内容格式版本（$docFormat）高于支持上限（$maxFormatVersion），请升级 App',
      );
    }

    final tablesRaw = doc['tables'];
    if (tablesRaw is! Map) {
      throw const RestorePreviewException('INVALID_SNAPSHOT', '快照缺少 tables 字段');
    }
    final tables = <SyncEntity, List<Map<String, Object?>>>{};
    for (final entity in SyncEntity.topological) {
      final list = tablesRaw[entity.wireName];
      tables[entity] = list is List
          ? [
              for (final item in list)
                if (item is Map) item.map((k, v) => MapEntry('$k', v)),
            ]
          : const <Map<String, Object?>>[];
    }

    final epoch = (doc['epoch'] as num?)?.toInt() ?? 1;
    final snapshotSeq = (doc['snapshot_seq'] as num?)?.toInt() ?? 0;

    await deletePreviewFiles(previewFile);
    if (!await previewFile.parent.exists()) {
      await previewFile.parent.create(recursive: true);
    }

    final previewDb = AppDatabase(NativeDatabase(previewFile));
    try {
      await SyncDao(previewDb, clock: clock).writeRestorePreview(
        bookId: bookId,
        userId: userId,
        deviceId: deviceId,
        epoch: epoch,
        snapshotSeq: snapshotSeq,
        tables: tables,
      );
    } finally {
      await previewDb.close();
    }

    return (
      epoch: epoch,
      snapshotSeq: snapshotSeq,
      formatVersion: docFormat,
    );
  }

  /// 删除预览库文件及 WAL/SHM 伴生文件（幂等）。
  static Future<void> deletePreviewFiles(File previewFile) async {
    for (final path in [
      previewFile.path,
      '${previewFile.path}-wal',
      '${previewFile.path}-shm',
    ]) {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  static Future<List<int>> _decryptAesGcm(
    Uint8List rawBytes,
    List<int> keyBytes,
  ) async {
    if (rawBytes.length <= _gcmNonceLength + _gcmMacLength) {
      throw const RestorePreviewException('INVALID_SNAPSHOT', '加密快照长度不合法');
    }
    final nonce = rawBytes.sublist(0, _gcmNonceLength);
    final macOffset = rawBytes.length - _gcmMacLength;
    final cipherText = rawBytes.sublist(_gcmNonceLength, macOffset);
    final mac = Mac(rawBytes.sublist(macOffset));

    final algorithm = AesGcm.with256bits();
    try {
      return await algorithm.decrypt(
        SecretBox(cipherText, nonce: nonce, mac: mac),
        secretKey: SecretKey(keyBytes),
      );
    } on SecretBoxAuthenticationError {
      throw const RestorePreviewException('DECRYPT_FAILED', '快照解密校验失败');
    }
  }

  static String _toHex(List<int> bytes) {
    final buffer = StringBuffer();
    for (final byte in bytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }
}

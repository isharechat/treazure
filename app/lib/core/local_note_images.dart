import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../domain/seed/seed_ids.dart';

/// Private sidecar storage — never write file identifiers to transaction metadata,
/// SQLite, sync payloads, backups, or the source photo library.
class LocalNoteImages {
  LocalNoteImages({Future<Directory?> Function()? root})
    : _root = root ?? _platformRoot;
  static final instance = LocalNoteImages();
  static const maxImages = 6;
  static const maxImageBytes = 8 * 1024 * 1024;
  static const maxPixels = 4096 * 4096;
  final Future<Directory?> Function() _root;
  static const _channel = MethodChannel('treazure/local-note-images');
  static Future<Directory?> _platformRoot() async {
    if (!Platform.isAndroid && !Platform.isIOS) return null;
    final value = await _channel.invokeMethod<String>('privateRoot');
    return value == null ? null : Directory(value);
  }

  static String _encode(String value) =>
      base64Url.encode(utf8.encode(value)).replaceAll('=', '');
  Future<Directory?> _record(String user, String book, String tx) async {
    final root = await _root();
    if (root == null || user.isEmpty || book.isEmpty || tx.isEmpty) return null;
    return Directory(
      p.join(root.path, _encode(user), _encode(book), _encode(tx)),
    );
  }

  /// Delete only paths returned by the picker and inside this app's private cache.
  /// Never delete a media-library original, a committed attachment, or follow a
  /// symlink to a different directory, even if a platform/plugin returns it.
  static Future<void> discardPickerCopies(
    Iterable<File> candidates, {
    Future<Directory> Function()? cacheRoot,
  }) async {
    final files = candidates.toList(growable: false);
    if (files.isEmpty) return;
    try {
      final root = await (cacheRoot ?? getTemporaryDirectory)();
      final canonicalRoot = await root.resolveSymbolicLinks();
      for (final file in files) {
        try {
          if (!p.isWithin(p.normalize(root.path), p.normalize(file.path)) ||
              await FileSystemEntity.type(file.path, followLinks: false) !=
                  FileSystemEntityType.file) {
            continue;
          }
          final resolved = await file.resolveSymbolicLinks();
          if (p.isWithin(canonicalRoot, resolved)) {
            await File(resolved).delete();
          }
        } on FileSystemException {
          /* cache eviction is best effort */
        }
      }
    } on MissingPluginException {
      /* nonmobile host */
    } on PlatformException {
      /* private cache unavailable */
    } on FileSystemException {
      /* private cache unavailable */
    }
  }

  /// The only irreversible cleanup: the user explicitly removed a local
  /// read-only copy. A soft-deleted row, or leaving membership, is not a purge.
  Future<void> purgeBook(String user, String book) async {
    final root = await _root();
    if (root == null || user.isEmpty || book.isEmpty) return;
    final dir = Directory(p.join(root.path, _encode(user), _encode(book)));
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Future<List<File>> list(String user, String book, String tx) async {
    final dir = await _record(user, book, tx);
    if (dir == null) return [];
    final manifest = File(p.join(dir.path, 'images.json'));
    if (!await manifest.exists()) return [];
    final decoded = jsonDecode(await manifest.readAsString());
    if (decoded is! List || decoded.length > maxImages) {
      throw const FormatException('图片索引无效');
    }
    final files = <File>[];
    for (final name in decoded) {
      if (name is! String ||
          !RegExp(r'^[0-9a-f-]{36}\.photo$').hasMatch(name)) {
        throw const FormatException('图片索引无效');
      }
      final f = File(p.join(dir.path, name));
      if (await f.exists()) files.add(f);
    }
    return files;
  }

  static Future<void> validate(File file) async {
    final len = await file.length();
    if (len == 0 || len > maxImageBytes) {
      throw const FormatException('每张图片须小于 8 MB');
    }
    final b = await ui.ImmutableBuffer.fromFilePath(file.path);
    try {
      final desc = await ui.ImageDescriptor.encoded(b);
      try {
        if (desc.width * desc.height > maxPixels) {
          throw const FormatException('图片过大，请先缩小图片');
        }
      } finally {
        desc.dispose();
      }
    } finally {
      b.dispose();
    }
  }

  /// Prepare immutable local copies before touching the ledger. Atomic manifest
  /// replacement makes edits/duplicate-as-new independent. Removes only files
  /// created by this attempted operation when the ledger rejects the save.
  Future<T> save<T>({
    required String user,
    required String book,
    required String tx,
    required List<File> photos,
    required Future<T> Function() writeBill,
  }) async {
    if (photos.length > maxImages) throw const FormatException('最多添加 6 张图片');
    final dir = await _record(user, book, tx);
    if (dir == null) throw const FormatException('此设备不支持本地图片');
    final previous = await list(user, book, tx);
    await dir.create(recursive: true);
    final newCopies = <File>[], retained = <File>[];
    final marker = File(p.join(dir.path, 'images.json'));
    final tmp = File(p.join(dir.path, '${newUuidV7()}.tmp'));
    Future<void> publish(List<File> fs) async {
      await tmp.writeAsString(
        jsonEncode(fs.map((f) => p.basename(f.path)).toList()),
        flush: true,
      );
      await tmp.rename(marker.path);
    }

    var published = false;
    try {
      for (final source in photos) {
        if (previous.any((f) => f.path == source.path)) {
          retained.add(source);
          continue;
        }
        await validate(source);
        final target = File(p.join(dir.path, '${newUuidV7()}.photo'));
        newCopies.add(target);
        await source.copy(target.path);
        retained.add(target);
      }
      await publish(retained);
      published = true;
      final result = await writeBill();
      for (final f in previous.where(
        (f) => !retained.any((r) => r.path == f.path),
      )) {
        try {
          await f.delete();
        } on FileSystemException {
          /* obsolete sidecar; never alter the committed bill */
        }
      }
      return result;
    } catch (_) {
      if (published) await publish(previous);
      for (final f in newCopies) {
        if (await f.exists()) await f.delete();
      }
      rethrow;
    } finally {
      if (await tmp.exists()) await tmp.delete();
    }
  }
}

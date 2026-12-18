import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:treazure/core/local_note_images.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late LocalNoteImages store;
  late File pixel;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('treazure-private-note-test');
    store = LocalNoteImages(root: () async => Directory('${dir.path}/store'));
    pixel = File('${dir.path}/synthetic.png');
    await pixel.writeAsBytes(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a1XkAAAAASUVORK5CYII=',
      ),
    );
  });
  tearDown(() async => dir.delete(recursive: true));
  test('isolated local receipt collection; atomic replacement, rollback, independent duplication; never mutates sources', () async {
    Future<List<File>> original() =>
        store.list('test-user/../x', 'test-book', 'original');
    Future<void> save(List<File> files, {bool fail = false}) => store.save(
      user: 'test-user/../x',
      book: 'test-book',
      tx: 'original',
      photos: files,
      writeBill: () async {
        if (fail) throw StateError('ledger rejected');
      },
    );
    await save([pixel, pixel]);
    final two = await original();
    expect(two, hasLength(2));
    expect(two[0].path, isNot(two[1].path));
    expect(await pixel.exists(), true);
    expect(await store.list('other', 'test-book', 'original'), isEmpty);
    expect(await store.list('test-user/../x', 'other', 'original'), isEmpty);
    final oldPaths = two.map((x) => x.path).toList();
    await expectLater(save([two.first, pixel], fail: true), throwsStateError);
    expect((await original()).map((f) => f.path), oldPaths);
    await store.save(
      user: 'test-user/../x',
      book: 'test-book',
      tx: 'duplicate',
      photos: two,
      writeBill: () async {},
    );
    final copied = await store.list('test-user/../x', 'test-book', 'duplicate');
    expect(
      copied.map((f) => f.path).toSet().intersection(oldPaths.toSet()),
      isEmpty,
    );
    await save([two.last]);
    expect(await two.first.exists(), false);
    expect(await copied.first.exists(), true);
    await save([]);
    expect(await original(), isEmpty);
    expect(await pixel.exists(), true);
    expect(await copied.last.exists(), true);
  });
  test(
    'picker cleanup cannot remove originals, committed photos or linked files',
    () async {
      final cache = await Directory('${dir.path}/cache').create();
      final owned = await pixel.copy('${cache.path}/picked.png');
      final link = await Link('${cache.path}/linked').create(pixel.path);
      await LocalNoteImages.discardPickerCopies([
        owned,
        pixel,
        File(link.path),
      ], cacheRoot: () async => cache);
      expect(await owned.exists(), false);
      expect(await pixel.exists(), true);
      expect(await link.exists(), true);
    },
  );
  test(
    'accounting write cannot run after invalid or excessive file selection',
    () async {
      var writes = 0;
      final invalid = File('${dir.path}/bad');
      await invalid.writeAsString('not an image');
      Future<void> save(List<File> fs) => store.save(
        user: 'u',
        book: 'b',
        tx: 't',
        photos: fs,
        writeBill: () async {
          writes++;
        },
      );
      await expectLater(save([invalid]), throwsA(anything));
      await expectLater(save(List.filled(7, pixel)), throwsFormatException);
      expect(writes, 0);
      expect(await store.list('u', 'b', 't'), isEmpty);
    },
  );
}

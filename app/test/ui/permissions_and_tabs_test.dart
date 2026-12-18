import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:treazure/core/local_note_images.dart';
import 'package:treazure/ui/pages/accounts_page.dart';
import 'package:treazure/ui/pages/ledger_home_page.dart';
import 'package:treazure/ui/pages/main_shell_page.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';
import 'package:treazure/ui/widgets/note_image_sheet.dart';

import 'visual_capture_helper.dart';

class _DeniedPicker extends Fake implements ImagePicker {
  ImageSource? lastSingleSource;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #pickImage) {
      lastSingleSource = invocation.namedArguments[#source] as ImageSource;
      if (lastSingleSource == ImageSource.gallery) {
        return Future<XFile?>.value();
      }
      throw PlatformException(code: 'camera_access_denied');
    }
    if (invocation.memberName == #pickMultiImage) {
      throw PlatformException(code: 'photo_access_denied');
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  testWidgets('相机和相册拒绝后保留输入，允许只提交文字，不添加空附件', (tester) async {
    NoteImageChoice? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTreazureMaterialTheme(TreazureTheme.light),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () async {
                result = await showModalBottomSheet<NoteImageChoice>(
                  context: ctx,
                  isScrollControlled: true,
                  builder: (_) => NoteImageSheet(
                    initialNote: '原文',
                    initialImages: const [],
                    picker: _DeniedPicker(),
                  ),
                );
              },
              child: const Text('备注'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('备注'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('note_editor_text')), '离线草稿');
    Future<void> tap(String key) async {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
    }

    await tap('note_add_image');
    await tap('note_choose_camera');
    expect(find.textContaining('无法使用相机'), findsOneWidget);
    expect(find.text('离线草稿'), findsOneWidget);
    await tap('note_add_image');
    await tap('note_choose_gallery');
    expect(find.textContaining('无法访问相册'), findsOneWidget);
    expect(result, isNull);
    await tap('note_done');
    expect(result!.note, '离线草稿');
    expect(result!.files, isEmpty);
    expect(result!.pickedCopies, isEmpty);
  });

  testWidgets('只剩一个附件位时使用相册单选，取消保留已有附件', (tester) async {
    final picker = _DeniedPicker();
    final images = List.generate(
      LocalNoteImages.maxImages - 1,
      (i) => File('unavailable-image-$i.png'),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTreazureMaterialTheme(TreazureTheme.light),
        home: Scaffold(
          body: NoteImageSheet(
            initialNote: '原文',
            initialImages: images,
            picker: picker,
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('note_add_image')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('note_choose_gallery')));
    await tester.pumpAndSettle();
    expect(picker.lastSingleSource, ImageSource.gallery);
    expect(find.byType(Image), findsNWidgets(images.length));
    expect(find.text('原文'), findsOneWidget);
    expect(find.byKey(const Key('note_add_image')), findsOneWidget);
    expect(find.textContaining('无法访问相册'), findsNothing);
  });

  testWidgets('账单资产连续往返，只呈现当前页，保留页面实例且无持续水波动画', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final env = (await tester.runAsync(buildVisualCaptureController))!;
    final c = env.controller;
    addTearDown(
      () => tester.runAsync(() async {
        c.dispose();
        await env.manager.closeAll();
        await env.dir.delete(recursive: true);
      }),
    );
    await tester.runAsync(() => c.createBook(name: '隔离测试', autoSync: false));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTreazureMaterialTheme(TreazureTheme.light),
        home: MainShellPage(controller: c),
      ),
    );
    await tester.pumpAndSettle();
    final ledgerState = tester.state(find.byType(LedgerHomePage));
    for (var i = 0; i < 7; i++) {
      await tester.tap(find.byKey(const Key('nav_tab_3')));
      await tester.pump();
      expect(find.byType(AccountsPage), findsOneWidget);
      expect(find.byType(LedgerHomePage), findsNothing);
      await tester.tap(find.byKey(const Key('nav_tab_0')));
      await tester.pump();
      expect(tester.state(find.byType(LedgerHomePage)), same(ledgerState));
      expect(find.byType(AccountsPage), findsNothing);
    }
    expect(
      await tester.pumpAndSettle(const Duration(milliseconds: 16)),
      lessThan(5),
    );
    final assets = find.descendant(
      of: find.byKey(const Key('nav_tab_3')),
      matching: find.byType(GestureDetector),
    );
    Focus.of(tester.element(assets)).requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(AccountsPage), findsOneWidget);
    expect(find.byType(LedgerHomePage), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

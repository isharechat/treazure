import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:treazure/app/treazure_controller.dart';
import 'package:treazure/core/logging/structured_log.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/connection/connection_manager.dart';
import 'package:treazure/data/local/registry_database.dart';
import 'package:treazure/data/local/session_storage.dart';
import 'package:treazure/data/sync/sync_engine.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/sync/auth_models.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/domain/sync/sync_models.dart';
import 'package:treazure/ui/pages/ledger_home_page.dart';
import 'package:treazure/ui/pages/main_shell_page.dart';
import 'package:treazure/ui/pages/transaction_detail_page.dart';
import 'package:treazure/ui/pages/transaction_editor_page.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';
import 'package:treazure/ui/widgets/money_widgets.dart';

class _SheetNoopSyncApi implements SyncApi {
  @override
  Future<SnapshotDownload> downloadSnapshot({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) => throw UnimplementedError();

  @override
  Future<ServerSyncState> fetchState(String bookId) =>
      throw UnimplementedError();

  @override
  Future<List<RemoteBook>> listBooks() async => const [];

  @override
  Future<List<ServerConflict>> listConflicts({
    required String bookId,
    required int epoch,
    String? status,
    int? changedSinceMs,
  }) async => const [];

  @override
  Future<BookEventPage> listEvents({
    required String bookId,
    required int afterId,
    int limit = 100,
  }) async => const BookEventPage(events: [], nextId: 0, hasMore: false);

  @override
  Future<List<RemoteSnapshot>> listSnapshots({
    required String bookId,
    required int epoch,
  }) async => const [];

  @override
  Future<PullPage> pull({
    required String bookId,
    required int epoch,
    required int cursor,
    int limit = 500,
  }) => throw UnimplementedError();

  @override
  Future<PushResponse> push({
    required String bookId,
    required int epoch,
    required String frozenPayloadJson,
  }) => throw UnimplementedError();

  @override
  Future<BookRegistrationResult> registerBook({
    required String bookId,
    required String name,
    required String currency,
    String? icon,
    int? sortOrder,
    int? createdAtMs,
    int? updatedAtMs,
  }) => throw UnimplementedError();

  @override
  Future<ResolveConflictResult> resolveConflict({
    required String bookId,
    required int epoch,
    required ResolveConflictRequest request,
  }) => throw UnimplementedError();

  @override
  Future<RestoreResult> restore({
    required String bookId,
    required String restoreRequestId,
    required String snapshotId,
    required int expectedEpoch,
  }) => throw UnimplementedError();

  @override
  Future<RestoreImpact> restoreImpact({
    required String bookId,
    required int epoch,
    required String snapshotId,
  }) => throw UnimplementedError();

  @override
  Future<SnapshotPage> snapshot({
    required String bookId,
    required int epoch,
    String? cursor,
    int limit = 1000,
  }) => throw UnimplementedError();
}

class _SheetNoopAuthApi implements AuthBookApi {
  @override
  Future<AcceptInviteResult> acceptInvite(String code) =>
      throw UnimplementedError();

  @override
  Future<void> acceptTransfer({
    required String bookId,
    required String requestId,
  }) async {}

  @override
  Future<void> cancelTransfer({
    required String bookId,
    required String requestId,
  }) async {}

  @override
  Future<BookInviteInfo> createInvite(String bookId) =>
      throw UnimplementedError();

  @override
  Future<RemoteSnapshot> createSnapshot({
    required String bookId,
    required int epoch,
  }) => throw UnimplementedError();

  @override
  Future<TransferRequestInfo> createTransfer({
    required String bookId,
    required String toUserId,
  }) => throw UnimplementedError();

  @override
  Future<void> declineTransfer({
    required String bookId,
    required String requestId,
  }) async {}

  @override
  Future<void> deleteBook(String bookId) async {}

  @override
  Future<void> leaveBook(String bookId) async {}

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<void> logout(String? refreshToken) async {}

  @override
  Future<AuthSession> register({
    required String username,
    required String password,
    required String displayName,
  }) => throw UnimplementedError();

  @override
  Future<void> removeMember({
    required String bookId,
    required String targetUserId,
  }) async {}

  @override
  Future<void> revokeInvite({
    required String bookId,
    required String inviteId,
  }) async {}

  @override
  Future<RemoteSnapshot> uploadSnapshot({
    required String bookId,
    required int epoch,
    required List<int> bytes,
    required String checksumSha256,
  }) => throw UnimplementedError();
}

class _SheetMemDbManager extends LocalDatabaseManager {
  final Map<String, AppDatabase> _books = {};
  final Map<String, RegistryDatabase> _regs = {};

  @override
  Future<AppDatabase> openBook(
    String userId,
    String bookId, {
    bool readOnly = false,
  }) async {
    return _books.putIfAbsent(
      '$userId/$bookId',
      () => AppDatabase(NativeDatabase.memory()),
    );
  }

  @override
  Future<RegistryDatabase> openRegistry(String userId) async {
    return _regs.putIfAbsent(
      userId,
      () => RegistryDatabase(NativeDatabase.memory()),
    );
  }

  @override
  Future<void> closeBook(String userId, String bookId) async {
    final db = _books.remove('$userId/$bookId');
    await db?.close();
  }

  @override
  Future<void> closeAll() async {
    for (final db in _books.values) {
      await db.close();
    }
    _books.clear();
    for (final reg in _regs.values) {
      await reg.close();
    }
    _regs.clear();
  }
}

Future<
  ({TreazureController controller, _SheetMemDbManager manager, Directory dir})
>
_buildEnv() async {
  final dir = Directory.systemTemp.createTempSync('treazure_record_sheet_');
  final storage = InMemorySessionStorage();
  await storage.save(const SessionSnapshot(deviceId: 'dev-record-sheet'));
  final tokenStore = PersistentSyncTokenStore(storage);
  final manager = _SheetMemDbManager();
  final log = LocalStructuredLog(Directory('${dir.path}/logs'));
  final syncApi = _SheetNoopSyncApi();
  final engine = SyncEngine(
    api: syncApi,
    databases: LocalDatabaseProvider(manager),
    openRegistry: manager.openRegistry,
    log: log,
    deviceId: 'dev-record-sheet',
  );
  final controller = TreazureController(
    sessionStorage: storage,
    tokenStore: tokenStore,
    dbManager: manager,
    syncApi: syncApi,
    authBookApi: _SheetNoopAuthApi(),
    syncEngine: engine,
    log: log,
    bookFileProvider: (u, b) async => File('${dir.path}/$u-$b.sqlite'),
    previewFileProvider: (u, b) async =>
        File('${dir.path}/$u-$b-preview.sqlite'),
  );
  await controller.initialize(autoSync: false);
  await controller.createBook(
    name: '抽屉测试账本',
    currency: 'CNY',
    defaultAccountName: '招行储蓄卡',
    initialBalanceMinorUnits: 100000,
    autoSync: false,
  );
  await controller.createAccount(
    name: '支付宝',
    accountType: 'EWALLET',
    currency: 'CNY',
    initialBalance: 50000,
  );
  return (controller: controller, manager: manager, dir: dir);
}

Widget _wrapApp(Widget child) => MaterialApp(
  theme: buildTreazureMaterialTheme(TreazureTheme.light),
  home: child,
);

void main() {
  testWidgets(
    'notes use a bottom drawer; picker dismiss preserves the unsaved note and Done does not save a bill',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final env = await tester.runAsync(() => _buildEnv());
      if (env == null) fail('env init failed');
      addTearDown(() async {
        await tester.runAsync(() async {
          env.controller.dispose();
          await env.manager.closeAll();
        });
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });
      Future<void> transition() async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
      }

      await tester.pumpWidget(
        _wrapApp(MainShellPage(controller: env.controller)),
      );
      await transition();
      await tester.tap(find.byKey(const Key('nav_record_button')));
      await transition();
      await tester.tap(find.byKey(const Key('tx_note_receipt_button')));
      await transition();
      final box = find.byKey(const Key('note_editor_text'));
      expect(box, findsOneWidget);
      await tester.enterText(box, 'fixture editable note');
      tester.testTextInput.hide();
      await transition();
      await tester.tap(find.byKey(const Key('note_add_image')));
      await transition();
      expect(find.byKey(const Key('note_choose_gallery')), findsOneWidget);
      expect(find.byKey(const Key('note_choose_camera')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await transition();
      expect(
        tester.widget<TextField>(box).controller!.text,
        'fixture editable note',
      );
      await tester.tap(find.byKey(const Key('note_done')));
      await transition();
      final inline = find.byKey(const Key('tx_note_field'));
      expect(
        tester.widget<TextField>(inline).controller!.text,
        'fixture editable note',
      );
      expect(env.controller.activeTransactions, isEmpty);
      await tester.tap(find.byKey(const Key('tx_note_receipt_button')));
      await transition();
      await tester.enterText(box, 'discard me');
      tester.testTextInput.hide();
      await tester.binding.handlePopRoute();
      await transition();
      expect(
        tester.widget<TextField>(inline).controller!.text,
        'fixture editable note',
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    '1. 底栏入口打开底部抽屉并保留明细背景、等宽五列分类同尺寸逐列对齐展开二级气泡、底部三项与备注金额同行、切换支出/收入/转账共用键盘、关闭不落库',
    (tester) async {
      tester.view.physicalSize = const Size(390, 869);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final env = await tester.runAsync(() => _buildEnv());
      if (env == null) fail('env init failed');
      addTearDown(() async {
        await tester.runAsync(() async {
          env.controller.dispose();
          await env.manager.closeAll();
        });
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });

      await tester.pumpWidget(
        _wrapApp(MainShellPage(controller: env.controller)),
      );
      await tester.pump(const Duration(milliseconds: 250));

      final cmbAcc = env.controller.activeAccounts.firstWhere(
        (a) => a.name == '招行储蓄卡',
      );
      final alipayAcc = env.controller.activeAccounts.firstWhere(
        (a) => a.name == '支付宝',
      );

      // 从明细真实底栏按钮打开「记一笔」抽屉
      await tester.tap(find.byKey(const Key('nav_record_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 280));

      expect(find.byType(TransactionEditorPage), findsOneWidget);
      expect(find.byKey(const Key('tx_editor_sheet')), findsOneWidget);
      expect(find.byType(LedgerHomePage), findsOneWidget);

      final sheetElement = tester.element(
        find.byKey(const Key('tx_editor_sheet')),
      );
      final keypadElement = tester.element(
        find.byKey(const Key('tx_amount_keypad')),
      );

      final sheetRect = tester.getRect(
        find.byKey(const Key('tx_editor_sheet')),
      );
      expect(sheetRect.top, greaterThan(40));
      expect(sheetRect.bottom, closeTo(869, 1.0));

      // 验证支出态等宽 5 列一级分类（无「更多/收起」按钮）
      final expenseBodyFinder = find.byKey(
        const ValueKey('editor_body_${TxType.expense}'),
      );
      expect(expenseBodyFinder, findsOneWidget);
      expect(
        find.descendant(
          of: expenseBodyFinder,
          matching: find.byKey(const Key('tx_category_grid')),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('tx_category_more_button')), findsNothing);
      expect(find.text('更多'), findsNothing);
      expect(find.text('收起'), findsNothing);

      final expenseParents = env.controller.topCategoriesForTxType(
        CategoryTxType.expense,
      );
      expect(expenseParents.length, greaterThanOrEqualTo(6));
      final firstRowRects = [
        for (var i = 0; i < 5; i++)
          tester.getRect(
            find.byKey(Key('tx_parent_cat_${expenseParents[i].id}')),
          ),
      ];
      final colWidth = firstRowRects.first.width;
      for (var i = 0; i < 5; i++) {
        expect(firstRowRects[i].width, closeTo(colWidth, 0.5));
        expect(
          firstRowRects[i].center.dy,
          closeTo(firstRowRects.first.center.dy, 1.0),
        );
        if (i > 0) {
          expect(firstRowRects[i].left, greaterThan(firstRowRects[i - 1].left));
        }
      }

      // 校验第一行点击带二级分类的一级分类 -> 仅展开该行下方的气泡，二级与一级同尺寸逐列对齐，指针指向当前一级列
      final firstRowTargetIndex = expenseParents
          .take(5)
          .toList()
          .indexWhere(
            (p) =>
                p.id != expenseParents.first.id &&
                env.controller.subCategoriesOf(p.id).isNotEmpty,
          );
      expect(firstRowTargetIndex, greaterThan(0));
      final targetParent = expenseParents[firstRowTargetIndex];
      final targetSubs = env.controller.subCategoriesOf(targetParent.id);

      await tester.tap(find.byKey(Key('tx_parent_cat_${targetParent.id}')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));

      final bubbleFinder = find.byKey(const Key('tx_sub_category_panel'));
      final pointerFinder = find.byKey(const Key('tx_sub_category_pointer'));
      expect(bubbleFinder, findsOneWidget);
      expect(pointerFinder, findsOneWidget);
      expect(
        find.byKey(Key('tx_sub_cat_${targetSubs.first.id}')),
        findsOneWidget,
      );

      // 气泡位于第 0 行与第 1 行之间（仅展开对应一行）
      final row0Rect = tester.getRect(
        find.byKey(const Key('tx_category_row_0')),
      );
      final row1Rect = tester.getRect(
        find.byKey(const Key('tx_category_row_1')),
      );
      final bubbleRect = tester.getRect(bubbleFinder);
      expect(bubbleRect.top, greaterThanOrEqualTo(row0Rect.bottom - 1.0));
      expect(bubbleRect.bottom, lessThanOrEqualTo(row1Rect.top + 1.0));

      // 指针水平中心对准当前选中的一级图标中心
      final targetParentIconRect = tester.getRect(
        find.byKey(Key('tx_parent_cat_icon_${targetParent.id}')),
      );
      final pointerRect = tester.getRect(pointerFinder);
      expect(
        pointerRect.center.dx,
        closeTo(targetParentIconRect.center.dx, 2.0),
      );

      // 一级与二级图标同尺寸（40×40）且逐列中心对齐
      final subCompareCount = targetSubs.length < 5 ? targetSubs.length : 5;
      for (var col = 0; col < subCompareCount; col++) {
        final parentIconRect = tester.getRect(
          find.byKey(Key('tx_parent_cat_icon_${expenseParents[col].id}')),
        );
        final subIconRect = tester.getRect(
          find.byKey(Key('tx_sub_cat_icon_${targetSubs[col].id}')),
        );
        expect(subIconRect.width, closeTo(parentIconRect.width, 0.5));
        expect(subIconRect.height, closeTo(parentIconRect.height, 0.5));
        expect(subIconRect.center.dx, closeTo(parentIconRect.center.dx, 1.5));
      }

      // 切到另一个带二级分类的一级分类 -> 子图标立即切换且指针移动到对应列
      final firstParent = expenseParents.first;
      final firstParentSubs = env.controller.subCategoriesOf(firstParent.id);
      if (firstParentSubs.isNotEmpty) {
        await tester.tap(find.byKey(Key('tx_parent_cat_${firstParent.id}')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));
        expect(
          find.byKey(Key('tx_sub_cat_${firstParentSubs.first.id}')),
          findsOneWidget,
        );
        expect(
          find.byKey(Key('tx_sub_cat_${targetSubs.first.id}')),
          findsNothing,
        );
        final firstParentIconRect = tester.getRect(
          find.byKey(Key('tx_parent_cat_icon_${firstParent.id}')),
        );
        expect(
          tester.getRect(pointerFinder).center.dx,
          closeTo(firstParentIconRect.center.dx, 2.0),
        );
        // 再次点击当前一级分类可折叠二级气泡
        await tester.tap(find.byKey(Key('tx_parent_cat_${firstParent.id}')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));
        expect(bubbleFinder, findsNothing);
      } else {
        await tester.tap(find.byKey(Key('tx_parent_cat_${targetParent.id}')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 220));
        expect(bubbleFinder, findsNothing);
      }

      // 校验底部固定三项统一规格：约 108×36、13px 间距、14px 居中文字无箭头胶囊（无小票/标签/定位胶囊）
      final selectorRowFinder = find.byKey(const Key('tx_bottom_selector_row'));
      expect(selectorRowFinder, findsOneWidget);
      final expAccPillRect = tester.getRect(
        find.byKey(const Key('tx_selector_account')),
      );
      final expBookPillRect = tester.getRect(
        find.byKey(const Key('tx_selector_book')),
      );
      final expTimePillRect = tester.getRect(
        find.byKey(const Key('tx_selector_time')),
      );
      expect(expAccPillRect.width, closeTo(108, 0.5));
      expect(expAccPillRect.height, closeTo(36, 0.5));
      expect(expBookPillRect.width, closeTo(108, 0.5));
      expect(expBookPillRect.height, closeTo(36, 0.5));
      expect(expTimePillRect.width, closeTo(108, 0.5));
      expect(expTimePillRect.height, closeTo(36, 0.5));
      expect(expBookPillRect.left - expAccPillRect.right, closeTo(13, 0.5));
      expect(expTimePillRect.left - expBookPillRect.right, closeTo(13, 0.5));
      final accPillText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('tx_selector_account')),
          matching: find.byType(Text),
        ),
      );
      expect(accPillText.style?.fontSize, 14);
      expect(accPillText.textAlign, TextAlign.center);
      expect(
        find.descendant(of: selectorRowFinder, matching: find.byType(Icon)),
        findsNothing,
      );
      expect(find.text('AI标签'), findsNothing);
      expect(find.text('定位'), findsNothing);

      final noteAmountRowFinder = find.byKey(const Key('tx_note_amount_row'));
      expect(noteAmountRowFinder, findsOneWidget);
      expect(
        find.descendant(
          of: noteAmountRowFinder,
          matching: find.byKey(const Key('tx_note_receipt_button')),
        ),
        findsOneWidget,
      );
      final noteRect = tester.getRect(find.byKey(const Key('tx_note_field')));
      final amountBoxRect = tester.getRect(
        find.byKey(const Key('tx_amount_box')),
      );
      expect(noteRect.right, lessThanOrEqualTo(amountBoxRect.left));
      expect(
        (noteRect.center.dy - amountBoxRect.center.dy).abs(),
        lessThan(8.0),
      );

      // 使用共享数字键盘输入金额（验证切换收支/转账时输入连续且关闭不落库）
      for (final k in ['4', '5']) {
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('tx_amount_keypad')),
            matching: find.text(k),
          ),
        );
        await tester.pump();
      }
      expect(
        tester.widget<Text>(find.byKey(const Key('tx_amount_display'))).data,
        '45',
      );

      // 切换 支出 -> 收入，等待 TreazureDirectionalSwitcher 过渡完成后验证真实可见收入态
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('tx_editor_sheet')),
          matching: find.text('收入'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));

      expect(expenseBodyFinder, findsNothing);
      final incomeBodyFinder = find.byKey(
        const ValueKey('editor_body_${TxType.income}'),
      );
      expect(incomeBodyFinder, findsOneWidget);
      expect(
        tester.element(find.byKey(const Key('tx_editor_sheet'))),
        same(sheetElement),
      );
      expect(
        tester.element(find.byKey(const Key('tx_amount_keypad'))),
        same(keypadElement),
      );

      // 验证收入态真实可见五列网格、等宽尺寸、无更多/收起，以及真实收入分类/二级气泡对齐
      final incomeGridFinder = find.descendant(
        of: incomeBodyFinder,
        matching: find.byKey(const Key('tx_category_grid')),
      );
      expect(incomeGridFinder, findsOneWidget);
      expect(find.byKey(const Key('tx_category_grid')), findsOneWidget);
      expect(find.byKey(const Key('tx_category_more_button')), findsNothing);

      final incomeParents = env.controller.topCategoriesForTxType(
        CategoryTxType.income,
      );
      expect(incomeParents.length, greaterThanOrEqualTo(2));
      for (final cat in incomeParents) {
        final tileFinder = find.descendant(
          of: incomeGridFinder,
          matching: find.byKey(Key('tx_parent_cat_${cat.id}')),
        );
        expect(tileFinder, findsOneWidget);
        expect(tester.getSize(tileFinder).width, closeTo(colWidth, 0.5));
      }

      final incomeParentWithSubs = incomeParents.firstWhere(
        (p) => env.controller.subCategoriesOf(p.id).isNotEmpty,
      );
      final incomeSubs = env.controller.subCategoriesOf(
        incomeParentWithSubs.id,
      );
      expect(find.byKey(const Key('tx_sub_category_panel')), findsOneWidget);
      expect(
        find.byKey(Key('tx_sub_cat_${incomeSubs.first.id}')),
        findsOneWidget,
      );
      final incParentIconRect = tester.getRect(
        find.byKey(Key('tx_parent_cat_icon_${incomeParents.first.id}')),
      );
      final incSubIconRect = tester.getRect(
        find.byKey(Key('tx_sub_cat_icon_${incomeSubs.first.id}')),
      );
      expect(incSubIconRect.width, closeTo(incParentIconRect.width, 0.5));
      expect(
        incSubIconRect.center.dx,
        closeTo(incParentIconRect.center.dx, 1.5),
      );

      final otherIncomeParent = incomeParents.firstWhere(
        (p) => p.id != incomeParentWithSubs.id,
      );
      await tester.tap(
        find.byKey(Key('tx_parent_cat_${otherIncomeParent.id}')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      if (env.controller.subCategoriesOf(otherIncomeParent.id).isEmpty) {
        expect(find.byKey(const Key('tx_sub_category_panel')), findsNothing);
      }

      // 在收入态继续使用同一共享键盘输入小数位，金额保留连续
      expect(
        tester.widget<Text>(find.byKey(const Key('tx_amount_display'))).data,
        '45',
      );
      for (final k in ['.', '5']) {
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('tx_amount_keypad')),
            matching: find.text(k),
          ),
        );
        await tester.pump();
      }
      expect(
        tester.widget<Text>(find.byKey(const Key('tx_amount_display'))).data,
        '45.5',
      );

      // 切换 收入 -> 转账，保持同一抽屉与共享键盘
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('tx_editor_sheet')),
          matching: find.text('转账'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));

      expect(incomeBodyFinder, findsNothing);
      final transferBodyFinder = find.byKey(
        const ValueKey('editor_body_transfer'),
      );
      expect(transferBodyFinder, findsOneWidget);
      expect(
        tester.element(find.byKey(const Key('tx_editor_sheet'))),
        same(sheetElement),
      );
      expect(
        tester.element(find.byKey(const Key('tx_amount_keypad'))),
        same(keypadElement),
      );

      // 转账底栏仅账本+时间两颗，与收支同尺寸（108×36）左排，无账户胶囊；备注与金额同行保留已输金额
      expect(find.byKey(const Key('tx_selector_account')), findsNothing);
      final trBookPillRect = tester.getRect(
        find.byKey(const Key('tx_selector_book')),
      );
      final trTimePillRect = tester.getRect(
        find.byKey(const Key('tx_selector_time')),
      );
      expect(trBookPillRect.width, closeTo(expBookPillRect.width, 0.5));
      expect(trBookPillRect.height, closeTo(expBookPillRect.height, 0.5));
      expect(trBookPillRect.left, closeTo(expAccPillRect.left, 0.5));
      expect(trTimePillRect.left - trBookPillRect.right, closeTo(13, 0.5));
      expect(
        tester.widget<Text>(find.byKey(const Key('tx_amount_display'))).data,
        '45.5',
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('tx_amount_keypad')),
          matching: find.text('0'),
        ),
      );
      await tester.pump();
      expect(
        tester.widget<Text>(find.byKey(const Key('tx_amount_display'))).data,
        '45.50',
      );

      // 转账初次明确未选态：上「转出账户」、下「转入账户」胶囊（无框外标题），交换键不可用
      final fromCapsuleFinder = find.byKey(
        const Key('tx_transfer_from_account'),
      );
      final toCapsuleFinder = find.byKey(const Key('tx_transfer_to_account'));
      final fromRect = tester.getRect(fromCapsuleFinder);
      final toRect = tester.getRect(toCapsuleFinder);
      expect(fromRect.top, lessThan(toRect.top));
      expect(find.text('转出账户'), findsOneWidget);
      expect(find.text('转入账户'), findsOneWidget);
      expect(find.byKey(const Key('tx_transfer_from_balance')), findsNothing);
      expect(find.byKey(const Key('tx_transfer_to_balance')), findsNothing);
      expect(find.byKey(const Key('tx_transfer_swap_icon')), findsOneWidget);

      // 未选时点交换无效果
      await tester.tap(find.byKey(const Key('tx_transfer_swap_button')));
      await tester.pump();
      expect(find.text('转出账户'), findsOneWidget);
      expect(find.text('转入账户'), findsOneWidget);

      // 仅选转出账户：上胶囊显示左图标+名称与右余额，下胶囊仍未选，交换键仍不可用
      await tester.tap(fromCapsuleFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      await tester.tap(find.text('招行储蓄卡 (CNY)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      expect(
        find.descendant(of: fromCapsuleFinder, matching: find.text('招行储蓄卡')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<MoneyText>(
              find.byKey(const Key('tx_transfer_from_balance')),
            )
            .minorUnits,
        100000,
      );
      expect(find.text('转入账户'), findsOneWidget);
      await tester.tap(find.byKey(const Key('tx_transfer_swap_button')));
      await tester.pump();
      expect(
        find.descendant(of: fromCapsuleFinder, matching: find.text('招行储蓄卡')),
        findsOneWidget,
      );
      expect(find.text('转入账户'), findsOneWidget);

      // 再选转入账户：双方均已选 -> 黄色交换键可用，点击交换名称/余额/方向
      await tester.tap(toCapsuleFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      await tester.tap(find.text('支付宝 (CNY)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      expect(
        find.descendant(of: toCapsuleFinder, matching: find.text('支付宝')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<MoneyText>(find.byKey(const Key('tx_transfer_to_balance')))
            .minorUnits,
        50000,
      );

      await tester.tap(find.byKey(const Key('tx_transfer_swap_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 180));
      expect(
        find.descendant(of: fromCapsuleFinder, matching: find.text('支付宝')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<MoneyText>(
              find.byKey(const Key('tx_transfer_from_balance')),
            )
            .minorUnits,
        50000,
      );
      expect(
        find.descendant(of: toCapsuleFinder, matching: find.text('招行储蓄卡')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<MoneyText>(find.byKey(const Key('tx_transfer_to_balance')))
            .minorUnits,
        100000,
      );

      // 已输入金额与交换账户后点击关闭：抽屉关闭且不落库、账户余额无变化
      await tester.tap(find.byKey(const Key('tx_editor_close_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.byKey(const Key('tx_editor_sheet')), findsNothing);
      expect(find.byType(TransactionEditorPage), findsNothing);
      expect(env.controller.activeTransactions, isEmpty);
      expect(env.controller.accountBalances[cmbAcc.id], 100000);
      expect(env.controller.accountBalances[alipayAcc.id], 50000);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('2. 底部抽屉保存支出与交换后转账落库，账单详情编辑复用同一抽屉更新原记录', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv());
    if (env == null) fail('env init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    final cmbAcc = env.controller.activeAccounts.firstWhere(
      (a) => a.name == '招行储蓄卡',
    );
    final alipayAcc = env.controller.activeAccounts.firstWhere(
      (a) => a.name == '支付宝',
    );

    await tester.pumpWidget(
      _wrapApp(MainShellPage(controller: env.controller)),
    );
    await tester.pump(const Duration(milliseconds: 250));

    // A) 底栏记一笔支出落库
    await tester.tap(find.byKey(const Key('nav_record_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    for (final k in ['3', '2', '.', '5']) {
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('tx_amount_keypad')),
          matching: find.text(k),
        ),
      );
      await tester.pump();
    }
    await tester.ensureVisible(find.byKey(const Key('tx_note_field')));
    await tester.enterText(find.byKey(const Key('tx_note_field')), '手冲美式');
    await tester.pump();
    await tester.tap(find.byKey(const Key('tx_save_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('tx_editor_sheet')), findsNothing);
    expect(env.controller.activeTransactions, hasLength(1));
    final savedExpense = env.controller.activeTransactions.single;
    expect(savedExpense.txType, TxType.expense);
    expect(savedExpense.amount, 3250);
    expect(savedExpense.note, '手冲美式');
    expect(env.controller.accountBalances[cmbAcc.id], 100000 - 3250);

    // B) 再次从底栏打开 -> 切到转账 -> 实点选上下账户 -> 交换 -> 保存落库
    await tester.tap(find.byKey(const Key('nav_record_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    await tester.tap(find.text('转账'));
    await tester.pump(const Duration(milliseconds: 240));
    await tester.tap(find.byKey(const Key('tx_transfer_from_account')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    await tester.tap(find.text('招行储蓄卡 (CNY)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    await tester.tap(find.byKey(const Key('tx_transfer_to_account')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    await tester.tap(find.text('支付宝 (CNY)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    await tester.tap(find.byKey(const Key('tx_transfer_swap_button')));
    await tester.pump(const Duration(milliseconds: 180));
    for (final k in ['1', '0', '0']) {
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('tx_amount_keypad')),
          matching: find.text(k),
        ),
      );
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('tx_save_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(env.controller.activeTransactions, hasLength(2));
    final savedTransfer = env.controller.activeTransactions.firstWhere(
      (tx) => tx.txType == TxType.transfer,
    );
    expect(savedTransfer.accountId, alipayAcc.id);
    expect(savedTransfer.toAccountId, cmbAcc.id);
    expect(savedTransfer.amount, 10000);
    expect(env.controller.accountBalances[alipayAcc.id], 50000 - 10000);
    expect(env.controller.accountBalances[cmbAcc.id], 100000 - 3250 + 10000);

    // C) 进入账单详情 -> 点击编辑 -> 复用同一底部抽屉修改备注并更新落库
    final rowFinder = find.text('手冲美式').first;
    await tester.scrollUntilVisible(
      rowFinder,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(rowFinder), alignment: 0.35);
    await tester.pump();
    await tester.tap(rowFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(TransactionDetailPage), findsOneWidget);

    await tester.tap(find.byKey(const Key('tx_detail_edit_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    expect(find.byType(TransactionEditorPage), findsOneWidget);
    expect(find.byKey(const Key('tx_editor_sheet')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('tx_note_field')));
    await tester.enterText(find.byKey(const Key('tx_note_field')), '手冲美式（大杯）');
    await tester.pump();
    await tester.tap(find.byKey(const Key('tx_save_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('tx_editor_sheet')), findsNothing);
    expect(env.controller.activeTransactions, hasLength(2));
    expect(
      env.controller.transactionViewById(savedExpense.id)?.row.note,
      '手冲美式（大杯）',
    );
    expect(find.text('手冲美式（大杯）'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('3. 系统软键盘弹起时自动收起数字键盘、无溢出且可通过紧凑保存条落库', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv());
    if (env == null) fail('env init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    await tester.pumpWidget(
      _wrapApp(MainShellPage(controller: env.controller)),
    );
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.byKey(const Key('nav_record_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));

    for (final k in ['1', '8']) {
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('tx_amount_keypad')),
          matching: find.text(k),
        ),
      );
      await tester.pump();
    }

    // 模拟系统软键盘弹起
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('tx_amount_keypad')), findsNothing);
    expect(find.byKey(const Key('tx_soft_keyboard_bar')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('tx_save_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('tx_editor_sheet')), findsNothing);
    expect(env.controller.activeTransactions, hasLength(1));
    expect(env.controller.activeTransactions.single.amount, 1800);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('4. 所有一级分类纵向可滚动触达末项、切换一级立即换二级图标且保留已输金额并落库所选二级分类', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv());
    if (env == null) fail('env init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    // 补足至 >15 个一级支出分类（4 行以上），并在最末项添加二级分类
    late String lastParentId;
    late String lastSubId;
    await tester.runAsync(() async {
      final existingCount = env.controller
          .topCategoriesForTxType(CategoryTxType.expense)
          .length;
      final toAdd = existingCount < 16 ? 16 - existingCount : 2;
      for (var i = 0; i < toAdd; i++) {
        lastParentId = await env.controller.createCategory(
          name: '扩充${i + 1}',
          txType: CategoryTxType.expense,
          icon: 'category',
          colorHex: '#6EC89B',
        );
      }
      lastSubId = await env.controller.createCategory(
        name: '末项子类',
        txType: CategoryTxType.expense,
        icon: 'star',
        colorHex: '#6EC89B',
        parentId: lastParentId,
      );
    });

    final cmbAcc = env.controller.activeAccounts.firstWhere(
      (a) => a.name == '招行储蓄卡',
    );

    await tester.pumpWidget(
      _wrapApp(MainShellPage(controller: env.controller)),
    );
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.byKey(const Key('nav_record_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));

    // 先通过共享键盘输入金额 68.5
    for (final k in ['6', '8', '.', '5']) {
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('tx_amount_keypad')),
          matching: find.text(k),
        ),
      );
      await tester.pump();
    }
    expect(
      tester.widget<Text>(find.byKey(const Key('tx_amount_display'))).data,
      '68.5',
    );
    expect(find.byKey(const Key('tx_category_more_button')), findsNothing);

    final selectorTopBefore = tester
        .getRect(find.byKey(const Key('tx_bottom_selector_row')))
        .top;
    final keypadTopBefore = tester
        .getRect(find.byKey(const Key('tx_amount_keypad')))
        .top;

    // 在分类区纵向滚动触达最末一级分类，底部三项与键盘保持固定
    final expenseBodyFinder = find.byKey(
      const ValueKey('editor_body_${TxType.expense}'),
    );
    final categoryScrollable = find
        .descendant(of: expenseBodyFinder, matching: find.byType(Scrollable))
        .first;
    final lastParentFinder = find.byKey(Key('tx_parent_cat_$lastParentId'));
    await tester.scrollUntilVisible(
      lastParentFinder,
      120,
      scrollable: categoryScrollable,
    );
    await tester.pump();

    expect(
      tester.getRect(find.byKey(const Key('tx_bottom_selector_row'))).top,
      closeTo(selectorTopBefore, 1.0),
    );
    expect(
      tester.getRect(find.byKey(const Key('tx_amount_keypad'))).top,
      closeTo(keypadTopBefore, 1.0),
    );

    // 点击最末一级分类 -> 二级气泡立即切换为末项子类，指针对齐该列，已输入金额保留
    await tester.tap(lastParentFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));

    final lastSubFinder = find.byKey(Key('tx_sub_cat_$lastSubId'));
    await tester.scrollUntilVisible(
      lastSubFinder,
      80,
      scrollable: categoryScrollable,
    );
    await tester.pump();

    expect(lastSubFinder, findsOneWidget);
    final lastParentIconRect = tester.getRect(
      find.byKey(Key('tx_parent_cat_icon_$lastParentId')),
    );
    final pointerRect = tester.getRect(
      find.byKey(const Key('tx_sub_category_pointer')),
    );
    expect(pointerRect.center.dx, closeTo(lastParentIconRect.center.dx, 2.0));
    expect(
      tester.widget<Text>(find.byKey(const Key('tx_amount_display'))).data,
      '68.5',
    );

    // 选中该二级分类 -> 金额依然保留 -> 保存落库精确写入该二级分类 ID 与整数金额
    await tester.tap(lastSubFinder);
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('tx_amount_display'))).data,
      '68.5',
    );

    await tester.tap(find.byKey(const Key('tx_save_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('tx_editor_sheet')), findsNothing);
    expect(env.controller.activeTransactions, hasLength(1));
    final saved = env.controller.activeTransactions.single;
    expect(saved.amount, 6850);
    expect(saved.categoryId, lastSubId);
    expect(env.controller.accountBalances[cmbAcc.id], 100000 - 6850);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('5. 转账未选拦截、已存转账编辑预填、跨币种实收校验与极窄屏（320×568）三模式底栏胶囊等比缩放不溢出', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv());
    if (env == null) fail('env init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    late String usdAccId;
    await tester.runAsync(() async {
      usdAccId = await env.controller.createAccount(
        name: '美元外币卡',
        accountType: 'DEBIT',
        currency: 'USD',
        initialBalance: 10000,
      );
    });
    final cmbAcc = env.controller.activeAccounts.firstWhere(
      (a) => a.name == '招行储蓄卡',
    );

    await tester.pumpWidget(
      _wrapApp(MainShellPage(controller: env.controller)),
    );
    await tester.pump(const Duration(milliseconds: 250));

    await tester.tap(find.byKey(const Key('nav_record_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));

    // 极窄屏（320px）：支出三颗胶囊按可用宽度等比缩放（<108）、间距 13px、无溢出
    final sheetRect = tester.getRect(find.byKey(const Key('tx_editor_sheet')));
    final expAccRect = tester.getRect(
      find.byKey(const Key('tx_selector_account')),
    );
    final expBookRect = tester.getRect(
      find.byKey(const Key('tx_selector_book')),
    );
    final expTimeRect = tester.getRect(
      find.byKey(const Key('tx_selector_time')),
    );
    expect(expAccRect.width, lessThan(108));
    expect(expBookRect.width, closeTo(expAccRect.width, 0.5));
    expect(expTimeRect.width, closeTo(expAccRect.width, 0.5));
    expect(expBookRect.left - expAccRect.right, closeTo(13, 0.5));
    expect(expTimeRect.left - expBookRect.right, closeTo(13, 0.5));
    expect(expTimeRect.right, lessThanOrEqualTo(sheetRect.right));
    expect(tester.takeException(), isNull);

    // 切到转账：仅两颗胶囊左排，且与支出缩放后的宽度完全一致
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('tx_editor_sheet')),
        matching: find.text('转账'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));

    expect(find.byKey(const Key('tx_selector_account')), findsNothing);
    final trBookRect = tester.getRect(
      find.byKey(const Key('tx_selector_book')),
    );
    final trTimeRect = tester.getRect(
      find.byKey(const Key('tx_selector_time')),
    );
    expect(trBookRect.width, closeTo(expAccRect.width, 0.5));
    expect(trBookRect.left, closeTo(expAccRect.left, 0.5));
    expect(trTimeRect.left - trBookRect.right, closeTo(13, 0.5));
    expect(tester.takeException(), isNull);

    // 未选账户直接点保存 -> 拦截提示「请选择不同的转出和转入账户」且不落库
    await tester.tap(find.byKey(const Key('tx_save_button')));
    await tester.pump();
    expect(find.text('请选择不同的转出和转入账户'), findsOneWidget);
    expect(env.controller.activeTransactions, isEmpty);

    // 选择跨币种账户（CNY -> USD）：展示跨币种实收卡并校验必填转入实收金额
    await tester.ensureVisible(
      find.byKey(const Key('tx_transfer_from_account')),
    );
    await tester.tap(find.byKey(const Key('tx_transfer_from_account')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    await tester.tap(find.text('招行储蓄卡 (CNY)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    await tester.ensureVisible(find.byKey(const Key('tx_transfer_to_account')));
    await tester.tap(find.byKey(const Key('tx_transfer_to_account')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    await tester.tap(find.text('美元外币卡 (USD)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));

    expect(
      find.byKey(const Key('tx_transfer_cross_currency_card')),
      findsOneWidget,
    );
    for (final k in ['1', '0', '0']) {
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('tx_amount_keypad')),
          matching: find.text(k),
        ),
      );
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('tx_save_button')));
    await tester.pump();
    expect(find.text('跨币种转账请同时输入转入账户实收金额'), findsOneWidget);
    expect(env.controller.activeTransactions, isEmpty);

    // 点选跨币种实收卡并输入 14 USD -> 保存成功
    await tester.ensureVisible(
      find.byKey(const Key('tx_transfer_cross_currency_card')),
    );
    await tester.tap(find.byKey(const Key('tx_transfer_cross_currency_card')));
    await tester.pump();
    for (final k in ['1', '4']) {
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('tx_amount_keypad')),
          matching: find.text(k),
        ),
      );
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('tx_save_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('tx_editor_sheet')), findsNothing);
    expect(env.controller.activeTransactions, hasLength(1));
    final crossTx = env.controller.activeTransactions.single;
    expect(crossTx.txType, TxType.transfer);
    expect(crossTx.accountId, cmbAcc.id);
    expect(crossTx.toAccountId, usdAccId);
    expect(crossTx.amount, 10000);
    expect(crossTx.toAmount, 1400);
    expect(env.controller.accountBalances[cmbAcc.id], 90000);
    expect(env.controller.accountBalances[usdAccId], 11400);

    // 已存转账编辑预填验证：直接打开编辑表单应预填原转出/转入账户与双方金额
    await tester.pumpWidget(
      _wrapApp(
        TransactionEditorPage(
          controller: env.controller,
          existing: crossTx,
          asBottomSheet: true,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      find.descendant(
        of: find.byKey(const Key('tx_transfer_from_account')),
        matching: find.text('招行储蓄卡'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('tx_transfer_to_account')),
        matching: find.text('美元外币卡'),
      ),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('tx_amount_display'))).data,
      '100',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('tx_transfer_to_amount_display')))
          .data,
      '14',
    );
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('6. 底栏时间胶囊短格式：今天 HH:mm、同年非今天 M/D HH:mm、跨年保留完整年份', () {
    final now = DateTime(2026, 12, 18, 9, 5);
    expect(
      formatEditorShortDateTime(DateTime(2026, 12, 18, 8, 30), now: now),
      '今天 08:30',
    );
    expect(
      formatEditorShortDateTime(DateTime(2026, 12, 17, 23, 5), now: now),
      '12/17 23:05',
    );
    expect(
      formatEditorShortDateTime(DateTime(2025, 12, 18, 7, 45), now: now),
      '2025/12/18 07:45',
    );
  });

  testWidgets('7. 支出选账回显现金与浅绿「已选」胶囊、转账同账户拦截与无固定绿高亮、支出与转账保存成功深棕「✓ 已保存」自动消失', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(() => _buildEnv());
    if (env == null) fail('env init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    late String cashAccId;
    await tester.runAsync(() async {
      cashAccId = await env.controller.createAccount(
        name: '现金',
        accountType: 'CASH',
        currency: 'CNY',
        initialBalance: 20000,
      );
    });

    await tester.pumpWidget(
      _wrapApp(MainShellPage(controller: env.controller)),
    );
    await tester.pump(const Duration(milliseconds: 250));

    // 打开记一笔（支出模式，默认选中餐饮美食）
    await tester.tap(find.byKey(const Key('nav_record_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));

    // 打开支出账户选择浮层 -> 应显示浅绿「已选」胶囊，选择现金后正确回显
    await tester.tap(find.byKey(const Key('tx_selector_account')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    final selectedPill = find.byKey(
      const Key('tx_account_picker_selected_pill'),
    );
    expect(selectedPill, findsOneWidget);
    expect(
      find.descendant(of: selectedPill, matching: find.text('已选')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(Key('tx_account_picker_item_$cashAccId')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(
      find.descendant(
        of: find.byKey(const Key('tx_selector_account')),
        matching: find.text('现金'),
      ),
      findsOneWidget,
    );

    // 再次打开支出选账浮层 -> 现金项应处于已选状态并显示浅绿高亮与勾选图标
    await tester.tap(find.byKey(const Key('tx_selector_account')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    final cashItem = find.byKey(Key('tx_account_picker_item_$cashAccId'));
    expect(
      find.descendant(
        of: cashItem,
        matching: find.byIcon(Icons.check_circle_rounded),
      ),
      findsOneWidget,
    );
    final cashItemBox = tester.widget<Container>(cashItem);
    final cashDecoration = cashItemBox.decoration as BoxDecoration?;
    expect(
      cashDecoration?.color,
      TreazureTheme.light.mint.withValues(alpha: 0.18),
    );
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    // 输入金额并保存默认餐饮支出 -> 显示深棕「✓ 已保存」提示并自动消失
    for (final k in ['2', '5']) {
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('tx_amount_keypad')),
          matching: find.text(k),
        ),
      );
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('tx_save_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final savedToast = find.byKey(const Key('tx_saved_toast'));
    expect(savedToast, findsOneWidget);
    expect(
      find.descendant(of: savedToast, matching: find.text('✓ 已保存')),
      findsOneWidget,
    );
    final toastContainer = tester.widget<Container>(savedToast);
    final toastDecoration = toastContainer.decoration as BoxDecoration?;
    expect(toastDecoration?.color, const Color(0xFF3A2416));

    // 等待自动消失（2200ms + 淡出动画）
    await tester.pump(const Duration(milliseconds: 2500));
    expect(savedToast, findsNothing);

    // 再次打开 -> 切换到转账 -> 选同一个账户（现金）-> 选账浮层无浅绿「已选」胶囊、无绿色高亮 -> 保存被拦截并提示
    await tester.tap(find.byKey(const Key('nav_record_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('tx_editor_sheet')),
        matching: find.text('转账'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));

    await tester.tap(find.byKey(const Key('tx_transfer_from_account')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(
      find.byKey(const Key('tx_account_picker_selected_pill')),
      findsNothing,
    );
    await tester.tap(find.byKey(Key('tx_account_picker_item_$cashAccId')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    await tester.tap(find.byKey(const Key('tx_transfer_to_account')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(
      find.byKey(const Key('tx_account_picker_selected_pill')),
      findsNothing,
    );
    // 已选为转出账户的现金项置灰且不可重复点选，点击后选账抽屉保持打开
    expect(find.text('已选为转出'), findsOneWidget);
    await tester.tap(
      find.byKey(Key('tx_account_picker_item_$cashAccId')),
      warnIfMissed: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('tx_account_picker_sheet')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    // 再打开转出浮层确认已选态使用中性底色而非绿色高亮
    await tester.tap(find.byKey(const Key('tx_transfer_from_account')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    final transferCashBox = tester.widget<Container>(
      find.byKey(Key('tx_account_picker_item_$cashAccId')),
    );
    final transferCashDec = transferCashBox.decoration as BoxDecoration?;
    expect(transferCashDec?.color, TreazureTheme.light.surfaceSunken);
    expect(
      find.descendant(
        of: find.byKey(Key('tx_account_picker_item_$cashAccId')),
        matching: find.byIcon(Icons.check_circle_rounded),
      ),
      findsNothing,
    );
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    // 输入金额并点保存 -> 未选不同转入账户被拦截，提示「请选择不同的转出和转入账户」
    for (final k in ['5', '0']) {
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('tx_amount_keypad')),
          matching: find.text(k),
        ),
      );
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('tx_save_button')));
    await tester.pump();
    expect(find.text('请选择不同的转出和转入账户'), findsOneWidget);
    expect(
      env.controller.activeTransactions.where(
        (tx) => tx.txType == TxType.transfer,
      ),
      isEmpty,
    );

    // 改选支付宝作为转入账户 -> 有效转账保存成功并显示深棕「✓ 已保存」提示后自动消失
    final alipayAcc = env.controller.activeAccounts.firstWhere(
      (a) => a.name == '支付宝',
    );
    await tester.tap(find.byKey(const Key('tx_transfer_to_account')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    await tester.tap(find.byKey(Key('tx_account_picker_item_${alipayAcc.id}')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    await tester.tap(find.byKey(const Key('tx_save_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('tx_editor_sheet')), findsNothing);
    expect(
      env.controller.activeTransactions.where(
        (tx) => tx.txType == TxType.transfer,
      ),
      hasLength(1),
    );
    expect(find.byKey(const Key('tx_saved_toast')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2500));
    expect(find.byKey(const Key('tx_saved_toast')), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('F03: 新建收入弹出 tx_saved_toast、切账本关闭不串账本、账户选择器标题与信用卡额度副行', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final env = (await tester.runAsync(_buildEnv))!;
    final c = env.controller;
    addTearDown(
      () => tester.runAsync(() async {
        c.dispose();
        await env.manager.closeAll();
        await env.dir.delete(recursive: true);
      }),
    );

    late String bookA;
    late String bookB;
    await tester.runAsync(() async {
      bookA = c.activeBookId!;
      await c.createAccount(
        name: '招行信用卡',
        accountType: 'CREDIT',
        currency: 'CNY',
        initialBalance: -250000,
        creditLimit: 2000000,
      );
      bookB = await c.createBook(name: '备用账本', autoSync: false);
      await c.switchBook(bookA);
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: buildTreazureMaterialTheme(TreazureTheme.light),
        home: MainShellPage(controller: c),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    // 1. 打开记一笔 -> 支出模式账户选择器标题为「扣款账户」且信用卡展示总额度/可用
    await tester.tap(find.byKey(const Key('nav_record_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));

    await tester.tap(find.byKey(const Key('tx_selector_account')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.text('扣款账户'), findsOneWidget);
    expect(find.textContaining('总额度 ¥ 20,000.00'), findsOneWidget);
    expect(find.textContaining('可用：¥ 17,500.00'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    // 2. 记一笔内切账本后点关闭不改变底层活跃账本
    await tester.tap(find.byKey(const Key('tx_selector_book')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    await tester.tap(find.byKey(Key('tx_book_picker_item_$bookB')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(c.activeBookId, bookB);

    await tester.tap(find.byKey(const Key('tx_editor_close_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.byKey(const Key('tx_editor_sheet')), findsNothing);
    expect(c.activeBookId, bookA);

    // 3. 再次打开 -> 切到收入 -> 账户选择器标题为「收款账户」-> 保存弹出 tx_saved_toast
    await tester.tap(find.byKey(const Key('nav_record_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('tx_editor_sheet')),
        matching: find.text('收入'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));

    await tester.tap(find.byKey(const Key('tx_selector_account')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.text('收款账户'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));

    for (final k in ['8', '8']) {
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('tx_amount_keypad')),
          matching: find.text(k),
        ),
      );
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('tx_save_button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('tx_saved_toast')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2500));
    expect(find.byKey(const Key('tx_saved_toast')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}

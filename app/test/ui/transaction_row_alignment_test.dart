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
import 'package:treazure/ui/pages/search_filter_page.dart';
import 'package:treazure/ui/pages/transaction_detail_page.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';
import 'package:treazure/ui/widgets/luo_xiaohei_assets.dart';
import 'package:treazure/ui/widgets/money_widgets.dart';
import 'package:treazure/ui/widgets/transaction_row.dart';

class _TxRowNoopSyncApi implements SyncApi {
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

class _TxRowNoopAuthApi implements AuthBookApi {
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

class _TxRowMemDbManager extends LocalDatabaseManager {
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
  ({TreazureController controller, _TxRowMemDbManager manager, Directory dir})
>
_buildEnv() async {
  final dir = Directory.systemTemp.createTempSync('treazure_tx_row_test_');
  final storage = InMemorySessionStorage();
  await storage.save(const SessionSnapshot(deviceId: 'dev-tx-row'));
  final tokenStore = PersistentSyncTokenStore(storage);
  final manager = _TxRowMemDbManager();
  final log = LocalStructuredLog(Directory('${dir.path}/logs'));
  final syncApi = _TxRowNoopSyncApi();
  final engine = SyncEngine(
    api: syncApi,
    databases: LocalDatabaseProvider(manager),
    openRegistry: manager.openRegistry,
    log: log,
    deviceId: 'dev-tx-row',
  );
  final controller = TreazureController(
    sessionStorage: storage,
    tokenStore: tokenStore,
    dbManager: manager,
    syncApi: syncApi,
    authBookApi: _TxRowNoopAuthApi(),
    syncEngine: engine,
    log: log,
    bookFileProvider: (u, b) async => File('${dir.path}/$u-$b.sqlite'),
    previewFileProvider: (u, b) async =>
        File('${dir.path}/$u-$b-preview.sqlite'),
  );
  await controller.initialize(autoSync: false);
  return (controller: controller, manager: manager, dir: dir);
}

Widget _app(Widget home) => MaterialApp(
  theme: buildTreazureMaterialTheme(TreazureTheme.light),
  home: home,
);

void main() {
  testWidgets(
    '1. TreazureTransactionRow 结构回归（node 3:2）：一级·二级/无二级不造、带/无备注垂直居中、原支出退款标签跟在分类后、全额退款、退款整行灰无加号、右上金额下账户与隐私遮罩',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final env = await tester.runAsync(_buildEnv);
      if (env == null) fail('init failed');
      addTearDown(() async {
        await tester.runAsync(() async {
          env.controller.dispose();
          await env.manager.closeAll();
        });
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });

      final now = DateTime.now();
      late String parentCatName;
      late String twoLevelWithNoteId;
      late String partialRefundId;
      late String topOnlyNoNoteId;
      late String fullRefundOrigId;
      late String fullRefundId;

      await tester.runAsync(() async {
        await env.controller.createBook(
          name: '明细行对齐账本',
          currency: 'CNY',
          defaultAccountName: '招商银行',
          initialBalanceMinorUnits: 200000,
          autoSync: false,
        );
        final acc = env.controller.activeAccounts.first;
        final topCat = env.controller
            .topCategoriesForTxType(CategoryTxType.expense)
            .first;
        parentCatName = topCat.name;
        final leafCatId = await env.controller.createCategory(
          name: '精品咖啡',
          txType: CategoryTxType.expense,
          icon: topCat.icon,
          colorHex: topCat.colorHex,
          parentId: topCat.id,
        );

        // 两级分类 + 带备注 + 部分退款
        twoLevelWithNoteId = await env.controller.createTransaction(
          accountId: acc.id,
          txType: TxType.expense,
          amount: 12000,
          categoryId: leafCatId,
          occurredAtMs: DateTime(
            now.year,
            now.month,
            2,
            10,
            0,
          ).millisecondsSinceEpoch,
          note: '手冲耶加雪菲',
        );
        partialRefundId = await env.controller.createRefundTransaction(
          originalTxId: twoLevelWithNoteId,
          accountId: acc.id,
          amount: 4000,
          occurredAtMs: DateTime(
            now.year,
            now.month,
            5,
            15,
            0,
          ).millisecondsSinceEpoch,
          note: '活动满减退回',
        );

        // 仅一级分类 + 无备注（无二级不造、垂直居中不占行）
        topOnlyNoNoteId = await env.controller.createTransaction(
          accountId: acc.id,
          txType: TxType.expense,
          amount: 3500,
          categoryId: topCat.id,
          occurredAtMs: DateTime(
            now.year,
            now.month,
            4,
            12,
            0,
          ).millisecondsSinceEpoch,
        );

        // 全额退款原支出 + 全额退款流水
        fullRefundOrigId = await env.controller.createTransaction(
          accountId: acc.id,
          txType: TxType.expense,
          amount: 8000,
          categoryId: topCat.id,
          occurredAtMs: DateTime(
            now.year,
            now.month,
            1,
            9,
            0,
          ).millisecondsSinceEpoch,
          note: '蓝牙音箱',
        );
        fullRefundId = await env.controller.createRefundTransaction(
          originalTxId: fullRefundOrigId,
          accountId: acc.id,
          amount: 8000,
          occurredAtMs: DateTime(
            now.year,
            now.month,
            3,
            18,
            0,
          ).millisecondsSinceEpoch,
          note: '七天无理由退货',
        );
      });

      await tester.pumpWidget(
        _app(
          Scaffold(
            body: LedgerHomePage(
              controller: env.controller,
              onOpenSyncTab: () {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 280));

      final listScrollable = find.byType(Scrollable).first;
      expect(find.text('待同步'), findsNothing);
      expect(find.text('待上传'), findsNothing);

      // 1) 退款行（按到账时间 5 日独立排在最前）：标题「退款」、整行灰、金额无加号、右上金额下账户
      await tester.scrollUntilVisible(
        find.byKey(Key('tx_row_title_$partialRefundId')),
        200,
        scrollable: listScrollable,
      );
      final refundTitleWidget = tester.widget<Text>(
        find.byKey(Key('tx_row_title_$partialRefundId')),
      );
      expect(refundTitleWidget.data, '退款');
      expect(refundTitleWidget.style?.color, TreazureTheme.light.inkSoft);
      final refundAmtWidget = tester.widget<MoneyText>(
        find.byKey(Key('tx_row_amount_$partialRefundId')),
      );
      expect(refundAmtWidget.minorUnits, 4000);
      expect(refundAmtWidget.signed, isFalse);
      expect(refundAmtWidget.color, TreazureTheme.light.inkSoft);
      expect(
        tester
            .widget<Text>(find.byKey(Key('tx_row_note_$partialRefundId')))
            .data,
        '活动满减退回',
      );
      expect(
        tester
            .widget<Text>(find.byKey(Key('tx_row_account_$partialRefundId')))
            .data,
        '招商银行',
      );

      // 2) 仅一级分类 + 无备注行：标题仅一级分类（不含 ·）、无备注节点、标题与图标垂直居中对齐
      await tester.scrollUntilVisible(
        find.byKey(Key('tx_row_title_$topOnlyNoNoteId')),
        200,
        scrollable: listScrollable,
      );
      final noNoteTitleFinder = find.byKey(Key('tx_row_title_$topOnlyNoNoteId'));
      final noNoteIconFinder = find.byKey(Key('tx_row_icon_$topOnlyNoNoteId'));
      expect(tester.widget<Text>(noNoteTitleFinder).data, parentCatName);
      expect(
        tester.widget<Text>(noNoteTitleFinder).data!.contains('·'),
        isFalse,
      );
      expect(find.byKey(Key('tx_row_note_$topOnlyNoNoteId')), findsNothing);
      final noNoteTitleRect = tester.getRect(noNoteTitleFinder);
      final noNoteIconRect = tester.getRect(noNoteIconFinder);
      expect(
        (noNoteTitleRect.center.dy - noNoteIconRect.center.dy).abs(),
        lessThan(4.0),
      );

      // 3) 两级分类 + 带备注 + 部分退款原支出：首行「一级·二级」后紧跟「已退 ¥ 40.00」，下方纯文字备注，右上净支出 -¥ 80.00 下账户
      await tester.scrollUntilVisible(
        find.byKey(Key('tx_row_title_$twoLevelWithNoteId')),
        200,
        scrollable: listScrollable,
      );
      final twoTitleFinder = find.byKey(Key('tx_row_title_$twoLevelWithNoteId'));
      final twoBadgeFinder = find.byKey(
        Key('tx_row_refund_badge_$twoLevelWithNoteId'),
      );
      final twoNoteFinder = find.byKey(Key('tx_row_note_$twoLevelWithNoteId'));
      final twoAmtFinder = find.byKey(Key('tx_row_amount_$twoLevelWithNoteId'));
      final twoAccFinder = find.byKey(
        Key('tx_row_account_$twoLevelWithNoteId'),
      );

      expect(tester.widget<Text>(twoTitleFinder).data, '$parentCatName·精品咖啡');
      expect(
        find.descendant(
          of: twoBadgeFinder,
          matching: find.text('已退 ¥ 40.00'),
        ),
        findsOneWidget,
      );
      expect(tester.widget<Text>(twoNoteFinder).data, '手冲耶加雪菲');
      expect(tester.widget<MoneyText>(twoAmtFinder).minorUnits, -8000);
      expect(tester.widget<Text>(twoAccFinder).data, '招商银行');

      final twoTitleRect = tester.getRect(twoTitleFinder);
      final twoBadgeRect = tester.getRect(twoBadgeFinder);
      final twoNoteRect = tester.getRect(twoNoteFinder);
      final twoAmtRect = tester.getRect(twoAmtFinder);
      final twoAccRect = tester.getRect(twoAccFinder);
      // 退款标签紧跟在二级分类后同一行
      expect(twoBadgeRect.left, greaterThanOrEqualTo(twoTitleRect.right));
      expect(
        (twoBadgeRect.center.dy - twoTitleRect.center.dy).abs(),
        lessThan(8.0),
      );
      // 备注在首行正下方
      expect(twoNoteRect.top, greaterThanOrEqualTo(twoTitleRect.bottom));
      // 右上金额、下账户
      expect(twoAmtRect.bottom, lessThanOrEqualTo(twoAccRect.top + 1.0));
      expect(twoAccRect.left, greaterThan(twoTitleRect.left));

      // 4) 全额退款原支出：分类后紧跟「全额退款」，净支出 0 灰色；独立全额退款行存在
      await tester.scrollUntilVisible(
        find.byKey(Key('tx_row_title_$fullRefundOrigId')),
        200,
        scrollable: listScrollable,
      );
      expect(
        find.descendant(
          of: find.byKey(Key('tx_row_refund_badge_$fullRefundOrigId')),
          matching: find.text('全额退款'),
        ),
        findsOneWidget,
      );
      final fullOrigAmt = tester.widget<MoneyText>(
        find.byKey(Key('tx_row_amount_$fullRefundOrigId')),
      );
      expect(fullOrigAmt.minorUnits, 0);
      expect(fullOrigAmt.color, TreazureTheme.light.inkSoft);
      expect(env.controller.transactionViewById(fullRefundId)?.isRefund, isTrue);

      // 5) 隐私遮罩下金额与部分退款额均隐藏为 ****
      await tester.runAsync(env.controller.togglePrivacyMasked);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.scrollUntilVisible(
        find.byKey(Key('tx_row_amount_$twoLevelWithNoteId')),
        -200,
        scrollable: listScrollable,
      );
      expect(
        tester
            .widget<Text>(find.byKey(Key('tx_row_amount_$twoLevelWithNoteId')))
            .data,
        '****',
      );
      expect(
        find.descendant(
          of: find.byKey(Key('tx_row_refund_badge_$twoLevelWithNoteId')),
          matching: find.text('已退 ****'),
        ),
        findsOneWidget,
      );

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    '2. 明细、搜索（含备注检索与组合筛选）及账单详情关联行共用 TreazureTransactionRow 实点互跳，详情顶部精简卡不变',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final env = await tester.runAsync(_buildEnv);
      if (env == null) fail('init failed');
      addTearDown(() async {
        await tester.runAsync(() async {
          env.controller.dispose();
          await env.manager.closeAll();
        });
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });

      final now = DateTime.now();
      late String parentCatName;
      late String origId;
      late String refundId;

      await tester.runAsync(() async {
        await env.controller.createBook(
          name: '共用行互跳账本',
          currency: 'CNY',
          defaultAccountName: '支付宝',
          initialBalanceMinorUnits: 150000,
          autoSync: false,
        );
        final acc = env.controller.activeAccounts.first;
        final topCat = env.controller
            .topCategoriesForTxType(CategoryTxType.expense)
            .first;
        parentCatName = topCat.name;
        final leafId = await env.controller.createCategory(
          name: '手冲豆',
          txType: CategoryTxType.expense,
          icon: topCat.icon,
          colorHex: topCat.colorHex,
          parentId: topCat.id,
        );
        origId = await env.controller.createTransaction(
          accountId: acc.id,
          txType: TxType.expense,
          amount: 9600,
          categoryId: leafId,
          occurredAtMs: DateTime(
            now.year,
            now.month,
            2,
            10,
            0,
          ).millisecondsSinceEpoch,
          note: '埃塞瑰夏豆',
        );
        refundId = await env.controller.createRefundTransaction(
          originalTxId: origId,
          accountId: acc.id,
          amount: 2600,
          occurredAtMs: DateTime(
            now.year,
            now.month,
            4,
            16,
            0,
          ).millisecondsSinceEpoch,
          note: '克重补差退款',
        );
      });

      await tester.pumpWidget(_app(MainShellPage(controller: env.controller)));
      await tester.pump(const Duration(milliseconds: 280));

      // 明细页确认复用 TreazureTransactionRow
      expect(find.byType(TreazureTransactionRow), findsWidgets);

      // 进入搜索页：确认复用 TreazureTransactionRow、支持按备注关键词与类型组合筛选
      await tester.tap(find.byKey(const Key('ledger_search_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(SearchFilterPage), findsOneWidget);
      expect(find.byKey(Key('search_tx_row_$origId')), findsOneWidget);
      expect(
        tester.widget(find.byKey(Key('search_tx_row_$origId'))),
        isA<TreazureTransactionRow>(),
      );
      expect(find.text('待上传'), findsNothing);

      // 搜索备注关键词「埃塞瑰夏豆」
      await tester.enterText(
        find.byKey(const Key('search_filter_input')),
        '埃塞瑰夏豆',
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byKey(Key('search_tx_row_$origId')), findsOneWidget);
      expect(find.byKey(Key('search_tx_row_$refundId')), findsNothing);

      // 只有「查看结果」才会将草稿应用到关键词搜索。
      Future<void> changeType(String label, List<int> toggle) async {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('filter_row_types')));
        await tester.pump();
        for (final type in toggle) {
          await tester.tap(find.byKey(Key('filter_opt_type_$type')));
          await tester.pump();
        }
        await tester.tap(find.byKey(const Key('filter_section_confirm_button')));
        await tester.pump();
        expect(find.byKey(Key('search_tx_row_$origId')), findsOneWidget);
        await tester.tap(find.byKey(const Key('filter_drawer_apply_button')));
        await tester.pumpAndSettle();
      }
      await changeType('全部类型 ▾', [TxType.expense]);
      expect(find.byKey(Key('search_tx_row_$origId')), findsOneWidget);
      await changeType('支出 ▾', [TxType.expense, TxType.income]);
      expect(find.byKey(Key('search_tx_row_$origId')), findsNothing);
      await tester.tap(find.byKey(const Key('search_reset_button')));
      await tester.pump();
      expect(find.byKey(Key('search_tx_row_$origId')), findsOneWidget);

      // 实点搜索结果行进入账单详情：校验顶部精简卡未改且下方关联退款行复用 TreazureTransactionRow
      await tester.tap(find.byKey(Key('search_tx_row_$origId')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(TransactionDetailPage), findsOneWidget);
      expect(find.byKey(const Key('tx_detail_summary_card')), findsOneWidget);
      expect(find.byType(LuoIllustration), findsNothing);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('tx_detail_summary_category')))
            .data,
        parentCatName,
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const Key('tx_detail_summary_subcategory')),
            )
            .data,
        '手冲豆',
      );

      final detailScrollable = find.byType(Scrollable).last;
      final relatedRefundFinder = find.byKey(Key('detail_related_tx_$refundId'));
      await tester.scrollUntilVisible(
        relatedRefundFinder,
        200,
        scrollable: detailScrollable,
      );
      expect(
        tester.widget(relatedRefundFinder),
        isA<TreazureTransactionRow>(),
      );
      expect(
        find.descendant(
          of: relatedRefundFinder,
          matching: find.text('退款'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: relatedRefundFinder,
          matching: find.text('支付宝'),
        ),
        findsOneWidget,
      );

      // 实点关联退款行进入退款详情，再核验关联原账单行同样复用 TreazureTransactionRow 并可回跳
      await tester.ensureVisible(relatedRefundFinder);
      await tester.pump();
      await tester.tap(relatedRefundFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('退款详情'), findsOneWidget);

      final refundDetailScrollable = find.byType(Scrollable).last;
      final relatedOrigFinder = find.byKey(Key('detail_related_tx_$origId'));
      await tester.scrollUntilVisible(
        relatedOrigFinder,
        200,
        scrollable: refundDetailScrollable,
      );
      expect(tester.widget(relatedOrigFinder), isA<TreazureTransactionRow>());
      expect(
        find.descendant(
          of: relatedOrigFinder,
          matching: find.text('$parentCatName·手冲豆'),
        ),
        findsOneWidget,
      );
      await tester.ensureVisible(relatedOrigFinder);
      await tester.pump();
      await tester.tap(relatedOrigFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('账单详情'), findsOneWidget);

      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    '3. 320px 极窄屏长名长金额、跨币种转账双账户双金额语义与同日大量流水（28 笔）虚拟化点击回归',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final env = await tester.runAsync(_buildEnv);
      if (env == null) fail('init failed');
      addTearDown(() async {
        await tester.runAsync(() async {
          env.controller.dispose();
          await env.manager.closeAll();
        });
        if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
      });

      final now = DateTime.now();
      final sameDay = DateTime(now.year, now.month, 6, 12, 0);
      late String longTxId;
      late String fxTransferId;
      late String oldestSameDayId;

      await tester.runAsync(() async {
        await env.controller.createBook(
          name: '窄屏虚拟化账本',
          currency: 'CNY',
          defaultAccountName: '招商银行白金工资储蓄主卡账户',
          initialBalanceMinorUnits: 99999999,
          autoSync: false,
        );
        final usdAccId = await env.controller.createAccount(
          name: '美区花旗美元多币种储蓄账户',
          accountType: 'DEBIT',
          currency: 'USD',
          initialBalance: 500000,
        );
        final cnyAcc = env.controller.activeAccounts.firstWhere(
          (a) => a.currency == 'CNY',
        );
        final topCat = env.controller
            .topCategoriesForTxType(CategoryTxType.expense)
            .first;
        final longLeafId = await env.controller.createCategory(
          name: '超长二级分类名称压力测试项',
          txType: CategoryTxType.expense,
          icon: topCat.icon,
          colorHex: topCat.colorHex,
          parentId: topCat.id,
        );

        // 最早一条同日记录（将被推到 28 条同日虚拟化列表最底部）
        oldestSameDayId = await env.controller.createTransaction(
          accountId: cnyAcc.id,
          txType: TxType.expense,
          amount: 1800,
          categoryId: topCat.id,
          occurredAtMs: sameDay
              .subtract(const Duration(minutes: 60))
              .millisecondsSinceEpoch,
          note: '同日底部虚拟化校验记录',
        );

        // 25 条同日中间流水，触发 LedgerHomePage >20 笔同日虚拟化切分
        for (var i = 1; i <= 25; i++) {
          await env.controller.createTransaction(
            accountId: cnyAcc.id,
            txType: TxType.expense,
            amount: 1000 + i * 100,
            categoryId: topCat.id,
            occurredAtMs: sameDay
                .subtract(Duration(minutes: 55 - i))
                .millisecondsSinceEpoch,
            note: i.isEven ? '同日批量记录 #$i' : null,
          );
        }

        // 跨币种转账（保留双方账户与双币种金额语义）
        fxTransferId = await env.controller.createTransaction(
          accountId: usdAccId,
          toAccountId: cnyAcc.id,
          txType: TxType.transfer,
          amount: 123456, // $1,234.56
          toAmount: 888888, // ¥8,888.88
          occurredAtMs: sameDay
              .add(const Duration(minutes: 10))
              .millisecondsSinceEpoch,
          note: '跨境结汇入账',
        );

        // 极长分类/备注/账户/大额支出 + 部分退款
        longTxId = await env.controller.createTransaction(
          accountId: cnyAcc.id,
          txType: TxType.expense,
          amount: 99999999,
          categoryId: longLeafId,
          occurredAtMs: sameDay
              .add(const Duration(minutes: 20))
              .millisecondsSinceEpoch,
          note: '这是一条非常非常长的中文消费备注用于检验三百二十像素宽度下绝不发生横向溢出',
        );
        await env.controller.createRefundTransaction(
          originalTxId: longTxId,
          accountId: cnyAcc.id,
          amount: 123456,
          occurredAtMs: sameDay
              .add(const Duration(minutes: 25))
              .millisecondsSinceEpoch,
          note: '大额部分退款测试',
        );
      });

      await tester.pumpWidget(
        _app(
          Scaffold(
            body: LedgerHomePage(
              controller: env.controller,
              onOpenSyncTab: () {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 280));
      expect(tester.takeException(), isNull);

      // 同日 29 条流水已走虚拟化：首屏不会一次性挂载全部 29 行，最底部那条初始未挂载
      expect(find.byKey(Key('tx_row_title_$oldestSameDayId')), findsNothing);
      expect(
        tester.widgetList(find.byType(TreazureTransactionRow)).length,
        lessThan(20),
      );

      final listScrollable = find.byType(Scrollable).first;

      // 滚动核验超长名/超长金额支出行与跨币种转账行在 320px 下零溢出且保留完整语义
      await tester.scrollUntilVisible(
        find.byKey(Key('tx_row_title_$fxTransferId')),
        180,
        scrollable: listScrollable,
      );
      expect(tester.takeException(), isNull);
      expect(
        tester.widget<Text>(find.byKey(Key('tx_row_title_$fxTransferId'))).data,
        '转账',
      );
      final transferAccText = tester
          .widget<Text>(find.byKey(Key('tx_row_account_$fxTransferId')))
          .data!;
      expect(transferAccText, contains('美区花旗美元多币种储蓄账户'));
      expect(transferAccText, contains('→'));
      expect(transferAccText, contains('招商银行白金工资储蓄主卡账户'));
      final fxAmtFinder = find.byKey(Key('tx_row_amount_$fxTransferId'));
      expect(
        find.descendant(
          of: fxAmtFinder,
          matching: find.byWidgetPredicate(
            (w) =>
                w is MoneyText && w.minorUnits == 123456 && w.currency == 'USD',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: fxAmtFinder,
          matching: find.byWidgetPredicate(
            (w) =>
                w is MoneyText && w.minorUnits == 888888 && w.currency == 'CNY',
          ),
        ),
        findsOneWidget,
      );

      // 继续滚动至同日虚拟化列表最底部，真实点击进入详情页
      await tester.scrollUntilVisible(
        find.byKey(Key('tx_row_note_$oldestSameDayId')),
        220,
        scrollable: listScrollable,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(Key('tx_row_note_$oldestSameDayId')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(TransactionDetailPage), findsOneWidget);
      expect(find.text('同日底部虚拟化校验记录'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

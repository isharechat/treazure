import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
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
import 'package:treazure/domain/ledger/category_appearance.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/sync/auth_models.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/ui/pages/categories_page.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';
import 'package:treazure/ui/widgets/transaction_row.dart';

import 'visual_capture_helper.dart';

/// SHARE-32 分类外观 UI 流程：共用选择器、二级预填、入口一致与重启回显。
///
/// 全部使用隔离合成账本（临时目录文件库），不触真实数据、不替换用户点测模拟器。
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late VisualCaptureFontStatus fontStatus;

  setUpAll(() async {
    fontStatus = await loadVisualCaptureFonts();
    if (kVisualCaptureEnabled) {
      debugPrint(
        '[visual_capture] dir=$kVisualCaptureDir '
        'textFont=${fontStatus.textFontSource ?? "Ahem(fallback)"} '
        'materialIcons=${fontStatus.materialIconsLoaded}',
      );
    }
  });

  Future<
    ({
      TreazureController controller,
      _FileDbManager manager,
      Directory dir,
      InMemorySessionStorage storage,
    })
  >
  createEnv(WidgetTester tester) async {
    final dir = Directory.systemTemp.createTempSync('treazure_cat_ui_');
    final storage = InMemorySessionStorage();
    await storage.save(const SessionSnapshot(deviceId: 'dev-cat-ui'));
    final tokenStore = PersistentSyncTokenStore(storage);
    final manager = _FileDbManager(dir);
    final log = LocalStructuredLog(Directory('${dir.path}/logs'));
    final engine = SyncEngine(
      api: _NoopSyncApi(),
      databases: LocalDatabaseProvider(manager),
      openRegistry: manager.openRegistry,
      log: log,
      deviceId: 'dev-cat-ui',
    );
    final controller = TreazureController(
      sessionStorage: storage,
      tokenStore: tokenStore,
      dbManager: manager,
      syncApi: _NoopSyncApi(),
      authBookApi: _NoopAuthApi(),
      syncEngine: engine,
      log: log,
      bookFileProvider: (u, b) async => manager.bookFile(u, b),
      previewFileProvider: (u, b) async =>
          File('${dir.path}/$u-$b-preview.sqlite'),
    );
    await tester.runAsync(() async {
      await controller.initialize(autoSync: false);
      if (controller.books.isEmpty) {
        await controller.createBook(
          name: '小黑手账',
          currency: 'CNY',
          defaultAccountName: '微信钱包',
          initialBalanceMinorUnits: 200000,
          autoSync: false,
        );
      }
    });
    return (
      controller: controller,
      manager: manager,
      dir: dir,
      storage: storage,
    );
  }

  void tearDownEnv(
    WidgetTester tester, {
    required TreazureController controller,
    required _FileDbManager manager,
    required Directory dir,
  }) {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      await manager.closeAll();
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
  }

  Future<void> pumpCategoriesPage(
    WidgetTester tester,
    TreazureController controller,
  ) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTreazureMaterialTheme(TreazureTheme.light),
        home: CategoriesPage(controller: controller),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> pumpUntil(
    WidgetTester tester,
    bool Function() condition, {
    int maxRounds = 40,
  }) async {
    for (var i = 0; i < maxRounds; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 40));
      if (condition()) return;
    }
    throw StateError('pumpUntil 超时：条件未达成');
  }

  testWidgets('新增一级分类：搜索图标目录并选择预设色板', (tester) async {
    final env = await createEnv(tester);
    tearDownEnv(
      tester,
      controller: env.controller,
      manager: env.manager,
      dir: env.dir,
    );

    await pumpCategoriesPage(tester, env.controller);
    await tester.tap(find.byKey(const Key('categories_add_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.enterText(
      find.byKey(const Key('category_name_field')),
      '宠物开销',
    );

    // 搜索图标目录：只应留下「咖啡茶饮」。
    await tester.enterText(
      find.byKey(const Key('category_icon_search_field')),
      '咖啡',
    );
    await tester.pump();
    expect(
      find.byKey(const Key('category_icon_chip_local_cafe')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('category_icon_chip_restaurant')),
      findsNothing,
      reason: '搜索应过滤目录',
    );
    await tester.tap(find.byKey(const Key('category_icon_chip_local_cafe')));
    await tester.pump();

    // 预设色板选择。
    await tester.ensureVisible(
      find.byKey(const Key('category_palette_swatch_#A799F5')),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('category_palette_swatch_#A799F5')));
    await tester.pump();

    await tester.ensureVisible(find.byKey(const Key('category_save_button')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('category_save_button')));
    await pumpUntil(
      tester,
      () => env.controller.activeCategories.any((c) => c.name == '宠物开销'),
    );

    final created = env.controller.activeCategories.firstWhere(
      (c) => c.name == '宠物开销',
    );
    expect(created.icon, 'local_cafe');
    expect(created.colorHex, '#A799F5');
    expect(created.parentId, isNull);
  });

  testWidgets('自定义颜色：非法输入拦截、合法输入规范化落库', (tester) async {
    final env = await createEnv(tester);
    tearDownEnv(
      tester,
      controller: env.controller,
      manager: env.manager,
      dir: env.dir,
    );

    await pumpCategoriesPage(tester, env.controller);
    await tester.tap(find.byKey(const Key('categories_add_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.enterText(
      find.byKey(const Key('category_name_field')),
      '旅行基金',
    );
    await tester.ensureVisible(
      find.byKey(const Key('category_custom_color_field')),
    );
    await tester.pump();

    // 非法输入：即时提示 + 保存拦截。
    await tester.enterText(
      find.byKey(const Key('category_custom_color_field')),
      '#12',
    );
    await tester.pump();
    expect(find.textContaining('颜色格式需为'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('category_save_button')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('category_save_button')));
    await tester.pump();
    expect(
      env.controller.activeCategories.any((c) => c.name == '旅行基金'),
      isFalse,
      reason: '非法颜色不得落库',
    );

    // 合法输入：无 # 前缀的小写 hex 规范化为大写后保存。
    await tester.enterText(
      find.byKey(const Key('category_custom_color_field')),
      '1234ab',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('category_save_button')));
    await pumpUntil(
      tester,
      () => env.controller.activeCategories.any((c) => c.name == '旅行基金'),
    );
    final created = env.controller.activeCategories.firstWhere(
      (c) => c.name == '旅行基金',
    );
    expect(created.colorHex, '#1234AB');
    expect(created.icon, kDefaultCategoryIconKey, reason: '未选图标用通用默认');
  });

  testWidgets('新增二级：预填父级图标与颜色，保存后与父级独立', (tester) async {
    final env = await createEnv(tester);
    tearDownEnv(
      tester,
      controller: env.controller,
      manager: env.manager,
      dir: env.dir,
    );

    await pumpCategoriesPage(tester, env.controller);

    // 种子一级「餐饮美食」（restaurant / #FFC233）：点其快捷 + 新增子分类。
    final foodParent = env.controller
        .topCategoriesForTxType(CategoryTxType.expense)
        .firstWhere((c) => c.name == '餐饮美食');
    expect(foodParent.icon, 'restaurant');
    expect(foodParent.colorHex, '#FFC233');

    await tester.tap(find.byTooltip('添加子分类').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // 预填父级外观（初值语义）：预览条应显示父级图标名与颜色。
    expect(
      find.text('预览 · 餐饮美食 · #FFC233'),
      findsOneWidget,
      reason: '二级创建应预填父级图标与颜色',
    );

    await tester.enterText(
      find.byKey(const Key('category_name_field')),
      '周末聚餐',
    );
    await tester.ensureVisible(find.byKey(const Key('category_save_button')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('category_save_button')));
    await pumpUntil(
      tester,
      () => env.controller.activeCategories.any((c) => c.name == '周末聚餐'),
    );

    final child = env.controller.activeCategories.firstWhere(
      (c) => c.name == '周末聚餐',
    );
    expect(child.parentId, foodParent.id);
    expect(child.icon, 'restaurant', reason: '应预填父级图标');
    expect(child.colorHex, '#FFC233', reason: '应预填父级颜色');

    // 独立编辑二级外观后，父级不受影响（两级外观完全独立）。
    await env.controller.updateCategory(
      child.id,
      icon: 'movie',
      colorHex: '#A799F5',
    );
    final childAfter = env.controller.categoryById(child.id)!;
    final parentAfter = env.controller.categoryById(foodParent.id)!;
    expect(childAfter.icon, 'movie');
    expect(childAfter.colorHex, '#A799F5');
    expect(parentAfter.icon, 'restaurant');
    expect(parentAfter.colorHex, '#FFC233');
  });

  testWidgets('切换上级：未手动调整跟随预填，手动调整后保持', (tester) async {
    final env = await createEnv(tester);
    tearDownEnv(
      tester,
      controller: env.controller,
      manager: env.manager,
      dir: env.dir,
    );

    await pumpCategoriesPage(tester, env.controller);
    final tops = env.controller.topCategoriesForTxType(CategoryTxType.expense);
    final transport = tops.firstWhere((c) => c.name == '交通出行');
    final food = tops.firstWhere((c) => c.name == '餐饮美食');

    await tester.tap(find.byTooltip('添加子分类').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // 当前预填父级为「餐饮美食」：切换上级到「交通出行」，外观应跟随预填。
    await tester.tap(find.text('归入「餐饮美食」下'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('归入「交通出行」下'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(
      find.text('预览 · 地铁公交 · ${transport.colorHex}'),
      findsOneWidget,
      reason: '未手动调整外观时切换上级应重填父级初值',
    );

    // 手动调整图标后再切换上级：图标保持手动选择。
    await tester.enterText(
      find.byKey(const Key('category_icon_search_field')),
      '电影',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('category_icon_chip_movie')));
    await tester.pump();
    await tester.tap(find.text('归入「交通出行」下'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('归入「餐饮美食」下'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.enterText(
      find.byKey(const Key('category_name_field')),
      '带娃出行',
    );
    await tester.ensureVisible(find.byKey(const Key('category_save_button')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('category_save_button')));
    await pumpUntil(
      tester,
      () => env.controller.activeCategories.any((c) => c.name == '带娃出行'),
    );

    final created = env.controller.activeCategories.firstWhere(
      (c) => c.name == '带娃出行',
    );
    expect(created.parentId, food.id);
    expect(created.icon, 'movie', reason: '手动选过的图标不得被预填覆盖');
    expect(created.colorHex, transport.colorHex, reason: '未手动调整的颜色保持上一次父级预填');
  });

  testWidgets('记账后明细/统计/筛选一致且两级外观独立', (tester) async {
    final env = await createEnv(tester);
    tearDownEnv(
      tester,
      controller: env.controller,
      manager: env.manager,
      dir: env.dir,
    );

    final c = env.controller;
    final parent = c.topCategoriesForTxType(CategoryTxType.expense).first;
    final childId = await c.createCategory(
      name: '猫粮',
      txType: CategoryTxType.expense,
      icon: 'pets',
      colorHex: '#123ABC',
      parentId: parent.id,
    );
    // 两级颜色刻意不同：验证展示取二级自身外观，而非继承一级。
    expect(parent.colorHex, isNot('#123ABC'));

    final txId = await c.createTransaction(
      accountId: c.activeAccounts.first.id,
      txType: CategoryTxType.expense,
      amount: 12345,
      occurredAtMs: DateTime.now().millisecondsSinceEpoch,
      categoryId: childId,
      note: '进口粮',
    );

    // 明细/统计共用视图：携带二级自身图标/颜色 + 两级名称。
    final now = DateTime.now();
    final views = c.transactionViewsForMonth(now.year, now.month);
    final view = views.firstWhere((v) => v.row.id == txId);
    expect(view.categoryName, '${parent.name} · 猫粮');
    expect(view.parentCategoryName, parent.name);
    expect(view.leafCategoryName, '猫粮');
    expect(view.categoryIcon, 'pets');
    expect(view.categoryColorHex, '#123ABC');

    // 筛选：按分类与关键词都能命中同一笔。
    expect(
      c.buildTransactionViews(categoryId: childId).map((v) => v.row.id),
      contains(txId),
    );
    expect(
      c.buildTransactionViews(searchQuery: '进口粮').map((v) => v.row.id),
      contains(txId),
    );

    // 明细行渲染：图标盒颜色 = 集中解析的二级颜色，标题为两级名。
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTreazureMaterialTheme(TreazureTheme.light),
        home: Scaffold(
          body: TreazureTransactionRow(
            item: view,
            readOnly: false,
            privacyMasked: false,
            actorName: '我',
          ),
        ),
      ),
    );
    await tester.pump();
    final iconBox = tester.widget<Container>(
      find.byKey(Key('tx_row_icon_$txId')),
    );
    expect(
      (iconBox.decoration as BoxDecoration).color,
      categoryCandyColor('#123ABC', 'pets'),
    );
    expect(find.text('${parent.name}·猫粮'), findsOneWidget);
  });

  testWidgets('重启回显：文件库重开后分类外观与账单视图恢复', (tester) async {
    final env = await createEnv(tester);

    // 第一段会话：建二级分类 + 记账。
    final c1 = env.controller;
    final parent = c1.topCategoriesForTxType(CategoryTxType.expense).first;
    final childId = await c1.createCategory(
      name: '重启猫粮',
      txType: CategoryTxType.expense,
      icon: 'fitness_center',
      colorHex: '#0A1B2C',
      parentId: parent.id,
    );
    final txId = await c1.createTransaction(
      accountId: c1.activeAccounts.first.id,
      txType: CategoryTxType.expense,
      amount: 6789,
      occurredAtMs: DateTime.now().millisecondsSinceEpoch,
      categoryId: childId,
      note: '重启前',
    );
    c1.dispose();
    await env.manager.closeAll();

    // 第二段会话：全新管理器与控制器（同一 session 存储 = 同一设备重启）。
    final tokenStore2 = PersistentSyncTokenStore(env.storage);
    final manager2 = _FileDbManager(env.dir);
    final engine2 = SyncEngine(
      api: _NoopSyncApi(),
      databases: LocalDatabaseProvider(manager2),
      openRegistry: manager2.openRegistry,
      log: LocalStructuredLog(Directory('${env.dir.path}/logs')),
      deviceId: 'dev-cat-ui',
    );
    final c2 = TreazureController(
      sessionStorage: env.storage,
      tokenStore: tokenStore2,
      dbManager: manager2,
      syncApi: _NoopSyncApi(),
      authBookApi: _NoopAuthApi(),
      syncEngine: engine2,
      log: LocalStructuredLog(Directory('${env.dir.path}/logs')),
      bookFileProvider: (u, b) async => manager2.bookFile(u, b),
      previewFileProvider: (u, b) async =>
          File('${env.dir.path}/$u-$b-preview.sqlite'),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      c2.dispose();
      await manager2.closeAll();
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });

    await tester.runAsync(() async {
      await c2.initialize(autoSync: false);
    });

    final restored = c2.categoryById(childId);
    expect(restored, isNotNull, reason: '重启后二级分类应恢复');
    expect(restored!.icon, 'fitness_center');
    expect(restored.colorHex, '#0A1B2C');
    expect(restored.parentId, parent.id);

    final now = DateTime.now();
    final views = c2.transactionViewsForMonth(now.year, now.month);
    final view = views.firstWhere((v) => v.row.id == txId);
    expect(view.categoryIcon, 'fitness_center');
    expect(view.categoryColorHex, '#0A1B2C');
    expect(view.leafCategoryName, '重启猫粮');

    // 重启后分类管理页回显二级分类。
    await pumpCategoriesPage(tester, c2);
    expect(find.text('重启猫粮'), findsOneWidget);
  });
  testWidgets('隔离视觉通道（390×869）：分类管理页与共用外观选择器（SHARE-32）', (tester) async {
    tester.view.physicalSize = const Size(390, 869);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final env = await tester.runAsync(buildVisualCaptureController);
    if (env == null) fail('init failed');
    addTearDown(() async {
      await tester.runAsync(() async {
        env.controller.dispose();
        await env.manager.closeAll();
      });
      if (env.dir.existsSync()) env.dir.deleteSync(recursive: true);
    });
    await tester.runAsync(() async {
      await env.controller.createBook(
        name: '日常手账',
        currency: 'CNY',
        defaultAccountName: '微信钱包',
        initialBalanceMinorUnits: 100000,
        autoSync: false,
      );
    });

    const boundaryKey = Key('visual_capture_category_boundary');
    await tester.pumpWidget(
      buildVisualCaptureApp(
        boundaryKey: boundaryKey,
        fontStatus: fontStatus,
        home: CategoriesPage(controller: env.controller),
      ),
    );
    await tester.pump(const Duration(milliseconds: 280));

    // 1) 分类管理页：一级卡图标为修正后的正确字形。
    expect(find.text('二级分类管理'), findsOneWidget);
    var outFile = await captureVisualPngIfEnabled(
      tester,
      boundaryKey: boundaryKey,
      fileName: 'share32_categories_page_390x869.png',
    );
    if (kVisualCaptureEnabled) {
      expect(outFile, isNotNull);
      debugPrint('[visual_capture] wrote ${outFile!.path}');
    }

    // 2) 二级编辑抽屉：预填父级外观。
    await tester.tap(find.byTooltip('添加子分类').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byKey(const Key('category_appearance_picker')), findsOneWidget);
    outFile = await captureVisualPngIfEnabled(
      tester,
      boundaryKey: boundaryKey,
      fileName: 'share32_category_editor_subprefill_390x869.png',
    );
    if (kVisualCaptureEnabled) {
      expect(outFile, isNotNull);
      debugPrint('[visual_capture] wrote ${outFile!.path}');
    }

    // 关闭抽屉后打开一级新增：搜索目录 + 色板 + 自定义色。
    await tester.tapAt(const Offset(195, 30));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.byKey(const Key('categories_add_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byKey(const Key('category_icon_search_field')), findsOneWidget);
    outFile = await captureVisualPngIfEnabled(
      tester,
      boundaryKey: boundaryKey,
      fileName: 'share32_category_editor_390x869.png',
    );
    if (kVisualCaptureEnabled) {
      expect(outFile, isNotNull);
      debugPrint('[visual_capture] wrote ${outFile!.path}');
    }

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

// ---------------------------------------------------------------------------
// 测试基础设施：隔离文件库管理器 + 零调用同步/认证假件
// ---------------------------------------------------------------------------

class _FileDbManager extends LocalDatabaseManager {
  _FileDbManager(this.rootDir);

  final Directory rootDir;
  final Map<String, AppDatabase> _books = {};
  final Map<String, RegistryDatabase> _regs = {};

  File bookFile(String userId, String bookId) =>
      File('${rootDir.path}/treazure_${userId}__b_$bookId.sqlite');

  @override
  Future<AppDatabase> openBook(
    String userId,
    String bookId, {
    bool readOnly = false,
  }) async {
    final key = '$userId/$bookId/${readOnly ? 'ro' : 'rw'}';
    final existing = _books[key];
    if (existing != null) return existing;
    final file = bookFile(userId, bookId);
    if (!await file.parent.exists()) await file.parent.create(recursive: true);
    final db = AppDatabase(NativeDatabase(file));
    _books[key] = db;
    return db;
  }

  @override
  Future<RegistryDatabase> openRegistry(String userId) async {
    return _regs.putIfAbsent(
      userId,
      () => RegistryDatabase(
        NativeDatabase(
          File('${rootDir.path}/treazure_${userId}_registry.sqlite'),
        ),
      ),
    );
  }

  @override
  Future<void> closeBook(String userId, String bookId) async {
    final keys = _books.keys
        .where((k) => k.startsWith('$userId/$bookId/'))
        .toList();
    for (final k in keys) {
      await _books.remove(k)?.close();
    }
  }

  @override
  Future<void> closeAllForUser(String userId) async {
    final keys = _books.keys.where((k) => k.startsWith('$userId/')).toList();
    for (final k in keys) {
      await _books.remove(k)?.close();
    }
    await _regs.remove(userId)?.close();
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

/// 零同步/零认证：本测试全部 autoSync=false，任何调用都应立即失败暴露问题。
class _NoopSyncApi extends Fake implements SyncApi {}

class _NoopAuthApi extends Fake implements AuthBookApi {}

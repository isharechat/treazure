import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:treazure/app/treazure_controller.dart';
import 'package:treazure/core/logging/structured_log.dart';
import 'package:treazure/data/local/app_database.dart';
import 'package:treazure/data/local/connection/connection_manager.dart';
import 'package:treazure/data/local/registry_database.dart';
import 'package:treazure/data/local/session_storage.dart';
import 'package:treazure/data/sync/sync_engine.dart';
import 'package:treazure/domain/sync/auth_models.dart';
import 'package:treazure/domain/sync/sync_api.dart';
import 'package:treazure/domain/sync/sync_models.dart';
import 'package:treazure/ui/theme/treazure_theme.dart';

/// 隔离视觉截图环境开关（默认关闭；常规 `flutter test` 不写任何 PNG 文件）。
const bool kVisualCaptureEnabled = bool.fromEnvironment(
  'TREAZURE_CAPTURE_SHOTS',
);

/// 隔离视觉截图输出目录（默认位于 gitignore 的 `app/build/visual_capture`）。
const String kVisualCaptureDir = String.fromEnvironment(
  'TREAZURE_CAPTURE_DIR',
  defaultValue: 'build/visual_capture',
);

/// 可选自定义字体路径（`.ttf`/`.otf`，覆盖默认系统字体探测）。
const String kVisualCaptureFontPath = String.fromEnvironment(
  'TREAZURE_CAPTURE_FONT',
);

const String kVisualCaptureFontFamily = 'TreazureVisualCaptureFont';

class VisualCaptureFontStatus {
  const VisualCaptureFontStatus({
    required this.textFontFamily,
    required this.textFontSource,
    required this.materialIconsLoaded,
  });

  final String? textFontFamily;
  final String? textFontSource;
  final bool materialIconsLoaded;
}

class _NoopSyncApi implements SyncApi {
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

class _NoopAuthApi implements AuthBookApi {
  @override
  Future<AcceptInviteResult> acceptInvite(String code) =>
      throw UnimplementedError();

  @override
  Future<void> acceptTransfer({
    required String bookId,
    required String requestId,
  }) => throw UnimplementedError();

  @override
  Future<void> cancelTransfer({
    required String bookId,
    required String requestId,
  }) => throw UnimplementedError();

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
  }) => throw UnimplementedError();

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

class VisualMemDbManager extends LocalDatabaseManager {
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
  Future<void> closeBook(String userId, String bookId) async {}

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

/// 构建全内存、零真实数据库访问的合成账本控制器。
Future<
  ({TreazureController controller, VisualMemDbManager manager, Directory dir})
>
buildVisualCaptureController() async {
  final dir = Directory.systemTemp.createTempSync('treazure_visual_capture_');
  final storage = InMemorySessionStorage();
  await storage.save(const SessionSnapshot(deviceId: 'dev-visual-capture'));
  final tokenStore = PersistentSyncTokenStore(storage);
  final manager = VisualMemDbManager();
  final log = LocalStructuredLog(Directory('${dir.path}/logs'));
  final syncApi = _NoopSyncApi();
  final authApi = _NoopAuthApi();
  final engine = SyncEngine(
    api: syncApi,
    databases: LocalDatabaseProvider(manager),
    openRegistry: manager.openRegistry,
    log: log,
    deviceId: 'dev-visual-capture',
  );
  final controller = TreazureController(
    sessionStorage: storage,
    tokenStore: tokenStore,
    dbManager: manager,
    syncApi: syncApi,
    authBookApi: authApi,
    syncEngine: engine,
    log: log,
    bookFileProvider: (u, b) async => File('${dir.path}/$u-$b.sqlite'),
    previewFileProvider: (u, b) async =>
        File('${dir.path}/$u-$b-preview.sqlite'),
  );
  await controller.initialize(autoSync: false);
  return (controller: controller, manager: manager, dir: dir);
}

/// 仅在开启截图模式时尝试加载本机 CJK 字体与 Flutter SDK MaterialIcons 字体。
///
/// 若当前测试机未找到可读字体文件，则安全回退到 `flutter_tester` 默认字体，不抛错。
Future<VisualCaptureFontStatus> loadVisualCaptureFonts() async {
  if (!kVisualCaptureEnabled) {
    return const VisualCaptureFontStatus(
      textFontFamily: null,
      textFontSource: null,
      materialIconsLoaded: false,
    );
  }
  TestWidgetsFlutterBinding.ensureInitialized();

  String? loadedFamily;
  String? loadedSource;
  final textCandidates = <String>[
    if (kVisualCaptureFontPath.isNotEmpty) kVisualCaptureFontPath,
    '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
    '/Library/Fonts/Arial Unicode.ttf',
    '/System/Library/Fonts/Hiragino Sans GB.ttc',
    '/System/Library/Fonts/PingFang.ttc',
  ];

  for (final path in textCandidates) {
    final file = File(path);
    if (!file.existsSync()) continue;
    try {
      final bytes = await file.readAsBytes();
      final loader = FontLoader(kVisualCaptureFontFamily)
        ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
      await loader.load();
      loadedFamily = kVisualCaptureFontFamily;
      loadedSource = path;
      break;
    } on Object {
      // 某些 .ttc 字体集合在软件引擎中不可直接加载，继续尝试下一个候选字体。
    }
  }

  var iconsLoaded = false;
  final iconCandidates = <String>[
    if (Platform.environment['FLUTTER_ROOT'] != null)
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ..._inferFlutterIconFontPaths(),
  ];

  for (final path in iconCandidates) {
    final file = File(path);
    if (!file.existsSync()) continue;
    try {
      final bytes = await file.readAsBytes();
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
      await loader.load();
      iconsLoaded = true;
      break;
    } on Object {
      // 忽略不可读候选，继续兜底。
    }
  }

  return VisualCaptureFontStatus(
    textFontFamily: loadedFamily,
    textFontSource: loadedSource,
    materialIconsLoaded: iconsLoaded,
  );
}

List<String> _inferFlutterIconFontPaths() {
  try {
    final exe = File(Platform.resolvedExecutable);
    var dir = exe.parent;
    for (var i = 0; i < 6; i++) {
      final candidate =
          '${dir.path}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
      if (File(candidate).existsSync()) {
        return [candidate];
      }
      if (dir.parent.path == dir.path) break;
      dir = dir.parent;
    }
  } on Object {
    // 忽略路径推断异常。
  }
  return const [];
}

Widget buildVisualCaptureApp({
  required Key boundaryKey,
  required Widget home,
  required VisualCaptureFontStatus fontStatus,
}) {
  final baseTheme = buildTreazureMaterialTheme(TreazureTheme.light);
  final family = fontStatus.textFontFamily;
  final effectiveTheme = family == null
      ? baseTheme
      : baseTheme.copyWith(
          textTheme: baseTheme.textTheme.apply(fontFamily: family),
        );

  return RepaintBoundary(
    key: boundaryKey,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: effectiveTheme,
      builder: (context, child) {
        if (family == null || child == null) {
          return child ?? const SizedBox.shrink();
        }
        return DefaultTextStyle.merge(
          style: TextStyle(fontFamily: family, fontFamilyFallback: [family]),
          child: child,
        );
      },
      home: home,
    ),
  );
}

/// 将指定 `RepaintBoundary` 渲染为 390×869 PNG 并写入隔离输出目录。
///
/// 仅在 `kVisualCaptureEnabled == true` 时写入磁盘；默认测试运行完全不产生文件。
Future<File?> captureVisualPngIfEnabled(
  WidgetTester tester, {
  required Key boundaryKey,
  required String fileName,
  double pixelRatio = 1.0,
}) async {
  if (!kVisualCaptureEnabled) return null;

  final officialAssets = find.byWidgetPredicate(
    (widget) =>
        widget is Image &&
        widget.image is AssetImage &&
        (widget.image as AssetImage).assetName.startsWith(
          'assets/theme/official/',
        ),
  );
  await tester.runAsync(() async {
    for (final element in officialAssets.evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pump();
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(boundaryKey),
  );
  return tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    try {
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) {
        throw StateError('无法编码 PNG：$fileName');
      }
      final outDir = Directory(kVisualCaptureDir);
      if (!outDir.existsSync()) {
        outDir.createSync(recursive: true);
      }
      final outFile = File('${outDir.path}/$fileName');
      await outFile.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
      return outFile;
    } finally {
      image.dispose();
    }
  });
}

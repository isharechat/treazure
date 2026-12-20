import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app/treazure_controller.dart';
import 'core/background_trim.dart';
import 'core/memory_probe.dart';
import 'ui/pages/main_shell_page.dart';
import 'ui/theme/treazure_theme.dart';
import 'ui/widgets/treazure_plugins.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TreazureApp());
}

class TreazureApp extends StatefulWidget {
  const TreazureApp({super.key, this.controller});

  /// 允许测试注入已构造好的控制器；生产入口自动创建默认装配实例。
  final TreazureController? controller;

  @override
  State<TreazureApp> createState() => _TreazureAppState();
}

class _TreazureAppState extends State<TreazureApp> with WidgetsBindingObserver {
  static final ThemeData _lightTheme = buildTreazureMaterialTheme(
    TreazureTheme.light,
  );
  static final ThemeData _darkTheme = buildTreazureMaterialTheme(
    TreazureTheme.dark,
  );

  TreazureController? _controller;
  bool _ownsController = false;
  Object? _bootError;
  Timer? _backgroundTrim;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.controller != null && widget.controller!.initialized) {
      _controller = widget.controller;
    } else {
      _initController();
    }
  }

  Future<void> _initController() async {
    try {
      if (widget.controller != null) {
        _controller = widget.controller;
        if (!_controller!.initialized) {
          await _controller!.initialize(autoSync: false);
        }
      } else {
        _ownsController = true;
        final ctrl = await TreazureController.createDefault();
        await ctrl.initialize();
        _controller = ctrl;
      }
      MemoryProbe.instance.install(dartReport: _residentReport);
      if (mounted) setState(() {});
    } on Object catch (e) {
      if (mounted) setState(() => _bootError = e);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _backgroundTrim?.cancel();
    if (state == AppLifecycleState.paused) {
      MemoryProbe.instance.emit('paused-before-trim');
      _trimTransientCaches();
      MemoryProbe.instance.emit('paused-after-trim');
      _backgroundTrim = Timer(const Duration(seconds: 8), () {
        releaseUnusedNativePages();
        MemoryProbe.instance.emit('paused-after-mallopt');
      });
    } else if (state == AppLifecycleState.resumed) {
      MemoryProbe.instance.emit('resumed');
      final ctrl = _controller;
      if (ctrl != null && ctrl.initialized) {
        unawaited(ctrl.onAppForeground());
      }
    }
  }

  @override
  void didHaveMemoryPressure() => _trimTransientCaches();

  /// 诊断包专用：把 Dart 侧常驻结构计数一并打点，便于与映射级数字对齐。
  Map<String, Object?> _residentReport() {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.initialized) return const {'dart': 'booting'};
    final cache = PaintingBinding.instance.imageCache;
    return <String, Object?>{
      'dart_tx': ctrl.activeTransactions.length,
      'dart_acct': ctrl.accounts.length,
      'dart_cat': ctrl.categories.length,
      'dart_img_bytes': cache.currentSizeBytes,
      'dart_img_live': cache.liveImageCount,
    };
  }

  void _trimTransientCaches() {
    _controller?.trimTransientCaches();
    // Keep live image listeners and the widget tree (including pending input).
    // Only discard evictable image data; visible assets reconstruct on demand.
    PaintingBinding.instance.imageCache.clear();
  }

  @override
  void dispose() {
    _backgroundTrim?.cancel();
    MemoryProbe.instance.dispose();
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsController) {
      _controller?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    if (_bootError != null) {
      return MaterialApp(
        title: 'Treazure',
        scrollBehavior: const TreazureScrollBehavior(),
        theme: _lightTheme,
        darkTheme: _darkTheme,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('启动本地记账环境时遇到问题：$_bootError'),
            ),
          ),
        ),
      );
    }

    if (ctrl == null) {
      return MaterialApp(
        title: 'Treazure',
        scrollBehavior: const TreazureScrollBehavior(),
        theme: _lightTheme,
        darkTheme: _darkTheme,
        home: const Scaffold(
          body: TreazureLoadingView(message: '正在翻开手账…'),
        ),
      );
    }

    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ctrl.themeModeListenable,
      builder: (context, mode, child) {
        return MaterialApp(
          title: 'Treazure',
          scrollBehavior: const TreazureScrollBehavior(),
          theme: _lightTheme,
          darkTheme: _darkTheme,
          themeMode: mode,
          home: child,
        );
      },
      child: MainShellPage(controller: ctrl),
    );
  }
}

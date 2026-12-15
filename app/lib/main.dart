import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app/treazure_controller.dart';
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
      if (mounted) setState(() {});
    } on Object catch (e) {
      if (mounted) setState(() => _bootError = e);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final ctrl = _controller;
      if (ctrl != null && ctrl.initialized) {
        unawaited(ctrl.onAppForeground());
      }
    }
  }

  @override
  void dispose() {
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

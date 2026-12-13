import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const TreazureApp());
}

/// 应用外壳。数据层与同步引擎由后续 issue 接入，本层不直接触碰数据库。
class TreazureApp extends StatelessWidget {
  const TreazureApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Treazure',
      theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.teal)),
      home: const LedgerShellPage(),
    );
  }
}

/// 账本外壳页：占位，等待记账动线与同步状态接入。
class LedgerShellPage extends StatelessWidget {
  const LedgerShellPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Treazure')),
      body: const Center(child: Text('本地数据层已就绪')),
    );
  }
}

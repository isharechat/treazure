import 'package:flutter_test/flutter_test.dart';
import 'package:treazure/main.dart';

void main() {
  testWidgets('应用外壳可启动', (tester) async {
    await tester.pumpWidget(const TreazureApp());
    expect(find.text('Treazure'), findsOneWidget);
    expect(find.text('本地数据层已就绪'), findsOneWidget);
  });
}

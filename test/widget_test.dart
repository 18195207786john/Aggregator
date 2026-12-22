import 'package:flutter_test/flutter_test.dart';
import 'package:aggregator_app/main.dart';

void main() {
  testWidgets('AggregatorApp renders navigation tabs', (WidgetTester tester) async {
    await tester.pumpWidget(const AggregatorApp());
    expect(find.text('Aggregator'), findsOneWidget);
    expect(find.text('订阅源'), findsOneWidget);
    expect(find.text('节点池'), findsOneWidget);
    expect(find.text('导出'), findsOneWidget);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:feild_activity/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const FieldActivityApp());
    expect(find.byType(FieldActivityApp), findsOneWidget);
  });
}

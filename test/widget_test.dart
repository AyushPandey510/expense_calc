import 'package:flutter_test/flutter_test.dart';
import 'package:expense_calc/main.dart';

void main() {
  testWidgets('App renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(const ExpenseCalcApp());
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsWidgets);
  });
}

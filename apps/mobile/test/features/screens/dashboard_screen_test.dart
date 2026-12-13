import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/app/shell_scaffold.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/seed.dart';

void main() {
  testWidgets('empty month shows guidance and an add button', (tester) async {
    await tester.pumpHouseKeeper();
    expect(find.text('0 ₫'), findsOneWidget);
    expect(find.text('Chưa đặt ngân sách'), findsOneWidget);
    expect(find.text('Thêm khoản chi'), findsOneWidget);
  });

  testWidgets('totals and categories match the SQL sums', (tester) async {
    await tester.pumpHouseKeeper(seed: seedDecember);
    // 80.000 + 1.286.000 + 2.000.000 + 1.180.000 + 350.000 (income excluded)
    expect(find.text('4.896.000 ₫'), findsOneWidget);
    expect(find.text('Ngân sách 15.000.000 ₫'), findsOneWidget);
    expect(find.text('33% ngân sách'), findsOneWidget);
    expect(find.text('Còn 19 ngày'), findsOneWidget);
    expect(find.text('Chi tiêu tháng 12'), findsOneWidget);
    // Category card: largest first (Giáo dục 2.000.000 > Ăn uống 1.636.000).
    final edu = tester.getTopLeft(find.text('Giáo dục')).dy;
    final food = tester.getTopLeft(find.text('Ăn uống')).dy;
    expect(edu, lessThan(food));
    expect(find.text('1.636.000 ₫'), findsOneWidget); // Ăn uống
  });

  testWidgets('golden: dashboard with data (mockup 1)', (tester) async {
    await tester.pumpHouseKeeper(seed: seedDecember);
    await expectLater(
      find.byType(ShellScaffold),
      matchesGoldenFile('goldens/dashboard.png'),
    );
  });
}

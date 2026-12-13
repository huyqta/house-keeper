import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/core/widgets/hk_bottom_nav.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  Future<void> openMore(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: find.byType(HkBottomNav),
        matching: find.text('Thêm'),
      ),
    );
    await tester.settleDb();
  }

  testWidgets('set a category budget with "6 triệu" → dashboard uses it', (
    tester,
  ) async {
    await tester.pumpHouseKeeper();
    await openMore(tester);
    await tester.tap(find.text('Danh mục & ngân sách'));
    await tester.settleDb();
    await tester.tap(find.text('Ăn uống'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('budget-input')), '6 triệu');
    await tester.tap(find.widgetWithText(TextButton, 'Lưu'));
    await tester.settleDb();
    expect(find.text('6.000.000 ₫/tháng'), findsOneWidget);

    await tester.tap(find.byTooltip('Quay lại'));
    await tester.settleDb();
    await tester.tap(
      find.descendant(
        of: find.byType(HkBottomNav),
        matching: find.text('Tổng quan'),
      ),
    );
    await tester.settleDb();
    expect(find.text('Ngân sách 6.000.000 ₫'), findsOneWidget);
    expect(find.text('0% ngân sách'), findsOneWidget);
  });

  testWidgets('rename household and member', (tester) async {
    await tester.pumpHouseKeeper();
    await openMore(tester);
    await tester.tap(find.text('Hộ gia đình'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Nhà Nguyễn');
    await tester.enterText(fields.at(1), 'Minh');
    await tester.tap(find.widgetWithText(TextButton, 'Lưu'));
    await tester.settleDb();
    expect(find.text('Nhà Nguyễn · Minh'), findsOneWidget);
  });

  testWidgets('unavailable features are disabled, not broken', (tester) async {
    await tester.pumpHouseKeeper();
    await openMore(tester);
    final tile = tester.widget<ListTile>(
      find.ancestor(
        of: find.text('Nhập từ Zalo'),
        matching: find.byType(ListTile),
      ),
    );
    expect(tile.enabled, isFalse);
    await tester.scrollUntilVisible(
      find.textContaining('Dữ liệu và tài khoản'),
      200,
    );
    expect(
      find.textContaining('Dữ liệu và tài khoản đang được lưu trên máy này'),
      findsOneWidget,
    );
  });
}

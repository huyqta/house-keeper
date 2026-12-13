import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/app/shell_scaffold.dart';
import 'package:housekeeper/core/widgets/hk_bottom_nav.dart';
import 'package:housekeeper/core/widgets/hk_filter_chip.dart';
import 'package:housekeeper/features/ledger/presentation/entry_form_screen.dart';
import 'package:housekeeper/features/ledger/presentation/ledger_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/seed.dart';

Future<void> _openLedger(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(HkBottomNav),
      matching: find.text('Sổ ghi'),
    ),
  );
  await tester.settleDb();
}

void main() {
  testWidgets('add an expense with "350k" → appears in ledger and dashboard', (
    tester,
  ) async {
    await tester.pumpHouseKeeper();
    await tester.tap(find.bySemanticsLabel('Thêm bản ghi'));
    await tester.settleDb();
    await tester.tap(find.byKey(const Key('capture-manual')));
    await tester.settleDb();

    await tester.enterText(find.byKey(const Key('entry-amount')), '350k');
    await tester.pump();
    expect(find.text('= 350.000 ₫'), findsOneWidget, reason: 'live preview');
    await tester.enterText(find.byKey(const Key('entry-title')), 'Đi chợ');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Ăn uống'));
    await tester.pump();
    await tester.tap(find.text('Lưu'));
    await tester.settleDb();

    expect(find.byType(EntryFormScreen), findsNothing);
    expect(find.text('350.000 ₫'), findsWidgets, reason: 'dashboard total');

    await _openLedger(tester);
    expect(find.text('Đi chợ'), findsOneWidget);
    expect(find.text('−350.000'), findsOneWidget);
    expect(find.text('Ăn uống · Tôi · văn bản'), findsOneWidget);
    expect(find.text('Hôm nay, 12/12'), findsOneWidget);
  });

  testWidgets('validation: invalid amount and empty title are rejected', (
    tester,
  ) async {
    await tester.pumpHouseKeeper();
    await tester.tap(find.bySemanticsLabel('Thêm bản ghi'));
    await tester.settleDb();
    await tester.tap(find.byKey(const Key('capture-manual')));
    await tester.settleDb();
    await tester.enterText(find.byKey(const Key('entry-amount')), 'abc');
    await tester.tap(find.text('Lưu'));
    await tester.settleDb();
    expect(find.text('Số tiền chưa hợp lệ'), findsOneWidget);
    expect(find.text('Nhập nội dung'), findsOneWidget);
    expect(find.byType(EntryFormScreen), findsOneWidget);
  });

  testWidgets('income entry shows + and income categories only', (
    tester,
  ) async {
    await tester.pumpHouseKeeper();
    await tester.tap(find.bySemanticsLabel('Thêm bản ghi'));
    await tester.settleDb();
    await tester.tap(find.byKey(const Key('capture-manual')));
    await tester.settleDb();
    await tester.tap(find.text('Khoản thu'));
    await tester.pump();
    expect(find.widgetWithText(ChoiceChip, 'Ăn uống'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Lương'));
    await tester.enterText(find.byKey(const Key('entry-amount')), '16 triệu');
    await tester.enterText(find.byKey(const Key('entry-title')), 'Lương');
    await tester.tap(find.text('Lưu'));
    await tester.settleDb();
    await _openLedger(tester);
    expect(find.text('+16.000.000'), findsOneWidget);
    expect(find.text('Chi 0 ₫ · Thu 16.000.000 ₫'), findsOneWidget);
  });

  testWidgets('ledger groups by day, filters, and switches month', (
    tester,
  ) async {
    await tester.pumpHouseKeeper(seed: seedDecember);
    await _openLedger(tester);
    expect(find.text('Tháng 12/2026'), findsOneWidget);
    expect(find.text('Chi 4.896.000 ₫ · Thu 16.000.000 ₫'), findsOneWidget);
    expect(find.text('Hôm nay, 12/12'), findsOneWidget);
    expect(find.text('Hôm qua, 11/12'), findsOneWidget);
    expect(find.text('10/12'), findsOneWidget);

    await tester.tap(find.widgetWithText(HkFilterChip, 'Thu'));
    await tester.settleDb();
    expect(find.text('Lương tháng 12'), findsOneWidget);
    expect(find.text('Đi chợ'), findsNothing);

    await tester.tap(find.text('Tất cả'));
    await tester.settleDb();
    await tester.tap(find.byTooltip('Tháng trước'));
    await tester.settleDb();
    expect(find.text('Tháng 11/2026'), findsOneWidget);
    expect(find.text('Chưa có bản ghi nào trong tháng này.'), findsOneWidget);
  });

  testWidgets('search narrows the list', (tester) async {
    await tester.pumpHouseKeeper(seed: seedDecember);
    await _openLedger(tester);
    await tester.tap(find.byTooltip('Tìm kiếm'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'xăng');
    await tester.settleDb();
    expect(find.text('Đổ xăng'), findsOneWidget);
    expect(find.text('Đi chợ'), findsNothing);
  });

  testWidgets('edit and delete an entry', (tester) async {
    await tester.pumpHouseKeeper(seed: seedDecember);
    await _openLedger(tester);
    await tester.tap(find.text('Đổ xăng'));
    await tester.settleDb();
    expect(find.text('Sửa bản ghi'), findsOneWidget);
    expect(find.text('80.000'), findsOneWidget, reason: 'prefilled amount');

    await tester.enterText(find.byKey(const Key('entry-amount')), '100k');
    await tester.tap(find.text('Lưu'));
    await tester.settleDb();
    expect(find.text('−100.000'), findsOneWidget);

    await tester.tap(find.text('Đổ xăng'));
    await tester.settleDb();
    await tester.tap(find.byTooltip('Xóa'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Xóa'));
    await tester.settleDb();
    expect(find.byType(LedgerScreen), findsOneWidget);
    expect(find.text('Đổ xăng'), findsNothing);
  });

  testWidgets('golden: ledger with data (mockup 4)', (tester) async {
    await tester.pumpHouseKeeper(seed: seedDecember);
    await _openLedger(tester);
    await expectLater(
      find.byType(ShellScaffold),
      matchesGoldenFile('goldens/ledger.png'),
    );
  });
}

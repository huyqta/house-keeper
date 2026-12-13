import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/core/widgets/hk_bottom_nav.dart';
import 'package:housekeeper/features/capture/presentation/capture_screen.dart';
import 'package:housekeeper/features/dashboard/presentation/dashboard_screen.dart';
import 'package:housekeeper/features/ledger/presentation/entry_form_screen.dart';
import 'package:housekeeper/features/ledger/presentation/ledger_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(HkBottomNav), matching: find.text(label)),
  );
  await tester.settleDb();
}

void main() {
  testWidgets('first launch creates the local household and opens /home', (
    tester,
  ) async {
    await tester.pumpHouseKeeper();
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.text('Nhà của tôi'), findsOneWidget);
    expect(find.text('Chào buổi tối, Tôi'), findsOneWidget);
  });

  testWidgets('navigates between the four tabs', (tester) async {
    await tester.pumpHouseKeeper();
    for (final label in ['Sổ ghi', 'Hỏi AI', 'Thêm']) {
      await _tapTab(tester, label);
      expect(find.text(label), findsNWidgets(2), reason: 'title + tab');
    }
    await _tapTab(tester, 'Tổng quan');
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.byType(LedgerScreen), findsNothing);
  });

  testWidgets('centre button opens the camera page above the shell', (
    tester,
  ) async {
    await tester.pumpHouseKeeper();
    await tester.tap(find.bySemanticsLabel('Thêm bản ghi'));
    await tester.settleDb();
    expect(find.byType(CaptureScreen), findsOneWidget);
    expect(find.byType(HkBottomNav), findsNothing);
    await tester.tap(find.byTooltip('Đóng'));
    await tester.settleDb();
    expect(find.byType(CaptureScreen), findsNothing);
  });

  testWidgets('"Nhập tay" swaps the camera page for the entry form', (
    tester,
  ) async {
    await tester.pumpHouseKeeper();
    await tester.tap(find.bySemanticsLabel('Thêm bản ghi'));
    await tester.settleDb();
    await tester.tap(find.byKey(const Key('capture-manual')));
    await tester.settleDb();
    expect(find.byType(EntryFormScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Quay lại'));
    await tester.settleDb();
    expect(find.byType(DashboardScreen), findsOneWidget);
  });

  testWidgets('does not overflow at 1.3× text scale', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpHouseKeeper();
    expect(tester.takeException(), isNull);
  });
}

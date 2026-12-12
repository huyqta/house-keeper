import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/app/app.dart';
import 'package:housekeeper/core/widgets/hk_bottom_nav.dart';
import 'package:housekeeper/features/capture/presentation/capture_screen.dart';
import 'package:housekeeper/features/dashboard/presentation/dashboard_screen.dart';
import 'package:housekeeper/features/ledger/presentation/ledger_screen.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pumpApp(WidgetTester tester) async {
  tester.view
    ..physicalSize = const Size(390, 844) * 3
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ProviderScope(child: HouseKeeperApp()));
  await tester.pumpAndSettle();
}

/// Taps a tab in the bottom navigation by its label.
Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(HkBottomNav), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('starts on /home (Tổng quan)', (tester) async {
    await _pumpApp(tester);
    expect(find.byType(DashboardScreen), findsOneWidget);
  });

  testWidgets('navigates between the four tabs', (tester) async {
    await _pumpApp(tester);
    final tabs = {'Sổ ghi': 'Sổ ghi', 'Hỏi AI': 'Hỏi AI', 'Thêm': 'Thêm'};
    for (final label in tabs.keys) {
      await _tapTab(tester, label);
      // Screen title (header) + tab label.
      expect(find.text(label), findsNWidgets(2));
    }
    await _tapTab(tester, 'Tổng quan');
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.byType(LedgerScreen), findsNothing);
  });

  testWidgets('capture opens full screen above the shell and closes', (
    tester,
  ) async {
    await _pumpApp(tester);
    await tester.tap(find.bySemanticsLabel('Chụp hóa đơn'));
    await tester.pumpAndSettle();
    expect(find.byType(CaptureScreen), findsOneWidget);
    expect(find.text('Sổ ghi'), findsNothing, reason: 'nav hidden');

    await tester.tap(find.byTooltip('Đóng'));
    await tester.pumpAndSettle();
    expect(find.byType(CaptureScreen), findsNothing);
    expect(find.byType(DashboardScreen), findsOneWidget);
  });

  testWidgets('does not overflow at 1.3× text scale', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pumpApp(tester);
    expect(tester.takeException(), isNull);
  });
}

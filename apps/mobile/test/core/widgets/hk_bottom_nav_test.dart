import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/widgets/hk_bottom_nav.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

Widget _nav(
  HkTab current, {
  ValueChanged<HkTab>? onTab,
  VoidCallback? onCapture,
}) => Padding(
  // Room for the raised capture button above the bar.
  padding: const EdgeInsets.only(top: 36),
  child: HkBottomNav(
    current: current,
    onTabSelected: onTab ?? (_) {},
    onCapture: onCapture ?? () {},
  ),
);

void main() {
  group('HkBottomNav', () {
    testWidgets('is 84 px high and highlights the current tab', (tester) async {
      await tester.pumpThemed(
        _nav(HkTab.ledger),
        surface: const Size(390, 120),
      );
      expect(tester.getSize(find.byType(HkBottomNav)).height, 84);
      final ledgerLabel = tester.widget<Text>(find.text('Sổ ghi'));
      expect(ledgerLabel.style!.color, AppPalette.primary);
      final homeLabel = tester.widget<Text>(find.text('Tổng quan'));
      expect(homeLabel.style!.color, AppPalette.textSecondary);
    });

    testWidgets('reports taps and capture', (tester) async {
      HkTab? tapped;
      var captured = 0;
      await tester.pumpThemed(
        _nav(HkTab.home, onTab: (t) => tapped = t, onCapture: () => captured++),
        surface: const Size(390, 120),
      );
      await tester.tap(find.text('Hỏi AI'));
      expect(tapped, HkTab.ask);
      await tester.tap(find.byKey(const Key('hk-capture-button')));
      expect(captured, 1);
    });

    testWidgets('capture button is 60 px with Vietnamese semantics label', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpThemed(_nav(HkTab.home), surface: const Size(390, 120));
      expect(
        tester.getSize(find.byKey(const Key('hk-capture-button'))),
        const Size(60, 60),
      );
      expect(find.bySemanticsLabel('Thêm bản ghi'), findsOneWidget);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('golden: home selected (mockup 1)', (tester) async {
      await tester.pumpThemed(_nav(HkTab.home), surface: const Size(390, 120));
      await expectLater(
        find.byType(Padding).first,
        matchesGoldenFile('goldens/hk_bottom_nav_home.png'),
      );
    });

    testWidgets('golden: ledger selected (mockup 4)', (tester) async {
      await tester.pumpThemed(
        _nav(HkTab.ledger),
        surface: const Size(390, 120),
      );
      await expectLater(
        find.byType(Padding).first,
        matchesGoldenFile('goldens/hk_bottom_nav_ledger.png'),
      );
    });
  });
}

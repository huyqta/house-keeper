import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/utils/money.dart';
import 'package:housekeeper/core/widgets/hk_budget_bar.dart';
import 'package:housekeeper/core/widgets/hk_buttons.dart';
import 'package:housekeeper/core/widgets/hk_filter_chip.dart';
import 'package:housekeeper/core/widgets/hk_money_text.dart';
import 'package:housekeeper/core/widgets/hk_pending_banner.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  testWidgets('HkMoneyText formats int VND and colours income', (tester) async {
    await tester.pumpThemed(
      const Column(
        children: [
          HkMoneyText(Money(18450000)),
          HkMoneyText(
            Money(16000000),
            kind: MoneyKind.income,
            format: MoneyStyle.signed,
          ),
        ],
      ),
    );
    expect(find.text('18.450.000 ₫'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('+16.000.000')).style!.color,
      AppPalette.income,
    );
  });

  testWidgets('HkPendingBanner shows count and is tappable', (tester) async {
    var taps = 0;
    await tester.pumpThemed(HkPendingBanner(count: 3, onTap: () => taps++));
    expect(find.text('3 bản ghi chờ duyệt'), findsOneWidget);
    expect(find.text('AI đã đọc xong 3 hóa đơn mới'), findsOneWidget);
    await tester.tap(find.byType(HkPendingBanner));
    expect(taps, 1);
  });

  testWidgets('HkBudgetBar clamps progress', (tester) async {
    await tester.pumpThemed(const HkBudgetBar(progress: 1.7));
    final box = tester.widget<FractionallySizedBox>(
      find.byType(FractionallySizedBox),
    );
    expect(box.widthFactor, 1);
  });

  testWidgets('buttons are 52 px high', (tester) async {
    await tester.pumpThemed(
      Column(
        children: [
          HkPrimaryButton(label: 'Lưu', onPressed: () {}),
          HkSecondaryButton(label: 'Bỏ qua', onPressed: () {}),
        ],
      ),
    );
    expect(tester.getSize(find.byType(HkPrimaryButton)).height, 52);
    expect(tester.getSize(find.byType(HkSecondaryButton)).height, 52);
  });

  testWidgets('HkFilterChip attention variant uses amber', (tester) async {
    await tester.pumpThemed(
      HkFilterChip(
        label: 'Chờ duyệt · 3',
        selected: false,
        attention: true,
        onTap: () {},
      ),
    );
    final material = tester.widget<Material>(
      find.descendant(
        of: find.byType(HkFilterChip),
        matching: find.byType(Material),
      ),
    );
    expect(material.color, AppPalette.attentionSoft);
  });
}

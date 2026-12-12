import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/utils/money.dart';
import 'package:housekeeper/core/widgets/hk_entry_tile.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

Widget _rows() => Container(
  color: AppPalette.surface,
  padding: const EdgeInsets.symmetric(horizontal: 14),
  child: const Column(
    children: [
      HkEntryTile(
        title: 'Đi chợ',
        subtitle: 'Ăn uống · Minh · giọng nói',
        amount: Money(350000),
        isIncome: false,
        tone: CategoryToneKey.food,
        initial: 'Ă',
      ),
      HkEntryTile(
        title: 'Tiền điện tháng 11',
        subtitle: 'Chờ duyệt · từ Zalo',
        amount: Money(1180000),
        isIncome: false,
        tone: CategoryToneKey.utilities,
        initial: 'Đ',
        pending: true,
      ),
      HkEntryTile(
        title: 'Học phí tháng 12 – An',
        subtitle: 'Giáo dục · Minh · văn bản',
        amount: Money(2000000),
        isIncome: false,
        tone: CategoryToneKey.education,
        initial: 'G',
      ),
      HkEntryTile(
        title: 'Lương tháng 12',
        subtitle: 'Thu nhập · Lan · ảnh chuyển khoản',
        amount: Money(16000000),
        isIncome: true,
        tone: CategoryToneKey.income,
        initial: 'L',
      ),
      HkEntryTile(
        title: 'Đổ xăng',
        subtitle: 'Đi lại · Minh · giọng nói',
        amount: Money(80000),
        isIncome: false,
        tone: CategoryToneKey.transport,
        initial: 'X',
        showDivider: false,
      ),
    ],
  ),
);

void main() {
  group('HkEntryTile', () {
    testWidgets('signed amounts and income colour', (tester) async {
      await tester.pumpThemed(_rows(), surface: const Size(390, 340));
      expect(find.text('−350.000'), findsOneWidget);
      final income = tester.widget<Text>(find.text('+16.000.000'));
      expect(income.style!.color, AppPalette.income);
      final pendingSub = tester.widget<Text>(find.text('Chờ duyệt · từ Zalo'));
      expect(pendingSub.style!.color, AppPalette.attentionText);
    });

    testWidgets('long titles ellipsize instead of overflowing', (tester) async {
      await tester.pumpThemed(
        const HkEntryTile(
          title: 'Một tiêu đề rất rất dài cho bản ghi chi tiêu trong gia đình',
          subtitle: 'Ăn uống · Minh · giọng nói · thêm nhiều chữ nữa cho dài',
          amount: Money(1234567890),
          isIncome: false,
          tone: CategoryToneKey.food,
          initial: 'Ă',
        ),
        surface: const Size(320, 80),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('golden: ledger rows (mockup 4)', (tester) async {
      await tester.pumpThemed(_rows(), surface: const Size(390, 340));
      await expectLater(
        find.byType(Container).first,
        matchesGoldenFile('goldens/hk_entry_tile.png'),
      );
    });
  });
}

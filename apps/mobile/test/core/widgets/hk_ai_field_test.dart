import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/widgets/hk_ai_field.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

Widget _fields() => Container(
  color: AppPalette.surface,
  padding: const EdgeInsets.all(14),
  child: Column(
    spacing: 12,
    children: [
      HkAiField(
        label: 'Tổng tiền',
        large: true,
        confidence: 0.97,
        controller: TextEditingController(text: '1.286.000 ₫'),
      ),
      Row(
        spacing: 10,
        children: [
          Expanded(
            child: HkAiField(
              label: 'Người bán',
              confidence: 0.92,
              controller: TextEditingController(text: 'Siêu thị Hoa Sen'),
            ),
          ),
          Expanded(
            child: HkAiField(
              label: 'Ngày',
              confidence: 0.9,
              controller: TextEditingController(text: '11/12/2026'),
            ),
          ),
        ],
      ),
      HkAiField(
        label: 'Thanh toán',
        confidence: 0.55,
        controller: TextEditingController(text: 'Thẻ ngân hàng'),
      ),
    ],
  ),
);

void main() {
  group('HkAiField', () {
    test('threshold is 0.8: below highlights, at/above does not', () {
      HkAiField f(double? c) => HkAiField(
        label: 'x',
        controller: TextEditingController(),
        confidence: c,
      );
      expect(f(0.79).needsAttention, isTrue);
      expect(f(0.8).needsAttention, isFalse);
      expect(f(1).needsAttention, isFalse);
      expect(f(null).needsAttention, isFalse, reason: 'typed by user');
    });

    testWidgets('low confidence shows label + attention colours', (
      tester,
    ) async {
      await tester.pumpThemed(
        HkAiField(
          label: 'Thanh toán',
          confidence: 0.5,
          controller: TextEditingController(text: 'Thẻ'),
        ),
      );
      expect(find.text('AI chưa chắc chắn'), findsOneWidget);
      final deco = tester.widget<TextField>(find.byType(TextField)).decoration!;
      expect(deco.fillColor, AppPalette.attentionSoft);
      expect(
        (deco.enabledBorder! as OutlineInputBorder).borderSide.color,
        AppPalette.attentionBorder,
      );
    });

    testWidgets('confident field has no warning', (tester) async {
      await tester.pumpThemed(
        HkAiField(
          label: 'Người bán',
          confidence: 0.95,
          controller: TextEditingController(text: 'Hoa Sen'),
        ),
      );
      expect(find.text('AI chưa chắc chắn'), findsNothing);
      final deco = tester.widget<TextField>(find.byType(TextField)).decoration!;
      expect(deco.fillColor, AppPalette.surface);
    });

    testWidgets('golden: both states (mockup 3)', (tester) async {
      await tester.pumpThemed(_fields(), surface: const Size(390, 260));
      await expectLater(
        find.byType(Container).first,
        matchesGoldenFile('goldens/hk_ai_field.png'),
      );
    });
  });
}

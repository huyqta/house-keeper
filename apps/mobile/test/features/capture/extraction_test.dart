import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/features/capture/domain/extraction.dart';

void main() {
  final today = DateTime(2026, 12, 13, 19);
  const cats = ['Ăn uống', 'Đi lại'];

  Extraction base({
    String? date = '2026-12-11',
    int? total = 100000,
    String? category = 'Ăn uống',
    String? account,
    String? pay = 'cash',
  }) => Extraction(
    docType: DocType.retailReceipt,
    date: AiValue(date, 0.9),
    total: AiValue(total, 0.95),
    category: AiValue(category, 0.9),
    accountLast4: AiValue(account, 0.9),
    paymentMethod: AiValue(pay, 0.9),
  );

  test('line items off by more than 1% → total confidence 0.5', () {
    expect(
      checkExtraction(
        base(),
        today: today,
        categoryNames: cats,
        lineSum: 98000,
      ).total.confidence,
      0.5,
    );
    expect(
      checkExtraction(
        base(),
        today: today,
        categoryNames: cats,
        lineSum: 99500,
      ).total.confidence,
      0.95,
      reason: 'within 1%',
    );
  });

  test('future dates and dates before 2015 → confidence 0.4', () {
    for (final d in ['2026-12-14', '2014-12-31']) {
      final c = checkExtraction(
        base(date: d),
        today: today,
        categoryNames: cats,
      );
      expect(c.date, AiValue(d, 0.4));
    }
    expect(
      checkExtraction(
        base(date: '2026-12-13'),
        today: today,
        categoryNames: cats,
      ).date.confidence,
      0.9,
    );
    expect(
      checkExtraction(
        base(date: '13/12/2026'),
        today: today,
        categoryNames: cats,
      ).date,
      const AiValue<String>(null, 0.4),
    );
  });

  test('unknown categories and payment methods are dropped', () {
    final c = checkExtraction(
      base(category: 'Du lịch', pay: 'bitcoin'),
      today: today,
      categoryNames: cats,
    );
    expect(c.category.value, isNull);
    expect(c.paymentMethod.value, isNull);
  });

  test('keeps only the last 4 digits of an account number', () {
    expect(
      checkExtraction(
        base(account: '0123 4567 8910'),
        today: today,
        categoryNames: cats,
      ).accountLast4.value,
      '8910',
    );
  });

  test('fromJson tolerates bad values', () {
    final e = Extraction.fromJson(const {
      'doc_type': 'spaceship',
      'fields': {
        'total_vnd': {'value': -5, 'confidence': 3},
        'merchant': {'value': '  ', 'confidence': 0.9},
      },
      'line_items': [
        {'name': 'A', 'total_vnd': 1.5},
        'junk',
      ],
    });
    expect(e.docType, DocType.other);
    expect(e.total, const AiValue<int>(null, 1));
    expect(e.merchant.value, isNull);
    expect(e.lineItems.single.total, isNull);
    expect(() => Extraction.fromJson('x'), throwsFormatException);
  });

  test('round-trips through JSON', () {
    final e = base(account: '1234');
    expect(Extraction.fromJson(e.toJson()).toJson(), e.toJson());
  });
}

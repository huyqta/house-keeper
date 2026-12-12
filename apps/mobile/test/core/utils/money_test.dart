import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/core/utils/money.dart';

void main() {
  group('MoneyFormat display', () {
    test('vnd uses Vietnamese thousands separator and ₫', () {
      expect(MoneyFormat.vnd(const Money(1286000)), '1.286.000 ₫');
      expect(MoneyFormat.vnd(Money.zero), '0 ₫');
      expect(MoneyFormat.vnd(const Money(-350000)), '−350.000 ₫');
    });

    test('signed uses typographic minus / plus like the ledger mockup', () {
      expect(
        MoneyFormat.signed(const Money(350000), isIncome: false),
        '−350.000',
      );
      expect(
        MoneyFormat.signed(const Money(16000000), isIncome: true),
        '+16.000.000',
      );
    });

    test('handles large household amounts without precision loss', () {
      expect(
        MoneyFormat.vnd(const Money(99999999999999)),
        '99.999.999.999.999 ₫',
      );
    });
  });

  group('Money arithmetic stays integer', () {
    test('add / subtract / negate', () {
      const a = Money(18450000);
      const b = Money(25000000);
      expect((b - a).vnd, 6550000);
      expect((a + b).vnd, 43450000);
      expect((-a).isNegative, isTrue);
      expect((-a).abs(), a);
    });
  });

  group('MoneyFormat.parse', () {
    final cases = <String, int>{
      // Spelled out in AI_GUIDE / DESIGN.
      '350k': 350000,
      '2 triệu rưỡi': 2500000,
      '2 triệu': 2000000,
      '1 lít': 1000000,
      '5 xị': 500000,
      '80 nghìn': 80000,
      '80 ngàn': 80000,
      // Common variants.
      '1.286.000': 1286000,
      '1.286.000 ₫': 1286000,
      '350.000đ': 350000,
      '350000 vnd': 350000,
      '350000': 350000,
      '2tr': 2000000,
      '2tr5': 2500000,
      '2TR5': 2500000,
      '1,5 triệu': 1500000,
      '1.5tr': 1500000,
      '1 triệu 2': 1200000,
      '1 triệu 250': 1250000,
      '1 triệu 200 nghìn': 1200000,
      '5 trăm nghìn': 500000,
      '5k5': 5500,
      '5k55': 5550,
      '2 nghìn rưỡi': 2500,
      '3 củ': 3000000,
      '1 tỷ 2': 1200000000,
      '1.500': 1500,
      '1.200k': 1200000,
    };
    for (final MapEntry(key: input, value: expected) in cases.entries) {
      test('"$input" → $expected', () {
        expect(MoneyFormat.parse(input), Money(expected));
      });
    }

    for (final bad in [
      '',
      'abc',
      'k',
      'triệu',
      '1,5',
      '2 triệu xyz',
      '5k5555',
    ]) {
      test('"$bad" is not money', () {
        expect(MoneyFormat.parse(bad), isNull);
      });
    }

    test('round-trips with display format', () {
      const m = Money(1286000);
      expect(MoneyFormat.parse(MoneyFormat.vnd(m)), m);
    });
  });
}

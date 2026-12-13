import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/core/utils/date_vi.dart';
import 'package:housekeeper/core/utils/uuid_v7.dart';

void main() {
  group('uuidV7', () {
    final re = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );

    test('has version 7 and RFC variant', () {
      for (var i = 0; i < 100; i++) {
        expect(uuidV7(), matches(re));
      }
    });

    test('sorts by creation time', () {
      final a = uuidV7(now: DateTime.utc(2026, 12, 12, 10));
      final b = uuidV7(now: DateTime.utc(2026, 12, 12, 10, 1));
      expect(a.compareTo(b), lessThan(0));
    });

    test('is unique', () {
      expect({for (var i = 0; i < 10000; i++) uuidV7()}, hasLength(10000));
    });
  });

  group('DateVi / YearMonth', () {
    test('iso round-trip and display', () {
      final d = DateTime(2026, 12);
      expect(DateVi.iso(d), '2026-12-01');
      expect(DateVi.parseIso('2026-12-01'), d);
      expect(DateVi.full(d), '01/12/2026');
      expect(DateVi.dayMonth(d), '01/12');
    });

    test('days left in month', () {
      expect(DateVi.daysLeftInMonth(DateTime(2026, 12, 12)), 19);
      expect(DateVi.daysLeftInMonth(DateTime(2027, 2, 28)), 0);
    });

    test('month range and navigation across years', () {
      const dec = YearMonth(2026, 12);
      expect(dec.startIso, '2026-12-01');
      expect(dec.endIso, '2027-01-01');
      expect(dec.next, const YearMonth(2027, 1));
      expect(const YearMonth(2027, 1).previous, dec);
    });
  });
}

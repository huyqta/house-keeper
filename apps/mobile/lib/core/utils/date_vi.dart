import 'package:meta/meta.dart';

/// Date helpers for Vietnamese display. Dates without time are stored as
/// ISO `YYYY-MM-DD` text so they never shift with time zones.
abstract final class DateVi {
  /// `2026-12-11`
  static String iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${_pad(d.month)}-${_pad(d.day)}';

  /// Parses `YYYY-MM-DD` into a local date at midnight.
  static DateTime parseIso(String s) {
    final p = s.split('-').map(int.parse).toList();
    return DateTime(p[0], p[1], p[2]);
  }

  /// `11/12/2026`
  static String full(DateTime d) => '${_pad(d.day)}/${_pad(d.month)}/${d.year}';

  /// `11/12`
  static String dayMonth(DateTime d) => '${_pad(d.day)}/${_pad(d.month)}';

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Days remaining in the month after [today] (Main mockup "Còn 19 ngày").
  static int daysLeftInMonth(DateTime today) {
    final lastDay = DateTime(today.year, today.month + 1, 0).day;
    return lastDay - today.day;
  }

  static String _pad(int n) => n.toString().padLeft(2, '0');
}

/// A calendar month, used for ledger/dashboard filtering.
@immutable
class YearMonth implements Comparable<YearMonth> {
  const new(this.year, this.month)
    : assert(month >= 1 && month <= 12, 'month must be 1–12');

  factory of(DateTime d) => YearMonth(d.year, d.month);

  final int year;
  final int month;

  /// First day, inclusive (`2026-12-01`).
  String get startIso => DateVi.iso(DateTime(year, month));

  /// First day of next month, exclusive (`2027-01-01`).
  String get endIso => DateVi.iso(DateTime(year, month + 1));

  YearMonth get previous => YearMonth.of(DateTime(year, month - 1));
  YearMonth get next => YearMonth.of(DateTime(year, month + 1));

  bool contains(DateTime d) => d.year == year && d.month == month;

  @override
  int compareTo(YearMonth other) =>
      year != other.year ? year - other.year : month - other.month;

  @override
  bool operator ==(Object other) =>
      other is YearMonth && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);

  @override
  String toString() => '$month/$year';
}

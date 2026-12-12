import 'package:intl/intl.dart';

/// An amount of Vietnamese đồng. Always an integer (AI_GUIDE rule 2).
///
/// Wrapping `int` in an extension type keeps arithmetic exact and makes it
/// impossible to pass a `double` where money is expected.
extension type const Money(int vnd) implements Comparable<num> {
  static const zero = Money(0);

  Money operator +(Money other) => Money(vnd + other.vnd);
  Money operator -(Money other) => Money(vnd - other.vnd);
  Money operator -() => Money(-vnd);

  bool get isNegative => vnd < 0;
  Money abs() => Money(vnd.abs());
}

/// Formatting and parsing of VND amounts written the Vietnamese way.
abstract final class MoneyFormat {
  static final NumberFormat _grouping = NumberFormat.decimalPattern('vi');

  /// Typographic minus used in the ledger mockup ("−350.000").
  static const minusSign = '−';

  /// `1286000` → `1.286.000`.
  static String digits(Money m) {
    final s = _grouping.format(m.vnd.abs());
    return m.isNegative ? '$minusSign$s' : s;
  }

  /// `1286000` → `1.286.000 ₫`.
  static String vnd(Money m) => '${digits(m)} ₫';

  /// Ledger style with an explicit sign: `−350.000` / `+16.000.000`.
  static String signed(Money m, {required bool isIncome}) {
    final s = _grouping.format(m.vnd.abs());
    return isIncome ? '+$s' : '$minusSign$s';
  }

  /// Parses a money phrase typed or spoken in Vietnamese.
  ///
  /// Supports `1.286.000`, `350000đ`, `350k`, `80 nghìn`, `2tr5`,
  /// `1,5 triệu`, `2 triệu rưỡi`, `1 triệu 200 nghìn`, `1 triệu 2`,
  /// `5 trăm nghìn`, slang `1 lít` / `1 củ` (= 1 triệu) and `5 xị`
  /// (= 500 nghìn). Returns `null` when the text is not a money amount.
  static Money? parse(String input) => _MoneyParser(input).parse();
}

/// Multipliers for Vietnamese money words. Consecutive units multiply
/// (`trăm nghìn` = 100 × 1.000).
const Map<String, int> _units = {
  'k': 1000,
  'nghìn': 1000,
  'ngàn': 1000,
  'ng': 1000,
  'tr': 1000000,
  'triệu': 1000000,
  'củ': 1000000,
  'lít': 1000000,
  'xị': 100000,
  'trăm': 100,
  'tỷ': 1000000000,
  'tỉ': 1000000000,
};

const _half = {'rưỡi', 'rưởi'};
const _currencySuffixes = {'đ', '₫', 'vnd', 'vnđ', 'đồng', 'd'};

/// A decimal number kept as integer digits so no floating point is used.
class _Num {
  new(this.whole, this.fraction);

  final int whole;

  /// Digits after the decimal mark, e.g. `5` for `1,5`. Empty if none.
  final String fraction;

  int times(int unit) {
    if (fraction.isEmpty) return whole * unit;
    final scale = _pow10(fraction.length);
    return whole * unit + int.parse(fraction) * unit ~/ scale;
  }
}

int _pow10(int n) {
  var r = 1;
  for (var i = 0; i < n; i++) {
    r *= 10;
  }
  return r;
}

class _MoneyParser {
  new(String input) : _tokens = _tokenize(input);

  final List<String> _tokens;
  int _i = 0;

  static final _tokenRe = RegExp(r'\d[\d.,]*|[^\d\s.,]+');

  static List<String> _tokenize(String input) {
    final text = input.toLowerCase().trim();
    final tokens = [for (final m in _tokenRe.allMatches(text)) m.group(0)!];
    // Drop currency words at the end ("350.000 đ", "350000vnd").
    while (tokens.isNotEmpty && _currencySuffixes.contains(tokens.last)) {
      tokens.removeLast();
    }
    return tokens;
  }

  static final _grouped = RegExp(r'^\d{1,3}([.,]\d{3})+$');
  static final _decimal = RegExp(r'^(\d+)[.,](\d+)$');
  static final _plain = RegExp(r'^\d+$');

  /// Reads a numeric token. `.`/`,` followed by groups of exactly three
  /// digits is a thousands separator (`1.200k` = 1.200 nghìn); otherwise it
  /// is a decimal mark, allowed only before a unit (`1,5 triệu`).
  static _Num? _number(String t, {required bool unitFollows}) {
    if (_plain.hasMatch(t)) return _Num(int.parse(t), '');
    if (_grouped.hasMatch(t)) {
      return _Num(int.parse(t.replaceAll(RegExp('[.,]'), '')), '');
    }
    final d = _decimal.firstMatch(t);
    if (d != null && unitFollows) {
      return _Num(int.parse(d.group(1)!), d.group(2)!);
    }
    return null;
  }

  bool get _done => _i >= _tokens.length;
  String get _peek => _tokens[_i];
  bool _isUnit(String t) => _units.containsKey(t);
  bool _isNumber(String t) => RegExp(r'^\d').hasMatch(t);

  Money? parse() {
    if (_tokens.isEmpty) return null;
    var total = 0;
    while (!_done) {
      final group = _group();
      if (group == null) return null;
      total += group;
    }
    return Money(total);
  }

  /// `number unit* (rưỡi | trailingDigits)?`
  int? _group() {
    if (!_isNumber(_peek)) return null;
    final raw = _tokens[_i++];
    final unitFollows = !_done && _isUnit(_peek);
    final n = _number(raw, unitFollows: unitFollows);
    if (n == null) return null;

    var unit = 1;
    while (!_done && _isUnit(_peek)) {
      unit *= _units[_tokens[_i++]]!;
    }
    if (unit == 1) {
      // Bare number: only valid as the whole phrase or a whole-number tail.
      return n.fraction.isEmpty ? n.whole : null;
    }

    var value = n.times(unit);
    if (!_done && _half.contains(_peek)) {
      _i++;
      value += unit ~/ 2;
    } else if (!_done &&
        _plain.hasMatch(_peek) &&
        (_i + 1 >= _tokens.length || !_isUnit(_tokens[_i + 1]))) {
      // "2tr5" = 2,5 triệu; "1 triệu 250" = 1.250.000.
      final tail = _tokens[_i++];
      final scale = _pow10(tail.length);
      if (scale > unit) return null;
      value += int.parse(tail) * unit ~/ scale;
    }
    return value;
  }
}

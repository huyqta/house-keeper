import 'package:meta/meta.dart';

/// What the photo shows (subset of AI_GUIDE `doc_type`).
enum DocType {
  retailReceipt('retail_receipt'),
  utilityBill('utility_bill'),
  bankTransfer('bank_transfer'),
  other('other');

  new(this.wire);
  final String wire;

  static DocType parse(Object? v) =>
      values.firstWhere((d) => d.wire == v, orElse: () => DocType.other);
}

/// What the user says they are photographing (chips on /capture).
enum KindHint { receipt, transfer }

/// A field read by AI plus how sure it is (0–1). UI highlights < 0.8.
@immutable
class AiValue<T extends Object> {
  const new(this.value, this.confidence);
  const new empty() : value = null, confidence = 0;

  final T? value;
  final double confidence;

  static const lowConfidence = 0.8;
  bool get isUnsure => value == null || confidence < lowConfidence;

  AiValue<T> capConfidence(double max) =>
      AiValue(value, confidence < max ? confidence : max);

  Map<String, Object?> toJson() => {'value': value, 'confidence': confidence};

  static AiValue<String> str(Object? json) {
    if (json is! Map) return const AiValue.empty();
    final v = json['value'];
    final s = v is String && v.trim().isNotEmpty ? v.trim() : null;
    return AiValue(s, _conf(json['confidence']));
  }

  /// Money must be a non-negative integer VND; anything else is "not read".
  static AiValue<int> vnd(Object? json) {
    if (json is! Map) return const AiValue.empty();
    final v = json['value'];
    final n = v is int
        ? v
        : (v is double && v == v.roundToDouble() ? v.toInt() : null);
    return AiValue(n != null && n >= 0 ? n : null, _conf(json['confidence']));
  }

  static double _conf(Object? c) =>
      c is num ? c.toDouble().clamp(0, 1).toDouble() : 0;

  @override
  bool operator ==(Object other) =>
      other is AiValue<T> &&
      other.value == value &&
      other.confidence == confidence;

  @override
  int get hashCode => Object.hash(value, confidence);
}

@immutable
class ExtractedLine {
  const new({required this.name, this.qty, this.unitPrice, this.total});

  final String name;
  final double? qty;
  final int? unitPrice;
  final int? total;

  Map<String, Object?> toJson() => {
    'name': name,
    'qty': qty,
    'unit_price_vnd': unitPrice,
    'total_vnd': total,
  };

  static ExtractedLine? fromJson(Object? j) {
    if (j is! Map || j['name'] is! String) return null;
    int? money(Object? v) => v is int && v >= 0 ? v : null;
    final q = j['qty'];
    return ExtractedLine(
      name: (j['name'] as String).trim(),
      qty: q is num ? q.toDouble() : null,
      unitPrice: money(j['unit_price_vnd']),
      total: money(j['total_vnd']),
    );
  }
}

/// Parsed and checked Gemini output for one photo.
@immutable
class Extraction {
  const new({
    required this.docType,
    this.merchant = const AiValue.empty(),
    this.date = const AiValue.empty(),
    this.total = const AiValue.empty(),
    this.paymentMethod = const AiValue.empty(),
    this.category = const AiValue.empty(),
    this.direction = const AiValue.empty(),
    this.accountLast4 = const AiValue.empty(),
    this.lineItems = const [],
    this.fullText = '',
  });

  /// Parses the model's JSON. Unknown or malformed fields become empty
  /// values rather than errors; only a non-object is rejected.
  factory fromJson(Object? json) {
    if (json is! Map) throw const FormatException('not an object');
    final f = json['fields'] is Map
        ? json['fields'] as Map
        : const <String, Object?>{};
    final items = json['line_items'];
    return Extraction(
      docType: DocType.parse(json['doc_type']),
      merchant: AiValue.str(f['merchant']),
      date: AiValue.str(f['date']),
      total: AiValue.vnd(f['total_vnd']),
      paymentMethod: AiValue.str(f['payment_method']),
      category: AiValue.str(f['category']),
      direction: AiValue.str(f['direction']),
      accountLast4: AiValue.str(f['account_last4']),
      lineItems: [
        if (items is List)
          for (final i in items) ?ExtractedLine.fromJson(i),
      ],
      fullText: json['full_text'] is String ? json['full_text'] as String : '',
    );
  }

  final DocType docType;
  final AiValue<String> merchant;

  /// ISO `YYYY-MM-DD`.
  final AiValue<String> date;
  final AiValue<int> total;

  /// cash | card | bank_transfer | ewallet | unknown
  final AiValue<String> paymentMethod;

  /// One of the household's category names.
  final AiValue<String> category;

  /// `out` (money spent/sent) | `in` (money received).
  final AiValue<String> direction;
  final AiValue<String> accountLast4;
  final List<ExtractedLine> lineItems;
  final String fullText;

  /// Lowest confidence among the fields that matter most.
  double get overallConfidence => [
    total.confidence,
    date.confidence,
    merchant.confidence,
  ].reduce((a, b) => a < b ? a : b);

  bool get isIncome => direction.value == 'in';

  Map<String, Object?> toJson() => {
    'doc_type': docType.wire,
    'fields': {
      'merchant': merchant.toJson(),
      'date': date.toJson(),
      'total_vnd': total.toJson(),
      'payment_method': paymentMethod.toJson(),
      'category': category.toJson(),
      'direction': direction.toJson(),
      'account_last4': accountLast4.toJson(),
    },
    'line_items': [for (final l in lineItems) l.toJson()],
    'full_text': fullText,
  };

  Extraction copyWith({
    AiValue<String>? date,
    AiValue<int>? total,
    AiValue<String>? category,
    AiValue<String>? accountLast4,
    AiValue<String>? paymentMethod,
  }) => Extraction(
    docType: docType,
    merchant: merchant,
    date: date ?? this.date,
    total: total ?? this.total,
    paymentMethod: paymentMethod ?? this.paymentMethod,
    category: category ?? this.category,
    direction: direction,
    accountLast4: accountLast4 ?? this.accountLast4,
    lineItems: lineItems,
    fullText: fullText,
  );
}

const paymentMethods = ['cash', 'card', 'bank_transfer', 'ewallet', 'unknown'];

/// Checks applied after every AI answer (AI_GUIDE "Kiểm tra sau khi nhận
/// kết quả"). [lineSum] is the sum of line totals, computed by the caller
/// (in SQL, per rule 5) or null when there are no lines with totals.
Extraction checkExtraction(
  Extraction e, {
  required DateTime today,
  required List<String> categoryNames,
  int? lineSum,
}) {
  var out = e;

  // Line items disagree with the total by more than 1% → unsure total.
  final total = e.total.value;
  if (total != null && lineSum != null && lineSum > 0) {
    if ((lineSum - total).abs() > total * 0.01) {
      out = out.copyWith(total: out.total.capConfidence(0.5));
    }
  }

  // Dates in the future or before 2015 are almost certainly misread.
  final d = e.date.value == null ? null : DateTime.tryParse(e.date.value!);
  final todayOnly = DateTime(today.year, today.month, today.day);
  if (e.date.value != null &&
      (d == null || d.isAfter(todayOnly) || d.year < 2015)) {
    out = out.copyWith(date: AiValue(d == null ? null : e.date.value, 0.4));
  }

  // Only categories that exist in the household.
  if (e.category.value != null && !categoryNames.contains(e.category.value)) {
    out = out.copyWith(category: const AiValue.empty());
  }

  if (e.paymentMethod.value != null &&
      !paymentMethods.contains(e.paymentMethod.value)) {
    out = out.copyWith(paymentMethod: const AiValue.empty());
  }

  // Privacy (rule 9): keep at most the last 4 digits of an account.
  final acct = e.accountLast4.value;
  if (acct != null) {
    final digits = acct.replaceAll(RegExp(r'\D'), '');
    out = out.copyWith(
      accountLast4: digits.isEmpty
          ? const AiValue.empty()
          : AiValue(
              digits.length > 4 ? digits.substring(digits.length - 4) : digits,
              e.accountLast4.confidence,
            ),
    );
  }
  return out;
}

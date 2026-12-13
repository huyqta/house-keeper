import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:housekeeper/features/capture/data/image_prep.dart';
import 'package:housekeeper/features/capture/domain/extraction.dart';
import 'package:meta/meta.dart';

/// Minimal HTTP response, so tests can fake the network.
typedef HttpResult = ({int status, String body});

/// Sends one request. The default uses `dart:io`.
typedef HttpTransport = Future<HttpResult> Function(
  String method,
  Uri url,
  Map<String, String> headers,
  String? body,
);

enum GeminiErrorCode {
  /// Key missing, wrong or revoked.
  invalidKey,

  /// Rate limit or free quota used up.
  quota,

  /// No connection or timeout.
  network,

  /// The model answered something we cannot use.
  badOutput,
  server,
}

class GeminiException implements Exception {
  const new(this.code, [this.detail]);

  final GeminiErrorCode code;
  final String? detail;

  @override
  String toString() =>
      'GeminiException(${code.name}${detail == null ? '' : ': $detail'})';
}

@immutable
class GeminiExtractResult {
  const new({
    required this.extraction,
    required this.model,
    this.inputTokens,
    this.outputTokens,
  });

  final Extraction extraction;
  final String model;
  final int? inputTokens;
  final int? outputTokens;
}

/// Calls the Gemini REST API directly with the user's own key (BYOK; see
/// DECISIONS.md). The key is sent only in the `x-goog-api-key` header to
/// Google and never logged.
class GeminiClient {
  new({HttpTransport? transport}) : _send = transport ?? ioTransport;

  static final Uri _base = Uri.parse(
    'https://generativelanguage.googleapis.com/v1beta/',
  );

  final HttpTransport _send;

  /// Model ids (without `models/`) this key may call `generateContent` on.
  Future<List<String>> listModels(String apiKey) async {
    final res = await _call(
      'GET',
      _base.resolve('models?pageSize=1000'),
      apiKey,
      null,
    );
    final models = (jsonDecode(res) as Map)['models'];
    if (models is! List) return const [];
    return [
      for (final m in models)
        if (m is Map &&
            (m['supportedGenerationMethods'] as List?)?.contains(
                  'generateContent',
                ) ==
                true &&
            m['name'] is String)
          (m['name'] as String).replaceFirst('models/', ''),
    ];
  }

  /// Reads one photo. Retries once when the answer does not parse
  /// (AI_GUIDE "Tích hợp Gemini").
  Future<GeminiExtractResult> extract({
    required String apiKey,
    required String model,
    required PreparedImage image,
    required List<String> categoryNames,
    required DateTime today,
    KindHint hint = KindHint.receipt,
  }) async {
    final body = jsonEncode({
      'systemInstruction': {
        'parts': [
          {'text': extractSystemPrompt},
        ],
      },
      'contents': [
        {
          'role': 'user',
          'parts': [
            {
              'inlineData': {
                'mimeType': image.mime,
                'data': base64Encode(image.bytes),
              },
            },
            {
              'text': extractUserPrompt(
                categoryNames: categoryNames,
                today: today,
                hint: hint,
              ),
            },
          ],
        },
      ],
      'generationConfig': {
        'responseMimeType': 'application/json',
        'responseSchema': extractionSchema(categoryNames),
        'temperature': 0,
      },
    });
    final url = _base.resolve('models/$model:generateContent');

    GeminiException? last;
    for (var attempt = 0; attempt < 2; attempt++) {
      final res = jsonDecode(await _call('POST', url, apiKey, body)) as Map;
      try {
        return GeminiExtractResult(
          extraction: Extraction.fromJson(jsonDecode(_answerText(res))),
          model: model,
          inputTokens:
              (res['usageMetadata'] as Map?)?['promptTokenCount'] as int?,
          outputTokens:
              (res['usageMetadata'] as Map?)?['candidatesTokenCount'] as int?,
        );
      } on FormatException catch (e) {
        last = GeminiException(GeminiErrorCode.badOutput, e.message);
        // Model output is untrusted JSON; a wrong shape surfaces as a
        // TypeError from a cast, which is exactly "bad output" here.
        // ignore: avoid_catching_errors
      } on TypeError catch (e) {
        last = GeminiException(GeminiErrorCode.badOutput, '$e');
      }
    }
    throw last!;
  }

  /// The JSON text of the first candidate (skipping "thought" parts).
  static String _answerText(Map<dynamic, dynamic> res) {
    final candidates = res['candidates'];
    if (candidates is! List || candidates.isEmpty) {
      throw const FormatException('no candidates');
    }
    final parts = ((candidates.first as Map)['content'] as Map?)?['parts'];
    if (parts is! List) throw const FormatException('no parts');
    final text = parts
        .whereType<Map<dynamic, dynamic>>()
        .where((p) => p['thought'] != true && p['text'] is String)
        .map((p) => p['text'] as String)
        .join();
    if (text.isEmpty) throw const FormatException('empty answer');
    return text;
  }

  Future<String> _call(
    String method,
    Uri url,
    String apiKey,
    String? body,
  ) async {
    final HttpResult res;
    try {
      res = await _send(method, url, {
        'x-goog-api-key': apiKey,
        'content-type': 'application/json',
      }, body);
    } on SocketException catch (e) {
      throw GeminiException(GeminiErrorCode.network, e.message);
    } on TimeoutException {
      throw const GeminiException(GeminiErrorCode.network, 'timeout');
    } on HttpException catch (e) {
      throw GeminiException(GeminiErrorCode.network, e.message);
    }
    if (res.status == 200) return res.body;
    final message = _errorMessage(res.body);
    throw switch (res.status) {
      400 when message.contains('API key') || message.contains('API_KEY') =>
        GeminiException(GeminiErrorCode.invalidKey, message),
      401 || 403 => GeminiException(GeminiErrorCode.invalidKey, message),
      429 => GeminiException(GeminiErrorCode.quota, message),
      >= 500 => GeminiException(GeminiErrorCode.server, message),
      _ => GeminiException(GeminiErrorCode.server, '${res.status} $message'),
    };
  }

  static String _errorMessage(String body) {
    try {
      final e = (jsonDecode(body) as Map)['error'] as Map;
      return '${e['status'] ?? ''} ${e['message'] ?? ''}'.trim();
    } on Object {
      return body.length > 200 ? body.substring(0, 200) : body;
    }
  }
}

/// Chooses a sensible default among [models]: the newest stable
/// `gemini-<version>-flash`, else any non-lite flash, else the first one.
/// Model names are discovered at run time, never hard-coded (rule 8).
String? pickDefaultModel(List<String> models) {
  final stable = RegExp(r'^gemini-(\d+(?:\.\d+)?)-flash$');
  final ranked = [
    for (final m in models)
      if (stable.firstMatch(m) case final match?)
        (m, double.parse(match.group(1)!)),
  ]..sort((a, b) => b.$2.compareTo(a.$2));
  if (ranked.isNotEmpty) return ranked.first.$1;
  for (final m in models) {
    if (m.startsWith('gemini') && m.contains('flash') && !m.contains('lite')) {
      return m;
    }
  }
  return models.isEmpty ? null : models.first;
}

const extractSystemPrompt = '''
Bạn đọc ảnh chứng từ tài chính của một gia đình ở Việt Nam (hóa đơn bán lẻ, hóa đơn điện nước, biên lai hoặc ảnh chụp màn hình chuyển khoản) và trả về JSON đúng schema.

Quy tắc:
- Số tiền dùng dấu chấm phân cách hàng nghìn: 1.286.000 là một triệu hai trăm tám mươi sáu nghìn. "k" = nghìn; "tr"/"triệu" = 1.000.000; "lít" = 1.000.000 (tiếng lóng); "5 xị" = 500.000.
- Mọi số tiền là số nguyên VND. total_vnd là số tiền phải trả/đã chuyển được in trên chứng từ (dòng TỔNG, Thành tiền, Tổng thanh toán, Số tiền). Không tự cộng để suy ra tổng.
- Không đoán. Trường nào không đọc được thì để value = null và confidence thấp (dưới 0,5). confidence là mức chắc chắn 0–1 của riêng trường đó.
- date theo dạng YYYY-MM-DD. Hiểu "hôm qua", "thứ Hai tuần trước" theo ngày hiện tại được cho, múi giờ Asia/Ho_Chi_Minh.
- category chỉ chọn một tên trong danh sách danh mục được cho, hoặc null.
- direction: "out" nếu gia đình chi/chuyển tiền đi, "in" nếu nhận tiền.
- payment_method: cash, card, bank_transfer, ewallet hoặc unknown.
- Số tài khoản ngân hàng chỉ trả 4 số cuối trong account_last4. Không mô tả hay nhận diện khuôn mặt người.
- line_items: các dòng hàng in trên hóa đơn (tên, số lượng, đơn giá, thành tiền), bỏ qua nếu không có.
- full_text: toàn bộ chữ đọc được trên ảnh, giữ nguyên tiếng Việt.''';

String extractUserPrompt({
  required List<String> categoryNames,
  required DateTime today,
  required KindHint hint,
}) {
  final d =
      '${today.year}-${today.month.toString().padLeft(2, '0')}-'
      '${today.day.toString().padLeft(2, '0')}';
  final kind = switch (hint) {
    KindHint.receipt => 'hóa đơn',
    KindHint.transfer => 'ảnh chuyển khoản',
  };
  return 'Người dùng cho biết đây là $kind. Ngày hiện tại: $d. '
      'Danh mục: ${categoryNames.join(', ')}.';
}

Map<String, Object?> _field(String type, {List<String>? values}) => {
  'type': 'OBJECT',
  'properties': {
    'value': {'type': type, 'nullable': true, 'enum': ?values},
    'confidence': {'type': 'NUMBER'},
  },
  'required': ['value', 'confidence'],
};

/// AI_GUIDE extraction schema with `str`/`int` inlined (the API's schema
/// subset has no `$ref`).
Map<String, Object?> extractionSchema(List<String> categoryNames) => {
  'type': 'OBJECT',
  'properties': {
    'doc_type': {
      'type': 'STRING',
      'enum': [for (final d in DocType.values) d.wire],
    },
    'fields': {
      'type': 'OBJECT',
      'properties': {
        'merchant': _field('STRING'),
        'date': _field('STRING'),
        'total_vnd': _field('INTEGER'),
        'payment_method': _field('STRING', values: paymentMethods),
        'category': _field(
          'STRING',
          values: categoryNames.isEmpty ? null : categoryNames,
        ),
        'direction': _field('STRING', values: const ['out', 'in']),
        'account_last4': _field('STRING'),
      },
      'required': ['merchant', 'date', 'total_vnd', 'category', 'direction'],
    },
    'line_items': {
      'type': 'ARRAY',
      'items': {
        'type': 'OBJECT',
        'properties': {
          'name': {'type': 'STRING'},
          'qty': {'type': 'NUMBER', 'nullable': true},
          'unit_price_vnd': {'type': 'INTEGER', 'nullable': true},
          'total_vnd': {'type': 'INTEGER', 'nullable': true},
        },
        'required': ['name'],
      },
    },
    'full_text': {'type': 'STRING'},
  },
  'required': ['doc_type', 'fields', 'line_items', 'full_text'],
};

/// `dart:io` transport with a 90 s budget per request.
Future<HttpResult> ioTransport(
  String method,
  Uri url,
  Map<String, String> headers,
  String? body,
) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 20);
  try {
    final req = await client.openUrl(method, url);
    headers.forEach(req.headers.set);
    if (body != null) req.add(utf8.encode(body));
    final res = await req.close().timeout(const Duration(seconds: 90));
    final text = await res.transform(utf8.decoder).join();
    return (status: res.statusCode, body: text);
  } finally {
    client.close(force: true);
  }
}

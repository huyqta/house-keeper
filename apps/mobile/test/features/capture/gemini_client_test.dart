import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/features/capture/data/gemini_client.dart';
import 'package:housekeeper/features/capture/data/image_prep.dart';
import 'package:housekeeper/features/capture/domain/extraction.dart';

const key = 'test-key-0000';

final photo = PreparedImage(
  bytes: Uint8List.fromList([1, 2, 3]),
  sha256: 'abc',
  width: 10,
  height: 10,
);

Map<String, Object?> answer(
  Map<String, Object?> json, {
  bool thought = false,
}) => {
  'candidates': [
    {
      'content': {
        'parts': [
          if (thought) {'text': 'thinking...', 'thought': true},
          {'text': jsonEncode(json)},
        ],
      },
    },
  ],
  'usageMetadata': {'promptTokenCount': 1200, 'candidatesTokenCount': 300},
};

const Map<String, Object> receipt = {
  'doc_type': 'retail_receipt',
  'fields': {
    'merchant': {'value': 'Siêu thị Hoa Sen', 'confidence': 0.95},
    'date': {'value': '2026-12-11', 'confidence': 0.9},
    'total_vnd': {'value': 1286000, 'confidence': 0.97},
    'payment_method': {'value': 'card', 'confidence': 0.6},
    'category': {'value': 'Ăn uống', 'confidence': 0.85},
    'direction': {'value': 'out', 'confidence': 0.99},
  },
  'line_items': [
    {
      'name': 'Sữa tươi 1L',
      'qty': 4,
      'unit_price_vnd': 37000,
      'total_vnd': 148000,
    },
  ],
  'full_text': 'SIÊU THỊ HOA SEN ... TỔNG 1.286.000',
};

class FakeHttp {
  final requests =
      <({String method, Uri url, Map<String, String> headers, String? body})>[];
  final responses = <HttpResult Function()>[];

  Future<HttpResult> call(
    String method,
    Uri url,
    Map<String, String> headers,
    String? body,
  ) async {
    requests.add((method: method, url: url, headers: headers, body: body));
    return responses.removeAt(0)();
  }

  void reply(int status, Object body) =>
      responses.add(() => (status: status, body: jsonEncode(body)));
}

void main() {
  late FakeHttp http;
  late GeminiClient client;
  setUp(() {
    http = FakeHttp();
    client = GeminiClient(transport: http.call);
  });

  Future<GeminiExtractResult> extract() => client.extract(
    apiKey: key,
    model: 'gemini-x-flash',
    image: photo,
    categoryNames: const ['Ăn uống', 'Đi lại'],
    today: DateTime(2026, 12, 13),
  );

  group('extract', () {
    test('sends the photo, schema and key header to generateContent', () async {
      http.reply(200, answer(receipt));
      await extract();
      final r = http.requests.single;
      expect(r.method, 'POST');
      expect(
        r.url.toString(),
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-x-flash:generateContent',
      );
      expect(r.headers['x-goog-api-key'], key);
      expect(r.url.toString(), isNot(contains(key)), reason: 'key not in URL');
      final body = jsonDecode(r.body!) as Map;
      final content = (body['contents'] as List).single as Map;
      final parts = (content['parts'] as List).cast<Map<String, dynamic>>();
      expect(parts.first['inlineData'], {
        'mimeType': 'image/jpeg',
        'data': base64Encode([1, 2, 3]),
      });
      expect(parts.last['text'], contains('Ngày hiện tại: 2026-12-13'));
      expect(parts.last['text'], contains('Ăn uống, Đi lại'));
      final config = body['generationConfig'] as Map;
      expect(config['responseMimeType'], 'application/json');
      final fields =
          ((config['responseSchema'] as Map)['properties'] as Map)['fields']
              as Map;
      final category = (fields['properties'] as Map)['category'] as Map;
      expect(((category['properties'] as Map)['value'] as Map)['enum'], [
        'Ăn uống',
        'Đi lại',
      ]);
      final system = (body['systemInstruction'] as Map)['parts'] as List;
      expect((system.single as Map)['text'], contains('1.286.000'));
    });

    test('parses the answer, skipping thought parts', () async {
      http.reply(200, answer(receipt, thought: true));
      final r = await extract();
      final e = r.extraction;
      expect(e.docType, DocType.retailReceipt);
      expect(e.merchant.value, 'Siêu thị Hoa Sen');
      expect(e.total, const AiValue(1286000, 0.97));
      expect(e.paymentMethod.isUnsure, isTrue);
      expect(e.lineItems.single.total, 148000);
      expect(r.inputTokens, 1200);
      expect(r.model, 'gemini-x-flash');
    });

    test(
      'retries once on unusable output, then fails with badOutput',
      () async {
        http
          ..reply(200, {
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'not json'},
                  ],
                },
              },
            ],
          })
          ..reply(200, answer(receipt));
        expect((await extract()).extraction.total.value, 1286000);
        expect(http.requests, hasLength(2));

        http
          ..reply(200, {'candidates': <Object>[]})
          ..reply(200, {'candidates': <Object>[]});
        await expectLater(
          extract(),
          throwsA(
            isA<GeminiException>().having(
              (e) => e.code,
              'code',
              GeminiErrorCode.badOutput,
            ),
          ),
        );
      },
    );

    final errors = {
      (
        400,
        'INVALID_ARGUMENT',
        'API key not valid. Please pass a valid API key.',
      ): GeminiErrorCode.invalidKey,
      (403, 'PERMISSION_DENIED', 'denied'): GeminiErrorCode.invalidKey,
      (429, 'RESOURCE_EXHAUSTED', 'quota'): GeminiErrorCode.quota,
      (503, 'UNAVAILABLE', 'overloaded'): GeminiErrorCode.server,
    };
    for (final MapEntry(key: input, value: code) in errors.entries) {
      test('HTTP ${input.$1} → ${code.name}', () async {
        http.reply(input.$1, {
          'error': {'code': input.$1, 'status': input.$2, 'message': input.$3},
        });
        await expectLater(
          extract(),
          throwsA(isA<GeminiException>().having((e) => e.code, 'code', code)),
        );
      });
    }

    test('no connection → network', () async {
      http.responses.add(() => throw const SocketException('offline'));
      await expectLater(
        extract(),
        throwsA(
          isA<GeminiException>().having(
            (e) => e.code,
            'code',
            GeminiErrorCode.network,
          ),
        ),
      );
    });
  });

  test('listModels keeps generateContent models, without the prefix', () async {
    http.reply(200, {
      'models': [
        {
          'name': 'models/gemini-9.0-flash',
          'supportedGenerationMethods': ['generateContent'],
        },
        {
          'name': 'models/text-embedding-9',
          'supportedGenerationMethods': ['embedContent'],
        },
      ],
    });
    expect(await client.listModels(key), ['gemini-9.0-flash']);
    expect(http.requests.single.headers['x-goog-api-key'], key);
  });

  test('pickDefaultModel prefers the newest stable flash', () {
    expect(
      pickDefaultModel([
        'gemini-2.5-pro',
        'gemini-2.5-flash',
        'gemini-3-flash',
        'gemini-3.5-flash-lite',
        'gemini-3.5-flash-preview-09-2026',
      ]),
      'gemini-3-flash',
    );
    expect(
      pickDefaultModel(['gemini-4-flash-preview', 'gemini-4-flash-lite']),
      'gemini-4-flash-preview',
    );
    expect(pickDefaultModel(['gemma-3']), 'gemma-3');
    expect(pickDefaultModel([]), isNull);
  });
}

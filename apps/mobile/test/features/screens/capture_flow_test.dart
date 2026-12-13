import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/core/widgets/hk_bottom_nav.dart';
import 'package:housekeeper/features/ai_settings/presentation/ai_settings_screen.dart';
import 'package:housekeeper/features/capture/data/gemini_client.dart';
import 'package:housekeeper/features/capture/presentation/review_screen.dart';
import 'package:housekeeper/features/dashboard/presentation/dashboard_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

const Map<String, Object> receiptAnswer = {
  'doc_type': 'retail_receipt',
  'fields': {
    'merchant': {'value': 'Siêu thị Hoa Sen', 'confidence': 0.95},
    'date': {'value': '2026-12-11', 'confidence': 0.9},
    'total_vnd': {'value': 1286000, 'confidence': 0.97},
    'payment_method': {'value': 'card', 'confidence': 0.6},
    'category': {'value': 'Ăn uống', 'confidence': 0.9},
    'direction': {'value': 'out', 'confidence': 0.99},
  },
  'line_items': [
    {'name': 'Sữa tươi 1L', 'qty': 4, 'total_vnd': 148000},
    {'name': 'Gạo ST25 5kg', 'qty': 1, 'total_vnd': 1138000},
  ],
  'full_text': 'SIÊU THỊ HOA SEN TỔNG 1.286.000',
};

HttpResult ok(Object json) => (status: 200, body: jsonEncode(json));

HttpResult answer(Map<String, Object?> json) => ok({
  'candidates': [
    {
      'content': {
        'parts': [
          {'text': jsonEncode(json)},
        ],
      },
    },
  ],
});

/// Fake Gemini API: lists one model, answers generateContent from a queue
/// (default: [receiptAnswer]).
class FakeGemini {
  final requests = <({Uri url, Map<String, String> headers})>[];
  final generate = <HttpResult>[];
  HttpResult models = ok({
    'models': [
      {
        'name': 'models/gemini-test-flash',
        'supportedGenerationMethods': ['generateContent'],
      },
    ],
  });

  Future<HttpResult> call(
    String method,
    Uri url,
    Map<String, String> headers,
    String? body,
  ) async {
    requests.add((url: url, headers: headers));
    if (method == 'GET') return models;
    return generate.isEmpty ? answer(receiptAnswer) : generate.removeAt(0);
  }
}

extension on WidgetTester {
  /// Photo preparation and AI work take several real-async database
  /// round trips while spinners animate, so pumpAndSettle alone would
  /// never return. Give real time a fixed budget, then settle.
  Future<void> settleAi() async {
    for (var i = 0; i < 30; i++) {
      await runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await pump(const Duration(milliseconds: 50));
    }
    await settleDb();
  }

  Future<void> openCapture() async {
    await tap(find.bySemanticsLabel('Thêm bản ghi'));
    await settleDb();
  }

  Future<void> shoot() async {
    await tap(find.byKey(const Key('capture-shutter')));
    await settleAi();
  }

  Future<void> tapTab(String label) async {
    await tap(
      find.descendant(of: find.byType(HkBottomNav), matching: find.text(label)),
    );
    await settleDb();
  }
}

String fieldText(WidgetTester tester, String key) => tester
    .widget<TextField>(
      find.descendant(
        of: find.byKey(Key(key)),
        matching: find.byType(TextField),
      ),
    )
    .controller!
    .text;

void main() {
  testWidgets('photo → AI suggestion → Lưu → counted in the month', (
    tester,
  ) async {
    final gemini = FakeGemini();
    await tester.pumpHouseKeeper(secrets: geminiReady, gemini: gemini.call);
    await tester.openCapture();
    await tester.shoot();

    expect(find.byType(ReviewScreen), findsOneWidget);
    expect(find.text('AI đã đọc xong'), findsOneWidget);
    expect(find.text('Hóa đơn bán lẻ'), findsOneWidget);
    expect(fieldText(tester, 'review-amount'), '1.286.000');
    expect(fieldText(tester, 'review-merchant'), 'Siêu thị Hoa Sen');
    expect(fieldText(tester, 'review-date'), '11/12/2026');
    expect(fieldText(tester, 'review-category'), 'Ăn uống');
    expect(fieldText(tester, 'review-member'), 'Tôi');
    expect(fieldText(tester, 'review-payment'), 'Thẻ ngân hàng');
    // Only the payment method (0.6) is highlighted.
    expect(find.text('AI chưa chắc chắn'), findsOneWidget);
    expect(find.textContaining('1 trường cần xem lại'), findsOneWidget);
    expect(find.text('Dòng hàng (2)'), findsOneWidget);
    expect(find.text('Sữa tươi 1L × 4'), findsOneWidget);
    expect(find.text('Tổng các dòng hàng khớp tổng tiền'), findsOneWidget);

    // The photo went to Gemini with the user's key, in a header.
    final call = gemini.requests.single;
    expect(call.url.path, endsWith('gemini-test-flash:generateContent'));
    expect(call.headers['x-goog-api-key'], 'test-key-1234');

    // Not counted while pending (rule 4)…
    await tester.tap(find.byKey(const Key('review-save')));
    await tester.settleDb();
    expect(find.byType(DashboardScreen), findsOneWidget);
    // …counted once saved.
    expect(find.textContaining('1.286.000'), findsWidgets);
    await tester.tapTab('Sổ ghi');
    expect(find.text('Siêu thị Hoa Sen'), findsOneWidget);
  });

  testWidgets('without a key the photo waits; adding the key reads it', (
    tester,
  ) async {
    final gemini = FakeGemini();
    await tester.pumpHouseKeeper(gemini: gemini.call);
    await tester.openCapture();
    expect(
      find.textContaining('Chưa có khóa Gemini'),
      findsOneWidget,
      reason: 'warned before taking the photo',
    );
    await tester.shoot();
    expect(find.text('Chờ khóa Gemini'), findsOneWidget);
    expect(gemini.requests, isEmpty, reason: 'nothing sent without a key');

    await tester.tap(find.widgetWithText(TextButton, 'Thêm khóa'));
    await tester.settleDb();
    expect(find.byType(AiSettingsScreen), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('ai-key')),
        matching: find.byType(EditableText),
      ),
      ' AIzaTEST-9876 ',
    );
    await tester.tap(find.byKey(const Key('ai-key-save')));
    await tester.settleAi();
    expect(find.text('Khóa hợp lệ · dùng gemini-test-flash'), findsOneWidget);
    expect(find.text('Khóa đang dùng: ••••9876'), findsOneWidget);
    expect(find.textContaining('AIzaTEST'), findsNothing, reason: 'key hidden');
    expect(gemini.requests.first.headers['x-goog-api-key'], 'AIzaTEST-9876');

    await tester.tap(find.byTooltip('Quay lại'));
    await tester.settleAi();
    expect(find.text('AI đã đọc xong'), findsOneWidget);
    expect(fieldText(tester, 'review-amount'), '1.286.000');
  });

  testWidgets('a failed read explains why, and "Thử lại" reads again', (
    tester,
  ) async {
    final gemini = FakeGemini()
      ..generate.add((
        status: 429,
        body: jsonEncode({
          'error': {'status': 'RESOURCE_EXHAUSTED', 'message': 'quota'},
        }),
      ));
    await tester.pumpHouseKeeper(secrets: geminiReady, gemini: gemini.call);
    await tester.openCapture();
    await tester.shoot();
    expect(find.text('AI chưa đọc được'), findsOneWidget);
    expect(
      find.text('Khóa Gemini đã hết hạn mức, thử lại sau'),
      findsOneWidget,
    );

    // Saving needs an amount the user typed.
    await tester.tap(find.byKey(const Key('review-save')));
    await tester.pump();
    expect(find.text('Số tiền chưa hợp lệ'), findsOneWidget);

    await tester.tap(find.byKey(const Key('review-retry')));
    await tester.settleAi();
    expect(find.text('AI đã đọc xong'), findsOneWidget);
    expect(fieldText(tester, 'review-amount'), '1.286.000');
  });

  testWidgets('the user can correct AI values before saving', (tester) async {
    await tester.pumpHouseKeeper(
      secrets: geminiReady,
      gemini: FakeGemini().call,
    );
    await tester.openCapture();
    await tester.shoot();
    await tester.enterText(find.byKey(const Key('review-amount')), '1tr2');
    await tester.enterText(find.byKey(const Key('review-merchant')), 'Chợ');
    await tester.pump();
    expect(find.text('AI chưa chắc chắn'), findsOneWidget);
    await tester.tap(find.byKey(const Key('review-save')));
    await tester.settleDb();
    await tester.tapTab('Sổ ghi');
    expect(find.text('Chợ'), findsOneWidget);
    expect(find.textContaining('1.200.000'), findsWidgets);
  });

  testWidgets('gallery batch: "1 / 2", skip, then review later from Sổ ghi', (
    tester,
  ) async {
    await tester.pumpHouseKeeper(
      secrets: geminiReady,
      gemini: FakeGemini().call,
    );
    await tester.openCapture();
    await tester.tap(find.byKey(const Key('capture-gallery')));
    await tester.settleAi();
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('Lưu và tiếp (1 còn lại)'), findsOneWidget);

    await tester.tap(find.text('Bỏ qua'));
    await tester.settleDb();
    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.text('Lưu'), findsOneWidget);
    await tester.tap(find.byKey(const Key('review-save')));
    await tester.settleDb();

    await tester.tapTab('Sổ ghi');
    expect(find.text('Chờ duyệt · 1'), findsOneWidget);
    await tester.tap(find.text('Chờ duyệt · 1'));
    await tester.settleDb();
    await tester.tap(find.text('Siêu thị Hoa Sen'));
    await tester.settleDb();
    expect(find.byType(ReviewScreen), findsOneWidget);
    expect(find.text('AI đã đọc xong'), findsOneWidget);
  });

  testWidgets('the same photo twice is stored once', (tester) async {
    final photo = testPhoto(90);
    await tester.pumpHouseKeeper(
      secrets: geminiReady,
      gemini: FakeGemini().call,
      picker: FakePhotoPicker(camera: [photo]),
    );
    await tester.openCapture();
    await tester.shoot();
    await tester.tap(find.text('Bỏ qua'));
    await tester.settleDb();
    await tester.openCapture();
    await tester.shoot();
    expect(find.text('Ảnh này đã có trong sổ'), findsOneWidget);
    expect(find.byType(ReviewScreen), findsOneWidget);
  });

  testWidgets('deleting a capture removes it from the queue', (tester) async {
    await tester.pumpHouseKeeper(
      secrets: geminiReady,
      gemini: FakeGemini().call,
    );
    await tester.openCapture();
    await tester.shoot();
    await tester.ensureVisible(find.text('Xóa ảnh này'));
    await tester.tap(find.text('Xóa ảnh này'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Xóa'));
    await tester.settleDb();
    expect(find.byType(DashboardScreen), findsOneWidget);
    await tester.tapTab('Sổ ghi');
    expect(find.text('Siêu thị Hoa Sen'), findsNothing);
  });

  testWidgets('a wrong key is rejected with a Vietnamese message', (
    tester,
  ) async {
    final gemini = FakeGemini()
      ..models = (
        status: 400,
        body: jsonEncode({
          'error': {
            'status': 'INVALID_ARGUMENT',
            'message': 'API key not valid. Please pass a valid API key.',
          },
        }),
      );
    await tester.pumpHouseKeeper(gemini: gemini.call);
    await tester.tapTab('Thêm');
    expect(find.text('Chưa có khóa Gemini'), findsOneWidget);
    await tester.tap(find.text('Đọc hóa đơn bằng AI'));
    await tester.settleDb();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('ai-key')),
        matching: find.byType(EditableText),
      ),
      'wrong',
    );
    await tester.tap(find.byKey(const Key('ai-key-save')));
    await tester.settleDb();
    expect(
      find.text('Khóa Gemini không hợp lệ hoặc đã bị thu hồi'),
      findsOneWidget,
    );
    expect(find.textContaining('Khóa đang dùng'), findsNothing);
  });

  testWidgets('golden: review page (mockup 3)', (tester) async {
    await tester.pumpHouseKeeper(
      secrets: geminiReady,
      gemini: FakeGemini().call,
    );
    await tester.openCapture();
    await tester.shoot();
    await expectLater(
      find.byType(ReviewScreen),
      matchesGoldenFile('goldens/review.png'),
    );
  });

  testWidgets('golden: capture page without a key (mockup 2)', (tester) async {
    await tester.pumpHouseKeeper();
    await tester.openCapture();
    await expectLater(
      find.byType(Scaffold).last,
      matchesGoldenFile('goldens/capture.png'),
    );
  });
}

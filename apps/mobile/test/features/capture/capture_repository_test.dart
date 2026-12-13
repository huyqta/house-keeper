import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/core/db/app_database.dart';
import 'package:housekeeper/core/utils/date_vi.dart';
import 'package:housekeeper/core/utils/money.dart';
import 'package:housekeeper/features/capture/data/capture_repository.dart';
import 'package:housekeeper/features/capture/data/gemini_client.dart';
import 'package:housekeeper/features/capture/data/image_prep.dart';
import 'package:housekeeper/features/capture/data/photo_files.dart';
import 'package:housekeeper/features/capture/domain/extraction.dart';
import 'package:housekeeper/features/capture/domain/review.dart';
import 'package:housekeeper/features/household/data/local_household_repository.dart';
import 'package:housekeeper/features/ledger/data/drift_ledger_repository.dart';
import 'package:housekeeper/features/ledger/domain/ledger_models.dart';

PreparedImage photo(int seed) {
  final bytes = Uint8List.fromList(List.generate(64, (i) => (i * seed) % 256));
  return PreparedImage(
    bytes: bytes,
    sha256: seed.toRadixString(16).padLeft(64, '0'),
    width: 100,
    height: 200,
  );
}

GeminiExtractResult result({
  int? total = 1286000,
  String? category = 'Ăn uống',
  List<ExtractedLine> lines = const [],
  String direction = 'out',
}) => GeminiExtractResult(
  model: 'gemini-test-flash',
  extraction: Extraction(
    docType: DocType.retailReceipt,
    merchant: const AiValue('Siêu thị Hoa Sen', 0.95),
    date: const AiValue('2026-12-11', 0.9),
    total: AiValue(total, 0.97),
    category: AiValue(category, 0.85),
    paymentMethod: const AiValue('card', 0.6),
    direction: AiValue(direction, 0.99),
    lineItems: lines,
    fullText: 'TỔNG 1.286.000',
  ),
);

void main() {
  late AppDatabase db;
  late Directory dir;
  late CaptureRepository repo;
  late DriftLedgerRepository ledger;
  final now = DateTime(2026, 12, 13, 19);

  setUp(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    dir = await Directory.systemTemp.createTemp('hk_capture');
    final h = await LocalHouseholdRepository(db).ensureLocalHousehold(
      defaultHouseholdName: 'Nhà',
      defaultMemberName: 'Tôi',
    );
    repo = CaptureRepository(
      db,
      householdId: h.id,
      memberId: h.memberId,
      files: PhotoFiles(() async => dir),
      clock: () => now,
    );
    ledger = DriftLedgerRepository(
      db,
      householdId: h.id,
      memberId: h.memberId,
      clock: () => now,
    );
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  test('a photo becomes a queued, pending entry with its file', () async {
    final r = await repo.addPhoto(photo(1), KindHint.receipt);
    expect(r.duplicate, isFalse);
    final entry = await db.select(db.entries).getSingle();
    expect(entry.status, 'pending_review');
    expect(entry.source, 'camera');
    expect(entry.aiState, 'queued');
    expect(await repo.queuedEntryIds(), [r.entryId]);
    final asset = await db.select(db.assets).getSingle();
    expect(
      File('${dir.path}/${asset.localPath}').readAsBytesSync(),
      photo(1).bytes,
    );
    expect(await db.select(db.entryAssets).get(), hasLength(1));

    final input = (await repo.analysisInput(r.entryId))!;
    expect(input.image.bytes, photo(1).bytes);
    expect(input.categoryNames, contains('Ăn uống'));
  });

  test('the same photo is stored once (rule 3)', () async {
    final a = await repo.addPhoto(photo(1), KindHint.receipt);
    final b = await repo.addPhoto(photo(1), KindHint.receipt);
    expect(b.duplicate, isTrue);
    expect(b.entryId, a.entryId);
    expect(await db.select(db.assets).get(), hasLength(1));
    expect(await db.select(db.entries).get(), hasLength(1));
  });

  test('a discarded photo can be captured again, reusing its asset', () async {
    final a = await repo.addPhoto(photo(1), KindHint.receipt);
    await repo.discard(a.entryId);
    final b = await repo.addPhoto(photo(1), KindHint.receipt);
    expect(b.duplicate, isFalse);
    expect(b.entryId, isNot(a.entryId));
    expect(await db.select(db.assets).get(), hasLength(1));
  });

  test('saveAnalysis fills suggestions but keeps the entry pending', () async {
    final id = (await repo.addPhoto(photo(1), KindHint.receipt)).entryId;
    await repo.saveAnalysis(
      id,
      result(
        lines: const [
          ExtractedLine(name: 'Sữa', qty: 4, total: 148000),
          ExtractedLine(name: 'Gạo', total: 1138000),
        ],
      ),
    );
    final item = (await repo.watchReview(id).first)!;
    expect(item.confirmed, isFalse);
    expect(item.aiState, AiState.done);
    expect(item.amount, const Money(1286000));
    expect(item.merchant, 'Siêu thị Hoa Sen');
    expect(item.date, DateTime(2026, 12, 11));
    expect(item.categoryId, isNotNull);
    expect(item.paymentMethod, 'card');
    expect(item.lines.map((l) => l.name), ['Sữa', 'Gạo']);
    expect(item.lineSum, const Money(1286000));
    expect(item.linesMatchTotal, isTrue);
    expect(item.extraction!.total.confidence, 0.97);
    expect(item.unsureCount, 1, reason: 'payment method 0.6');
    final entry = await db.select(db.entries).getSingle();
    expect(entry.aiModel, 'gemini-test-flash');
    expect(entry.status, 'pending_review');
    expect(await repo.queuedEntryIds(), isEmpty);
  });

  test('line items that disagree lower the total confidence', () async {
    final id = (await repo.addPhoto(photo(1), KindHint.receipt)).entryId;
    await repo.saveAnalysis(
      id,
      result(lines: const [ExtractedLine(name: 'Sữa', total: 148000)]),
    );
    final item = (await repo.watchReview(id).first)!;
    expect(item.extraction!.total.confidence, 0.5);
    expect(item.linesMatchTotal, isFalse);
  });

  test('money received becomes income', () async {
    final id = (await repo.addPhoto(photo(1), KindHint.transfer)).entryId;
    await repo.saveAnalysis(id, result(direction: 'in', category: null));
    final item = (await repo.watchReview(id).first)!;
    expect(item.type, TxType.income);
    expect(item.categoryId, isNull);
  });

  test('pending captures do not count in totals until confirmed', () async {
    final id = (await repo.addPhoto(photo(1), KindHint.receipt)).entryId;
    await repo.saveAnalysis(id, result());
    const month = YearMonth(2026, 12);
    var s = await ledger.watchSummary(month).first;
    expect(s.expense, Money.zero);
    expect(s.pendingCount, 1);
    expect(await repo.watchPendingIds().first, [id]);

    final members = await repo.watchMembers().first;
    await repo.confirm(
      id,
      ReviewEdits(
        type: TxType.expense,
        amount: const Money(1200000),
        merchant: ' Hoa Sen ',
        date: DateTime(2026, 12, 10),
        memberId: members.single.id,
      ),
    );
    s = await ledger.watchSummary(month).first;
    expect(s.expense, const Money(1200000));
    expect(s.pendingCount, 0);
    expect(await repo.watchPendingIds().first, isEmpty);
    final e = (await ledger.getEntry(id))!;
    expect(e.title, 'Hoa Sen');
    expect(e.date, DateTime(2026, 12, 10));
    expect(e.isPending, isFalse);
  });

  test('confirm rejects an empty amount or name', () async {
    final id = (await repo.addPhoto(photo(1), KindHint.receipt)).entryId;
    final edits = ReviewEdits(
      type: TxType.expense,
      amount: Money.zero,
      merchant: 'X',
      date: now,
    );
    expect(() => repo.confirm(id, edits), throwsArgumentError);
  });

  test('results arriving after the user saved are ignored', () async {
    final id = (await repo.addPhoto(photo(1), KindHint.receipt)).entryId;
    await repo.confirm(
      id,
      ReviewEdits(
        type: TxType.expense,
        amount: const Money(5000),
        merchant: 'Tay',
        date: now,
      ),
    );
    await repo.saveAnalysis(id, result());
    expect((await repo.watchReview(id).first)!.amount, const Money(5000));
  });

  test('failed analysis is recorded and can be retried', () async {
    final id = (await repo.addPhoto(photo(1), KindHint.receipt)).entryId;
    await repo.markFailed(id, GeminiErrorCode.network);
    var item = (await repo.watchReview(id).first)!;
    expect(item.aiState, AiState.failed);
    expect(item.aiError, 'network');
    expect(await repo.queuedEntryIds(), isEmpty);
    await repo.requeue(id);
    item = (await repo.watchReview(id).first)!;
    expect(item.aiState, AiState.queued);
    expect(await repo.queuedEntryIds(), [id]);
  });

  test('every write is queued for sync, without device-only columns', () async {
    final id = (await repo.addPhoto(photo(1), KindHint.receipt)).entryId;
    await repo.saveAnalysis(
      id,
      result(lines: const [ExtractedLine(name: 'A', total: 1)]),
    );
    final rows = await db.select(db.outbox).get();
    expect(
      rows.map((r) => r.entity).toSet(),
      containsAll([
        'assets',
        'asset_upload',
        'entries',
        'entry_assets',
        'transactions',
        'line_items',
      ]),
    );
    for (final r in rows) {
      final payload = jsonDecode(r.payload) as Map;
      expect(payload.containsKey('ai_state'), isFalse);
      expect(payload.containsKey('local_path'), isFalse);
    }
    expect(DateVi.iso(now), '2026-12-13');
  });
}

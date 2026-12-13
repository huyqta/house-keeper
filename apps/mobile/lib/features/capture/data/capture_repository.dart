import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:housekeeper/core/db/app_database.dart';
import 'package:housekeeper/core/db/outbox.dart';
import 'package:housekeeper/core/utils/date_vi.dart';
import 'package:housekeeper/core/utils/money.dart';
import 'package:housekeeper/core/utils/uuid_v7.dart';
import 'package:housekeeper/features/capture/data/gemini_client.dart';
import 'package:housekeeper/features/capture/data/image_prep.dart';
import 'package:housekeeper/features/capture/data/photo_files.dart';
import 'package:housekeeper/features/capture/domain/extraction.dart';
import 'package:housekeeper/features/capture/domain/review.dart';
import 'package:housekeeper/features/ledger/domain/ledger_models.dart';

/// What the analyser needs for one queued photo.
typedef AnalysisInput = ({
  String entryId,
  PreparedImage image,
  KindHint hint,
  List<String> categoryNames,
});

/// Photos → pending entries → AI results → user review, all on the device.
class CaptureRepository {
  new(
    this._db, {
    required this.householdId,
    required this.memberId,
    required this._files,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final PhotoFiles _files;
  final String householdId;
  final String memberId;
  final DateTime Function() _clock;

  // --------------------------------------------------------------- capture

  /// Stores a prepared photo once (rule 3) and creates a pending entry
  /// queued for analysis. A photo already in the household returns its
  /// existing entry instead.
  Future<CaptureResult> addPhoto(PreparedImage image, KindHint hint) async {
    final existing = await _entryForSha(image.sha256);
    if (existing != null) return CaptureResult(existing, duplicate: true);
    // Stored before but its entry was discarded: reuse the asset row.
    final oldAsset =
        await (_db.select(_db.assets)..where(
              (a) =>
                  a.householdId.equals(householdId) &
                  a.sha256.equals(image.sha256),
            ))
            .getSingleOrNull();

    final fileName = '${image.sha256}.jpg';
    await _files.write(fileName, image.bytes);

    final now = _clock();
    final today = DateVi.iso(now);
    final assetId = oldAsset?.id ?? uuidV7();
    final entryId = uuidV7();
    final txId = uuidV7();
    await _db.transaction(() async {
      final asset = AssetsCompanion.insert(
        id: assetId,
        householdId: householdId,
        sha256: image.sha256,
        mime: image.mime,
        bytes: image.bytes.length,
        width: Value(image.width),
        height: Value(image.height),
        localPath: fileName,
        createdAt: Value(now),
        updatedAt: Value(now),
      );
      final entry = EntriesCompanion.insert(
        id: entryId,
        householdId: householdId,
        kind: hint == KindHint.transfer ? 'transfer' : 'receipt',
        occurredOn: Value(today),
        source: 'camera',
        // AI output waits for the user's Save (rule 4).
        status: const Value('pending_review'),
        createdBy: Value(memberId),
        aiState: Value(AiState.queued.name),
        createdAt: Value(now),
        updatedAt: Value(now),
      );
      final link = EntryAssetsCompanion.insert(
        entryId: entryId,
        assetId: assetId,
        householdId: householdId,
        createdAt: Value(now),
        updatedAt: Value(now),
      );
      // Amount 0 until AI or the user fills it in.
      final tx = TransactionsCompanion.insert(
        id: txId,
        householdId: householdId,
        entryId: entryId,
        type: TxType.expense.name,
        amount: 0,
        memberId: Value(memberId),
        paidOn: today,
        createdAt: Value(now),
        updatedAt: Value(now),
      );
      if (oldAsset == null) await _db.into(_db.assets).insert(asset);
      await _db.into(_db.entries).insert(entry);
      await _db.into(_db.entryAssets).insert(link);
      await _db.into(_db.transactions).insert(tx);
      if (oldAsset == null) {
        final assetCols = asset.toColumns(false)..remove('local_path');
        await enqueueOutbox(_db, 'assets', assetId, assetCols);
        await enqueueOutbox(_db, 'asset_upload', assetId, {
          'sha256': Variable(image.sha256),
        }, op: 'asset_upload');
      }
      await enqueueOutbox(_db, 'entries', entryId, _syncable(entry));
      await enqueueOutbox(
        _db,
        'entry_assets',
        entryId,
        link.toColumns(false),
        keyColumn: 'entry_id',
      );
      await enqueueOutbox(_db, 'transactions', txId, tx.toColumns(false));
    });
    return CaptureResult(entryId);
  }

  Future<String?> _entryForSha(String sha) async {
    final row = await _db
        .customSelect(
          'SELECT ea.entry_id FROM assets a '
          'JOIN entry_assets ea ON ea.asset_id = a.id '
          'JOIN entries e ON e.id = ea.entry_id AND e.deleted_at IS NULL '
          'WHERE a.household_id = ? AND a.sha256 = ? LIMIT 1',
          variables: [Variable(householdId), Variable(sha)],
          readsFrom: {_db.assets, _db.entryAssets, _db.entries},
        )
        .getSingleOrNull();
    return row?.read<String>('entry_id');
  }

  // -------------------------------------------------------------- analysis

  /// Entries still waiting for AI, oldest first.
  Future<List<String>> queuedEntryIds() async {
    final rows =
        await (_db.select(_db.entries)
              ..where(
                (e) =>
                    e.householdId.equals(householdId) &
                    e.deletedAt.isNull() &
                    e.aiState.equals(AiState.queued.name),
              )
              ..orderBy([(e) => OrderingTerm.asc(e.createdAt)]))
            .get();
    return [for (final r in rows) r.id];
  }

  Future<AnalysisInput?> analysisInput(String entryId) async {
    final row = await _db
        .customSelect(
          'SELECT e.kind, a.local_path, a.sha256, a.width, a.height '
          'FROM entries e '
          'JOIN entry_assets ea ON ea.entry_id = e.id '
          'JOIN assets a ON a.id = ea.asset_id '
          'WHERE e.id = ? AND e.deleted_at IS NULL '
          'ORDER BY ea.position LIMIT 1',
          variables: [Variable(entryId)],
          readsFrom: {_db.entries, _db.entryAssets, _db.assets},
        )
        .getSingleOrNull();
    if (row == null) return null;
    final bytes = await _files.read(row.read<String>('local_path'));
    return (
      entryId: entryId,
      image: PreparedImage(
        bytes: bytes,
        sha256: row.read<String>('sha256'),
        width: row.read<int?>('width') ?? 0,
        height: row.read<int?>('height') ?? 0,
      ),
      hint: row.read<String>('kind') == 'transfer'
          ? KindHint.transfer
          : KindHint.receipt,
      categoryNames: await _categoryNames(),
    );
  }

  Future<List<String>> _categoryNames() async {
    final rows =
        await (_db.select(_db.categories)
              ..where(
                (c) => c.householdId.equals(householdId) & c.deletedAt.isNull(),
              )
              ..orderBy([(c) => OrderingTerm.asc(c.position)]))
            .get();
    return [for (final c in rows) c.name];
  }

  /// Writes the AI result as the entry's suggested values. The entry stays
  /// pending_review (rule 4). Confidence checks use a SQL line sum.
  Future<void> saveAnalysis(String entryId, GeminiExtractResult result) {
    final now = _clock();
    return _db.transaction(() async {
      final entry = await (_db.select(
        _db.entries,
      )..where((e) => e.id.equals(entryId))).getSingleOrNull();
      // The user may have discarded or already saved it meanwhile.
      if (entry == null ||
          entry.deletedAt != null ||
          entry.status == 'confirmed') {
        return;
      }
      final tx = await (_db.select(
        _db.transactions,
      )..where((t) => t.entryId.equals(entryId))).getSingle();
      final raw = result.extraction;

      // Replace line items.
      await (_db.delete(
        _db.lineItems,
      )..where((l) => l.transactionId.equals(tx.id))).go();
      var pos = 0;
      for (final l in raw.lineItems.where((l) => l.name.isNotEmpty)) {
        final li = LineItemsCompanion.insert(
          id: uuidV7(),
          householdId: householdId,
          transactionId: tx.id,
          name: l.name,
          qty: Value(l.qty),
          unitPrice: Value(l.unitPrice),
          total: Value(l.total),
          position: Value(pos++),
          createdAt: Value(now),
          updatedAt: Value(now),
        );
        await _db.into(_db.lineItems).insert(li);
        await enqueueOutbox(
          _db,
          'line_items',
          li.id.value,
          li.toColumns(false),
        );
      }

      final checked = checkExtraction(
        raw,
        today: now,
        categoryNames: await _categoryNames(),
        lineSum: (await _lineSum(tx.id))?.vnd,
      );
      final categoryId = await _categoryId(checked.category.value);
      final date = checked.date.value ?? DateVi.iso(now);

      final entryUpdate = EntriesCompanion(
        kind: Value(switch (checked.docType) {
          DocType.bankTransfer => 'transfer',
          DocType.utilityBill => 'bill',
          _ => entry.kind,
        }),
        title: Value(checked.merchant.value),
        bodyText: Value(checked.fullText.isEmpty ? null : checked.fullText),
        occurredOn: Value(date),
        aiModel: Value(result.model),
        aiConfidence: Value(checked.overallConfidence),
        aiRaw: Value(jsonEncode(checked.toJson())),
        aiState: Value(AiState.done.name),
        updatedAt: Value(now),
      );
      await (_db.update(
        _db.entries,
      )..where((e) => e.id.equals(entryId))).write(entryUpdate);
      final txUpdate = TransactionsCompanion(
        type: Value(checked.isIncome ? 'income' : 'expense'),
        amount: Value(checked.total.value ?? 0),
        categoryId: Value(categoryId),
        merchant: Value(checked.merchant.value),
        paidOn: Value(date),
        paymentMethod: Value(checked.paymentMethod.value),
        updatedAt: Value(now),
      );
      await (_db.update(
        _db.transactions,
      )..where((t) => t.id.equals(tx.id))).write(txUpdate);
      await enqueueOutbox(_db, 'entries', entryId, _syncable(entryUpdate));
      await enqueueOutbox(
        _db,
        'transactions',
        tx.id,
        txUpdate.toColumns(false),
      );
    });
  }

  /// Records why analysis failed; the user can retry from the review page.
  Future<void> markFailed(String entryId, GeminiErrorCode code) =>
      (_db.update(_db.entries)..where((e) => e.id.equals(entryId))).write(
        EntriesCompanion(
          aiState: Value(AiState.failed.name),
          aiRaw: Value(jsonEncode({'error': code.name})),
          updatedAt: Value(_clock()),
        ),
      );

  /// Puts a failed entry back in the queue.
  Future<void> requeue(String entryId) =>
      (_db.update(_db.entries)..where((e) => e.id.equals(entryId))).write(
        EntriesCompanion(
          aiState: Value(AiState.queued.name),
          aiRaw: const Value(null),
          updatedAt: Value(_clock()),
        ),
      );

  // ---------------------------------------------------------------- review

  Stream<ReviewItem?> watchReview(String entryId) {
    final q = _db.customSelect(
      '''
      SELECT e.id, e.status, e.ai_state, e.ai_raw, e.title, e.deleted_at,
        t.id AS tx_id, t.type, t.amount, t.paid_on, t.merchant,
        t.category_id, t.member_id, t.payment_method,
        (SELECT a.local_path FROM entry_assets ea
           JOIN assets a ON a.id = ea.asset_id
           WHERE ea.entry_id = e.id ORDER BY ea.position LIMIT 1) AS image,
        (SELECT SUM(l.total) FROM line_items l
           WHERE l.transaction_id = t.id AND l.deleted_at IS NULL) AS line_sum
      FROM entries e
      JOIN transactions t ON t.entry_id = e.id AND t.deleted_at IS NULL
      WHERE e.id = ?
      ''',
      variables: [Variable(entryId)],
      readsFrom: {
        _db.entries,
        _db.transactions,
        _db.entryAssets,
        _db.assets,
        _db.lineItems,
      },
    );
    return q.watchSingleOrNull().asyncMap((r) async {
      if (r == null || r.read<DateTime?>('deleted_at') != null) return null;
      final raw = r.read<String?>('ai_raw');
      final json = raw == null ? null : jsonDecode(raw);
      final isResult = json is Map && json.containsKey('doc_type');
      final lines =
          await (_db.select(_db.lineItems)
                ..where(
                  (l) =>
                      l.transactionId.equals(r.read<String>('tx_id')) &
                      l.deletedAt.isNull(),
                )
                ..orderBy([(l) => OrderingTerm.asc(l.position)]))
              .get();
      final lineSum = r.read<int?>('line_sum');
      return ReviewItem(
        entryId: entryId,
        confirmed: r.read<String>('status') == 'confirmed',
        aiState: AiState.parse(r.read<String?>('ai_state')),
        aiError: json is Map && json['error'] is String
            ? json['error'] as String
            : null,
        imageFile: r.read<String?>('image'),
        extraction: isResult ? Extraction.fromJson(json) : null,
        type: r.read<String>('type') == 'income'
            ? TxType.income
            : TxType.expense,
        amount: Money(r.read<int>('amount')),
        date: DateVi.parseIso(r.read<String>('paid_on')),
        merchant: r.read<String?>('merchant') ?? r.read<String?>('title'),
        categoryId: r.read<String?>('category_id'),
        memberId: r.read<String?>('member_id'),
        paymentMethod: r.read<String?>('payment_method'),
        lines: [
          for (final l in lines)
            ReviewLine(
              name: l.name,
              qty: l.qty,
              total: l.total == null ? null : Money(l.total!),
            ),
        ],
        lineSum: lineSum == null ? null : Money(lineSum),
      );
    });
  }

  /// Saves the user's values and confirms the entry (rule 4).
  Future<void> confirm(String entryId, ReviewEdits edits) {
    if (edits.amount.vnd <= 0) {
      throw ArgumentError.value(edits.amount.vnd, 'amount', 'must be > 0');
    }
    final merchant = edits.merchant.trim();
    if (merchant.isEmpty) {
      throw ArgumentError.value(
        edits.merchant,
        'merchant',
        'must not be empty',
      );
    }
    final now = _clock();
    final date = DateVi.iso(edits.date);
    return _db.transaction(() async {
      final entry = EntriesCompanion(
        title: Value(merchant),
        occurredOn: Value(date),
        status: const Value('confirmed'),
        updatedAt: Value(now),
      );
      await (_db.update(
        _db.entries,
      )..where((e) => e.id.equals(entryId))).write(entry);
      final tx = TransactionsCompanion(
        type: Value(edits.type.name),
        amount: Value(edits.amount.vnd),
        merchant: Value(merchant),
        categoryId: Value(edits.categoryId),
        memberId: Value(edits.memberId),
        paymentMethod: Value(edits.paymentMethod),
        paidOn: Value(date),
        updatedAt: Value(now),
      );
      await (_db.update(
        _db.transactions,
      )..where((t) => t.entryId.equals(entryId))).write(tx);
      await enqueueOutbox(_db, 'entries', entryId, entry.toColumns(false));
      await enqueueOutbox(
        _db,
        'transactions',
        entryId,
        tx.toColumns(false),
        keyColumn: 'entry_id',
      );
    });
  }

  /// Throws the capture away (soft delete, like the ledger).
  Future<void> discard(String entryId) {
    final now = _clock();
    return _db.transaction(() async {
      await (_db.update(_db.entries)..where((e) => e.id.equals(entryId))).write(
        EntriesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      await (_db.update(
        _db.transactions,
      )..where((t) => t.entryId.equals(entryId))).write(
        TransactionsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      await enqueueOutbox(_db, 'entries', entryId, {
        'deleted_at': Variable(now),
      }, op: 'delete');
    });
  }

  /// Pending entries made from photos, oldest first (review queue).
  Stream<List<String>> watchPendingIds() {
    final q = _db.customSelect(
      'SELECT e.id FROM entries e '
      'WHERE e.household_id = ? AND e.deleted_at IS NULL '
      "AND e.status = 'pending_review' AND e.ai_state IS NOT NULL "
      'ORDER BY e.created_at',
      variables: [Variable(householdId)],
      readsFrom: {_db.entries},
    );
    return q.watch().map(
      (rows) => [for (final r in rows) r.read<String>('id')],
    );
  }

  Stream<List<MemberOption>> watchMembers() {
    final q = _db.select(_db.members)
      ..where((m) => m.householdId.equals(householdId) & m.deletedAt.isNull())
      ..orderBy([(m) => OrderingTerm.asc(m.createdAt)]);
    return q.watch().map(
      (rows) => [for (final m in rows) MemberOption(m.id, m.displayName)],
    );
  }

  // --------------------------------------------------------------- helpers

  Future<Money?> _lineSum(String txId) async {
    final r = await _db
        .customSelect(
          'SELECT SUM(total) AS s FROM line_items '
          'WHERE transaction_id = ? AND deleted_at IS NULL',
          variables: [Variable(txId)],
          readsFrom: {_db.lineItems},
        )
        .getSingle();
    final s = r.read<int?>('s');
    return s == null ? null : Money(s);
  }

  Future<String?> _categoryId(String? name) async {
    if (name == null) return null;
    final c =
        await (_db.select(_db.categories)
              ..where(
                (c) =>
                    c.householdId.equals(householdId) &
                    c.name.equals(name) &
                    c.deletedAt.isNull(),
              )
              ..limit(1))
            .getSingleOrNull();
    return c?.id;
  }

  /// Entry columns that exist on the server (ai_state is device-only).
  static Map<String, Expression<Object>> _syncable(EntriesCompanion e) =>
      e.toColumns(false)..remove('ai_state');
}

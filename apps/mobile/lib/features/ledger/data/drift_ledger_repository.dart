import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:housekeeper/core/db/app_database.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/utils/date_vi.dart';
import 'package:housekeeper/core/utils/money.dart';
import 'package:housekeeper/core/utils/uuid_v7.dart';
import 'package:housekeeper/features/ledger/domain/ledger_models.dart';
import 'package:housekeeper/features/ledger/domain/ledger_repository.dart';

/// Ledger backed by the on-device SQLite database. Every write also queues
/// an outbox row so the sync engine (task #5) can push it later.
class DriftLedgerRepository implements LedgerRepository {
  new(
    this._db, {
    required this.householdId,
    required this.memberId,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final String householdId;
  final String memberId;
  final DateTime Function() _clock;

  // ------------------------------------------------------------------ reads

  JoinedSelectStatement<HasResultSet, dynamic> _entryQuery() {
    final e = _db.entries;
    final t = _db.transactions;
    return _db.select(e).join([
      innerJoin(t, t.entryId.equalsExp(e.id) & t.deletedAt.isNull()),
      leftOuterJoin(_db.categories, _db.categories.id.equalsExp(t.categoryId)),
      leftOuterJoin(_db.members, _db.members.id.equalsExp(t.memberId)),
    ])..where(e.householdId.equals(householdId) & e.deletedAt.isNull());
  }

  @override
  Stream<List<LedgerEntry>> watchEntries(
    YearMonth month, {
    LedgerFilter filter = LedgerFilter.all,
    String query = '',
  }) {
    final e = _db.entries;
    final t = _db.transactions;
    final q = _entryQuery()
      ..where(
        t.paidOn.isBiggerOrEqualValue(month.startIso) &
            t.paidOn.isSmallerThanValue(month.endIso),
      );
    switch (filter) {
      case LedgerFilter.all:
        break;
      case LedgerFilter.expense:
        q.where(t.type.equals('expense'));
      case LedgerFilter.income:
        q.where(t.type.equals('income'));
      case LedgerFilter.pending:
        q.where(e.status.equals('pending_review'));
      case LedgerFilter.zalo:
        q.where(e.source.equals('zalo_import'));
    }
    final needle = query.trim();
    if (needle.isNotEmpty) {
      final like = '%${needle.replaceAll('%', r'\%')}%';
      q.where(e.title.like(like) | t.note.like(like) | t.merchant.like(like));
    }
    q.orderBy([
      OrderingTerm.desc(t.paidOn),
      OrderingTerm.desc(e.createdAt),
      OrderingTerm.desc(e.id),
    ]);
    return q.watch().map((rows) => rows.map(_mapEntry).toList());
  }

  LedgerEntry _mapEntry(TypedResult row) {
    final e = row.readTable(_db.entries);
    final t = row.readTable(_db.transactions);
    final c = row.readTableOrNull(_db.categories);
    final m = row.readTableOrNull(_db.members);
    return LedgerEntry(
      id: e.id,
      title: e.title ?? '',
      amount: Money(t.amount),
      type: t.type == 'income' ? TxType.income : TxType.expense,
      date: DateVi.parseIso(t.paidOn),
      source: _source(e.source),
      status: e.status == 'confirmed'
          ? EntryStatus.confirmed
          : EntryStatus.pendingReview,
      category: c == null ? null : _mapCategory(c),
      memberName: m?.displayName,
      note: t.note,
    );
  }

  static EntrySource _source(String s) => switch (s) {
    'camera' => EntrySource.camera,
    'voice' => EntrySource.voice,
    'share' => EntrySource.share,
    'zalo_import' => EntrySource.zaloImport,
    _ => EntrySource.text,
  };

  Category _mapCategory(CategoryRow c) => Category(
    id: c.id,
    name: c.name,
    type: c.type == 'income' ? TxType.income : TxType.expense,
    tone: CategoryToneKey.values.firstWhere(
      (k) => k.name == c.icon,
      orElse: () => CategoryToneKey.utilities,
    ),
    monthlyBudget: c.monthlyBudget == null ? null : Money(c.monthlyBudget!),
  );

  @override
  Stream<MonthSummary> watchSummary(YearMonth month) {
    // All arithmetic happens in SQL (AI_GUIDE rule 5).
    final sums = _db.customSelect(
      '''
      SELECT
        COALESCE(SUM(CASE WHEN t.type = 'expense' THEN t.amount END), 0) AS expense,
        COALESCE(SUM(CASE WHEN t.type = 'income' THEN t.amount END), 0) AS income,
        (SELECT COALESCE(SUM(monthly_budget), 0) FROM categories
           WHERE household_id = ?1 AND deleted_at IS NULL AND type = 'expense') AS budget,
        (SELECT COUNT(*) FROM entries
           WHERE household_id = ?1 AND deleted_at IS NULL AND status = 'pending_review') AS pending
      FROM transactions t
      JOIN entries e ON e.id = t.entry_id AND e.deleted_at IS NULL
      WHERE t.household_id = ?1 AND t.deleted_at IS NULL
        AND t.paid_on >= ?2 AND t.paid_on < ?3
      ''',
      variables: [
        Variable.withString(householdId),
        Variable.withString(month.startIso),
        Variable.withString(month.endIso),
      ],
      readsFrom: {_db.transactions, _db.entries, _db.categories},
    );
    return sums.watchSingle().map(
      (r) => MonthSummary(
        expense: Money(r.read<int>('expense')),
        income: Money(r.read<int>('income')),
        budget: Money(r.read<int>('budget')),
        pendingCount: r.read<int>('pending'),
      ),
    );
  }

  @override
  Stream<List<CategorySpend>> watchCategorySpend(YearMonth month) {
    final q = _db.customSelect(
      '''
      SELECT c.*, SUM(t.amount) AS spent
      FROM transactions t
      JOIN entries e ON e.id = t.entry_id AND e.deleted_at IS NULL
      JOIN categories c ON c.id = t.category_id
      WHERE t.household_id = ?1 AND t.deleted_at IS NULL AND t.type = 'expense'
        AND t.paid_on >= ?2 AND t.paid_on < ?3
      GROUP BY c.id
      HAVING spent > 0
      ORDER BY spent DESC, c.position
      ''',
      variables: [
        Variable.withString(householdId),
        Variable.withString(month.startIso),
        Variable.withString(month.endIso),
      ],
      readsFrom: {_db.transactions, _db.entries, _db.categories},
    );
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          CategorySpend(
            category: _mapCategory(_db.categories.map(r.data)),
            amount: Money(r.read<int>('spent')),
          ),
      ],
    );
  }

  @override
  Stream<List<Category>> watchCategories() {
    final q = _db.select(_db.categories)
      ..where((c) => c.householdId.equals(householdId) & c.deletedAt.isNull())
      ..orderBy([(c) => OrderingTerm.asc(c.position)]);
    return q.watch().map((rows) => rows.map(_mapCategory).toList());
  }

  @override
  Future<LedgerEntry?> getEntry(String id) async {
    final q = _entryQuery()..where(_db.entries.id.equals(id));
    final row = await q.getSingleOrNull();
    return row == null ? null : _mapEntry(row);
  }

  // ----------------------------------------------------------------- writes

  @override
  Future<String> addEntry(EntryDraft draft) {
    _validate(draft);
    final entryId = uuidV7();
    final txId = uuidV7();
    final now = _clock();
    final paidOn = DateVi.iso(draft.date);
    return _db.transaction(() async {
      final entry = EntriesCompanion.insert(
        id: entryId,
        householdId: householdId,
        kind: 'note',
        title: Value(draft.title.trim()),
        occurredOn: Value(paidOn),
        source: 'text',
        // Typed by the user, so nothing to review (rule 4 is for AI output).
        status: const Value('confirmed'),
        createdBy: Value(memberId),
        createdAt: Value(now),
        updatedAt: Value(now),
      );
      final tx = TransactionsCompanion.insert(
        id: txId,
        householdId: householdId,
        entryId: entryId,
        type: draft.type.name,
        amount: draft.amount.vnd,
        categoryId: Value(draft.categoryId),
        memberId: Value(memberId),
        paidOn: paidOn,
        note: Value(_blankToNull(draft.note)),
        createdAt: Value(now),
        updatedAt: Value(now),
      );
      await _db.into(_db.entries).insert(entry);
      await _db.into(_db.transactions).insert(tx);
      await _enqueue('entries', entryId, entry.toColumns(false));
      await _enqueue('transactions', txId, tx.toColumns(false));
      return entryId;
    });
  }

  @override
  Future<void> updateEntry(String id, EntryDraft draft) {
    _validate(draft);
    final now = _clock();
    final paidOn = DateVi.iso(draft.date);
    return _db.transaction(() async {
      final entry = EntriesCompanion(
        title: Value(draft.title.trim()),
        occurredOn: Value(paidOn),
        updatedAt: Value(now),
      );
      await (_db.update(
        _db.entries,
      )..where((e) => e.id.equals(id))).write(entry);
      final tx = TransactionsCompanion(
        type: Value(draft.type.name),
        amount: Value(draft.amount.vnd),
        categoryId: Value(draft.categoryId),
        paidOn: Value(paidOn),
        note: Value(_blankToNull(draft.note)),
        updatedAt: Value(now),
      );
      await (_db.update(
        _db.transactions,
      )..where((t) => t.entryId.equals(id))).write(tx);
      await _enqueue('entries', id, entry.toColumns(false));
      await _enqueue(
        'transactions',
        id,
        tx.toColumns(false),
        keyColumn: 'entry_id',
      );
    });
  }

  @override
  Future<void> deleteEntry(String id) {
    final now = _clock();
    return _db.transaction(() async {
      await (_db.update(_db.entries)..where((e) => e.id.equals(id))).write(
        EntriesCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      await (_db.update(
        _db.transactions,
      )..where((t) => t.entryId.equals(id))).write(
        TransactionsCompanion(deletedAt: Value(now), updatedAt: Value(now)),
      );
      await _enqueue('entries', id, {
        'deleted_at': Variable(now),
      }, op: 'delete');
    });
  }

  @override
  Future<void> setCategoryBudget(String categoryId, Money? budget) {
    if (budget != null && budget.isNegative) {
      throw ArgumentError.value(budget.vnd, 'budget', 'must be >= 0');
    }
    final now = _clock();
    return _db.transaction(() async {
      final c = CategoriesCompanion(
        monthlyBudget: Value(budget?.vnd),
        updatedAt: Value(now),
      );
      await (_db.update(_db.categories)..where(
            (x) => x.id.equals(categoryId) & x.householdId.equals(householdId),
          ))
          .write(c);
      await _enqueue('categories', categoryId, c.toColumns(false));
    });
  }

  // ---------------------------------------------------------------- helpers

  static void _validate(EntryDraft d) {
    if (d.amount.vnd <= 0) {
      throw ArgumentError.value(d.amount.vnd, 'amount', 'must be > 0');
    }
    if (d.title.trim().isEmpty) {
      throw ArgumentError.value(d.title, 'title', 'must not be empty');
    }
  }

  static String? _blankToNull(String? s) =>
      (s == null || s.trim().isEmpty) ? null : s.trim();

  Future<void> _enqueue(
    String entity,
    String entityId,
    Map<String, Expression<Object>> columns, {
    String op = 'upsert',
    String keyColumn = 'id',
  }) {
    final payload = <String, Object?>{keyColumn: entityId};
    for (final MapEntry(:key, :value) in columns.entries) {
      if (value is Variable) {
        final v = value.value;
        payload[key] = v is DateTime ? v.toUtc().toIso8601String() : v;
      }
    }
    return _db
        .into(_db.outbox)
        .insert(
          OutboxCompanion.insert(
            op: op,
            entity: entity,
            entityId: entityId,
            payload: jsonEncode(payload),
          ),
        );
  }
}

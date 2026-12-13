import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/core/db/app_database.dart';
import 'package:housekeeper/core/utils/date_vi.dart';
import 'package:housekeeper/core/utils/money.dart';
import 'package:housekeeper/features/ledger/data/drift_ledger_repository.dart';
import 'package:housekeeper/features/ledger/domain/ledger_models.dart';

import '../../helpers/test_db.dart';

void main() {
  late AppDatabase db;
  late DriftLedgerRepository ledger;
  late Map<String, Category> cats;
  const dec = YearMonth(2026, 12);

  setUp(() async {
    final t = await openTestLedger();
    db = t.db;
    ledger = t.ledger;
    cats = {for (final c in await ledger.watchCategories().first) c.name: c};
  });
  tearDown(() => db.close());

  Future<String> add(
    String title,
    int amount,
    DateTime date, {
    TxType type = TxType.expense,
    String? category,
  }) => ledger.addEntry(
    EntryDraft(
      title: title,
      amount: Money(amount),
      type: type,
      date: date,
      categoryId: category == null ? null : cats[category]!.id,
    ),
  );

  test('added entry is confirmed and appears in its month', () async {
    final id = await add(
      'Đi chợ',
      350000,
      DateTime(2026, 12, 12),
      category: 'Ăn uống',
    );
    final rows = await ledger.watchEntries(dec).first;
    expect(rows.single.id, id);
    expect(rows.single.amount, const Money(350000));
    expect(rows.single.status, EntryStatus.confirmed);
    expect(rows.single.category!.name, 'Ăn uống');
    expect(rows.single.memberName, 'Tôi');
    expect(await ledger.watchEntries(dec.previous).first, isEmpty);
  });

  test('month boundaries: last day in, first day of next month out', () async {
    await add('Cuối tháng 11', 1000, DateTime(2026, 11, 30));
    await add('Đầu tháng 12', 2000, DateTime(2026, 12));
    await add('Cuối tháng 12', 3000, DateTime(2026, 12, 31));
    await add('Đầu tháng 1', 4000, DateTime(2027));
    final titles = (await ledger.watchEntries(dec).first).map((e) => e.title);
    expect(titles, ['Cuối tháng 12', 'Đầu tháng 12']);
  });

  test('summary totals come from SQL and match the rows', () async {
    await add('Siêu thị', 1286000, DateTime(2026, 12, 11), category: 'Ăn uống');
    await add('Học phí', 2000000, DateTime(2026, 12, 11), category: 'Giáo dục');
    await add(
      'Lương',
      16000000,
      DateTime(2026, 12, 11),
      type: TxType.income,
      category: 'Lương',
    );
    await add('Tháng trước', 999, DateTime(2026, 11, 2));
    await ledger.setCategoryBudget(cats['Ăn uống']!.id, const Money(6000000));
    await ledger.setCategoryBudget(cats['Giáo dục']!.id, const Money(4000000));

    final s = await ledger.watchSummary(dec).first;
    expect(s.expense, const Money(3286000));
    expect(s.income, const Money(16000000));
    expect(s.budget, const Money(10000000));
    expect(s.budgetUsed, closeTo(0.3286, 1e-9));
    expect(s.pendingCount, 0);
  });

  test('category spend is grouped and sorted, income excluded', () async {
    await add('A', 100000, DateTime(2026, 12, 4), category: 'Đi lại');
    await add('B', 300000, DateTime(2026, 12, 2), category: 'Ăn uống');
    await add('C', 50000, DateTime(2026, 12, 3), category: 'Đi lại');
    await add(
      'L',
      9000000,
      DateTime(2026, 12, 3),
      type: TxType.income,
      category: 'Lương',
    );
    final spend = await ledger.watchCategorySpend(dec).first;
    expect(spend.map((s) => (s.category.name, s.amount.vnd)), [
      ('Ăn uống', 300000),
      ('Đi lại', 150000),
    ]);
  });

  test('filters: expense, income, pending, search', () async {
    await add('Đổ xăng', 80000, DateTime(2026, 12, 10));
    await add('Lương', 16000000, DateTime(2026, 12, 10), type: TxType.income);
    expect(
      (await ledger.watchEntries(dec, filter: LedgerFilter.expense).first).map(
        (e) => e.title,
      ),
      ['Đổ xăng'],
    );
    expect(
      (await ledger.watchEntries(dec, filter: LedgerFilter.income).first).map(
        (e) => e.title,
      ),
      ['Lương'],
    );
    expect(
      await ledger.watchEntries(dec, filter: LedgerFilter.pending).first,
      isEmpty,
    );
    expect(
      (await ledger.watchEntries(dec, query: 'xăng').first).map((e) => e.title),
      ['Đổ xăng'],
    );
  });

  test('update changes amount, type, date and category', () async {
    final id = await add('Đi chợ', 350000, DateTime(2026, 12, 12));
    await ledger.updateEntry(
      id,
      EntryDraft(
        title: 'Đi chợ Tết',
        amount: const Money(500000),
        type: TxType.expense,
        date: DateTime(2026, 12, 20),
        categoryId: cats['Đi chợ']!.id,
        note: 'mua bánh chưng',
      ),
    );
    final e = (await ledger.getEntry(id))!;
    expect(e.title, 'Đi chợ Tết');
    expect(e.amount, const Money(500000));
    expect(e.date, DateTime(2026, 12, 20));
    expect(e.category!.name, 'Đi chợ');
    expect(e.note, 'mua bánh chưng');
  });

  test('delete is soft and removes the entry from lists and totals', () async {
    final id = await add('Nhầm', 777000, DateTime(2026, 12, 5));
    await ledger.deleteEntry(id);
    expect(await ledger.watchEntries(dec).first, isEmpty);
    expect((await ledger.watchSummary(dec).first).expense, Money.zero);
    final row = await (db.select(
      db.entries,
    )..where((e) => e.id.equals(id))).getSingle();
    expect(row.deletedAt, isNotNull);
  });

  test('every write is queued in the outbox for later sync', () async {
    final id = await add('Đi chợ', 350000, DateTime(2026, 12, 12));
    await ledger.deleteEntry(id);
    final outbox = await db.select(db.outbox).get();
    expect(outbox.map((o) => (o.op, o.entity)), [
      ('upsert', 'entries'),
      ('upsert', 'transactions'),
      ('delete', 'entries'),
    ]);
    final payload = jsonDecode(outbox[1].payload) as Map<String, dynamic>;
    expect(payload['amount'], 350000);
    expect(payload['amount'], isA<int>(), reason: 'money stays integer');
  });

  test('rejects zero/negative amounts and empty titles', () async {
    expect(() => add('X', 0, DateTime(2026, 12)), throwsArgumentError);
    expect(() => add('  ', 1000, DateTime(2026, 12)), throwsArgumentError);
    expect(
      () => ledger.setCategoryBudget(cats['Ăn uống']!.id, const Money(-1)),
      throwsArgumentError,
    );
  });

  test('streams update when data changes', () async {
    final stream = ledger.watchSummary(dec);
    final expectation = expectLater(
      stream.map((s) => s.expense.vnd),
      emitsInOrder([0, 350000]),
    );
    await Future<void>.delayed(Duration.zero);
    await add('Đi chợ', 350000, DateTime(2026, 12, 12));
    await expectation;
  });
}

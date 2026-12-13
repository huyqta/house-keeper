import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housekeeper/app/providers.dart';
import 'package:housekeeper/core/utils/money.dart';
import 'package:housekeeper/features/ledger/domain/ledger_models.dart';

/// Mockup-like December 2026 data (Main / Ledger mockups).
Future<void> seedDecember(ProviderContainer c) async {
  final repo = c.read(ledgerRepositoryProvider);
  final cats = {for (final x in await repo.watchCategories().first) x.name: x};
  Future<void> add(
    String title,
    int amount,
    int day,
    String category, {
    TxType type = TxType.expense,
  }) => repo.addEntry(
    EntryDraft(
      title: title,
      amount: Money(amount),
      type: type,
      date: DateTime(2026, 12, day),
      categoryId: cats[category]!.id,
    ),
  );

  await add('Đổ xăng', 80000, 10, 'Đi lại');
  await add('Siêu thị Hoa Sen', 1286000, 11, 'Ăn uống');
  await add('Học phí tháng 12 – An', 2000000, 11, 'Giáo dục');
  await add('Lương tháng 12', 16000000, 11, 'Lương', type: TxType.income);
  await add('Tiền điện tháng 11', 1180000, 12, 'Điện, nước, internet');
  await add('Đi chợ', 350000, 12, 'Ăn uống');
  await repo.setCategoryBudget(cats['Ăn uống']!.id, const Money(6000000));
  await repo.setCategoryBudget(cats['Giáo dục']!.id, const Money(4000000));
  await repo.setCategoryBudget(
    cats['Điện, nước, internet']!.id,
    const Money(3000000),
  );
  await repo.setCategoryBudget(cats['Đi lại']!.id, const Money(2000000));
}

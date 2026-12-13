import 'package:housekeeper/core/utils/date_vi.dart';
import 'package:housekeeper/core/utils/money.dart';
import 'package:housekeeper/features/ledger/domain/ledger_models.dart';

abstract interface class LedgerRepository {
  /// Entries of [month] matching [filter], newest day first.
  Stream<List<LedgerEntry>> watchEntries(
    YearMonth month, {
    LedgerFilter filter = LedgerFilter.all,
    String query = '',
  });

  Stream<MonthSummary> watchSummary(YearMonth month);

  /// Expense per category for [month], largest first (non-zero only).
  Stream<List<CategorySpend>> watchCategorySpend(YearMonth month);

  Stream<List<Category>> watchCategories();

  Future<LedgerEntry?> getEntry(String id);

  /// Creates a confirmed manual entry; returns its id.
  Future<String> addEntry(EntryDraft draft);

  Future<void> updateEntry(String id, EntryDraft draft);

  /// Soft delete (sets deleted_at) so the deletion can sync.
  Future<void> deleteEntry(String id);

  Future<void> setCategoryBudget(String categoryId, Money? budget);
}

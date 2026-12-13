import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show StreamProviderFamily;
import 'package:housekeeper/app/providers.dart';
import 'package:housekeeper/core/utils/date_vi.dart';
import 'package:housekeeper/features/ledger/domain/ledger_models.dart';

/// UI state of the ledger screen: month, filter chip and search text.
class LedgerView {
  const new({
    required this.month,
    this.filter = LedgerFilter.all,
    this.query = '',
  });

  final YearMonth month;
  final LedgerFilter filter;
  final String query;

  LedgerView copyWith({
    YearMonth? month,
    LedgerFilter? filter,
    String? query,
  }) => LedgerView(
    month: month ?? this.month,
    filter: filter ?? this.filter,
    query: query ?? this.query,
  );
}

class LedgerViewNotifier extends Notifier<LedgerView> {
  @override
  LedgerView build() =>
      LedgerView(month: YearMonth.of(ref.read(clockProvider)()));

  void previousMonth() => state = state.copyWith(month: state.month.previous);
  void nextMonth() => state = state.copyWith(month: state.month.next);
  void setFilter(LedgerFilter f) => state = state.copyWith(filter: f);
  void setQuery(String q) => state = state.copyWith(query: q);
}

final ledgerViewProvider = NotifierProvider<LedgerViewNotifier, LedgerView>(
  LedgerViewNotifier.new,
);

final StreamProvider<List<LedgerEntry>> ledgerEntriesProvider =
    StreamProvider.autoDispose<List<LedgerEntry>>((ref) {
      final v = ref.watch(ledgerViewProvider);
      return ref
          .watch(ledgerRepositoryProvider)
          .watchEntries(v.month, filter: v.filter, query: v.query);
    });

final StreamProviderFamily<MonthSummary, YearMonth> monthSummaryProvider =
    StreamProvider.autoDispose.family<MonthSummary, YearMonth>(
      (ref, month) => ref.watch(ledgerRepositoryProvider).watchSummary(month),
    );

final StreamProviderFamily<List<CategorySpend>, YearMonth>
categorySpendProvider = StreamProvider.autoDispose
    .family<List<CategorySpend>, YearMonth>(
      (ref, month) =>
          ref.watch(ledgerRepositoryProvider).watchCategorySpend(month),
    );

final StreamProvider<List<Category>> categoriesProvider =
    StreamProvider.autoDispose<List<Category>>(
      (ref) => ref.watch(ledgerRepositoryProvider).watchCategories(),
    );

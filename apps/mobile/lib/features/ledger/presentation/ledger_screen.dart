import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:housekeeper/app/providers.dart';
import 'package:housekeeper/app/routes.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/core/utils/money.dart';
import 'package:housekeeper/core/widgets/hk_async_view.dart';
import 'package:housekeeper/core/widgets/hk_buttons.dart';
import 'package:housekeeper/core/widgets/hk_entry_tile.dart';
import 'package:housekeeper/core/widgets/hk_filter_chip.dart';
import 'package:housekeeper/features/ledger/domain/ledger_models.dart';
import 'package:housekeeper/features/ledger/presentation/ledger_labels.dart';
import 'package:housekeeper/features/ledger/presentation/ledger_providers.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Sổ ghi (mockup 4).
class LedgerScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends ConsumerState<LedgerScreen> {
  final _search = TextEditingController();
  bool _searching = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() => _searching = !_searching);
    if (!_searching) {
      _search.clear();
      ref.read(ledgerViewProvider.notifier).setQuery('');
    }
  }

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    final view = ref.watch(ledgerViewProvider);
    final notifier = ref.read(ledgerViewProvider.notifier);
    final summary = ref.watch(monthSummaryProvider(view.month)).value;
    final entries = ref.watch(ledgerEntriesProvider);
    final pending = summary?.pendingCount ?? 0;

    return SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.l,
              AppSpacing.screen,
              0,
            ),
            sliver: SliverList.list(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          l10n.ledgerTitle,
                          style: AppTextStyles.title.copyWith(
                            color: hk.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    _RoundIconButton(
                      icon: _searching ? Icons.close : Icons.search,
                      tooltip: _searching ? l10n.closeSearch : l10n.search,
                      onPressed: _toggleSearch,
                    ),
                  ],
                ),
                if (_searching) ...[
                  const SizedBox(height: AppSpacing.m),
                  TextField(
                    controller: _search,
                    autofocus: true,
                    style: AppTextStyles.input,
                    decoration: InputDecoration(
                      hintText: l10n.searchHint,
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: notifier.setQuery,
                  ),
                ],
                const SizedBox(height: AppSpacing.m),
                _MonthSwitcher(
                  label: l10n.monthYear(view.month.month, '${view.month.year}'),
                  totals: l10n.monthTotals(
                    MoneyFormat.vnd(summary?.expense ?? Money.zero),
                    MoneyFormat.vnd(summary?.income ?? Money.zero),
                  ),
                  onPrevious: notifier.previousMonth,
                  onNext: notifier.nextMonth,
                ),
                const SizedBox(height: AppSpacing.m),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    spacing: AppSpacing.s,
                    children: [
                      for (final (f, label) in [
                        (LedgerFilter.all, l10n.filterAll),
                        (LedgerFilter.expense, l10n.filterExpense),
                        (LedgerFilter.income, l10n.filterIncome),
                        (
                          LedgerFilter.pending,
                          pending > 0
                              ? l10n.filterPendingCount(pending)
                              : l10n.filterPending,
                        ),
                        (LedgerFilter.zalo, l10n.filterZalo),
                      ])
                        HkFilterChip(
                          label: label,
                          selected: view.filter == f,
                          attention: f == LedgerFilter.pending && pending > 0,
                          onTap: () => notifier.setFilter(f),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.l,
              AppSpacing.xs,
              AppSpacing.l,
              AppSpacing.xxl,
            ),
            sliver: SliverToBoxAdapter(
              child: HkAsyncView(
                value: entries,
                onRetry: () => ref.invalidate(ledgerEntriesProvider),
                data: (list) => list.isEmpty
                    ? _EmptyLedger(
                        filtered:
                            view.filter != LedgerFilter.all ||
                            view.query.isNotEmpty,
                      )
                    : _EntryList(
                        entries: list,
                        today: ref.watch(clockProvider)(),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EntryList extends StatelessWidget {
  const new({required this.entries, required this.today});

  final List<LedgerEntry> entries;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    final children = <Widget>[];
    DateTime? day;
    for (var i = 0; i < entries.length; i++) {
      final e = entries[i];
      if (e.date != day) {
        day = e.date;
        children.add(
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 2),
            child: Semantics(
              header: true,
              child: Text(
                l10n.dayHeader(e.date, today),
                style: AppTextStyles.label.copyWith(
                  fontWeight: FontWeight.w600,
                  color: hk.textSecondary,
                ),
              ),
            ),
          ),
        );
      }
      final last = i == entries.length - 1 || entries[i + 1].date != e.date;
      children.add(
        HkEntryTile(
          key: ValueKey(e.id),
          title: e.title,
          subtitle: l10n.entrySubtitle(e),
          amount: e.amount,
          isIncome: e.isIncome,
          tone: e.category?.tone ?? CategoryToneKey.utilities,
          initial: e.category?.initial ?? e.title.characters.first,
          pending: e.isPending,
          showDivider: !last,
          // AI suggestions open the review page until the user saves them.
          onTap: () => context.push(
            e.isPending && e.source == EntrySource.camera
                ? Routes.review([e.id])
                : Routes.entry(e.id),
          ),
        ),
      );
    }
    return HkCard(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _EmptyLedger extends StatelessWidget {
  const new({required this.filtered});

  final bool filtered;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    return HkCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          Text(
            filtered ? l10n.ledgerEmptyFiltered : l10n.ledgerEmpty,
            textAlign: TextAlign.center,
            style: AppTextStyles.body.copyWith(color: hk.textSecondary),
          ),
          if (!filtered) ...[
            const SizedBox(height: AppSpacing.l),
            HkPrimaryButton(
              label: l10n.addExpense,
              onPressed: () => context.push(Routes.newEntry),
            ),
          ],
        ],
      ),
    );
  }
}

class _MonthSwitcher extends StatelessWidget {
  const new({
    required this.label,
    required this.totals,
    required this.onPrevious,
    required this.onNext,
  });

  final String label;
  final String totals;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    return HkCard(
      padding: const EdgeInsets.all(6),
      child: Row(
        children: [
          IconButton(
            tooltip: l10n.previousMonth,
            onPressed: onPrevious,
            icon: Icon(Icons.chevron_left, color: hk.textPrimary),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  label,
                  style: AppTextStyles.rowTitle.copyWith(
                    fontSize: 15,
                    color: hk.textPrimary,
                  ),
                ),
                Text(
                  totals,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption.copyWith(
                    color: hk.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: l10n.nextMonth,
            onPressed: onNext,
            icon: Icon(Icons.chevron_right, color: hk.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const new({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: hk.surface,
        fixedSize: const Size.square(AppSizes.minTouch),
      ),
      icon: Icon(icon, color: hk.textPrimary),
    );
  }
}

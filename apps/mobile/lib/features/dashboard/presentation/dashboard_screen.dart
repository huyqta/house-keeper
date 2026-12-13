import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:housekeeper/app/providers.dart';
import 'package:housekeeper/app/routes.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/core/utils/date_vi.dart';
import 'package:housekeeper/core/utils/money.dart';
import 'package:housekeeper/core/widgets/hk_async_view.dart';
import 'package:housekeeper/core/widgets/hk_budget_bar.dart';
import 'package:housekeeper/core/widgets/hk_buttons.dart';
import 'package:housekeeper/core/widgets/hk_money_text.dart';
import 'package:housekeeper/core/widgets/hk_pending_banner.dart';
import 'package:housekeeper/features/ledger/domain/ledger_models.dart';
import 'package:housekeeper/features/ledger/presentation/ledger_labels.dart';
import 'package:housekeeper/features/ledger/presentation/ledger_providers.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Tổng quan (mockup 1). All numbers come from SQL via the repository.
class DashboardScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    final now = ref.watch(clockProvider)();
    final month = YearMonth.of(now);
    final household =
        ref.watch(householdProvider).value ??
        ref.watch(currentHouseholdProvider).requireValue;
    final summary = ref.watch(monthSummaryProvider(month));
    final spend = ref.watch(categorySpendProvider(month));

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.l,
          AppSpacing.screen,
          AppSpacing.xxl,
        ),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.greeting(now, household.memberName),
                      style: AppTextStyles.caption.copyWith(
                        fontSize: 13,
                        color: hk.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Semantics(
                      header: true,
                      child: Text(
                        household.name,
                        style: AppTextStyles.title.copyWith(
                          fontSize: 22,
                          color: hk.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _Avatar(name: household.memberName),
            ],
          ),
          const SizedBox(height: AppSpacing.l),
          HkAsyncView(
            value: summary,
            onRetry: () => ref.invalidate(monthSummaryProvider(month)),
            data: (s) => Column(
              spacing: AppSpacing.l,
              children: [
                _SummaryCard(summary: s, today: now),
                if (s.pendingCount > 0)
                  HkPendingBanner(
                    count: s.pendingCount,
                    onTap: () {
                      ref
                          .read(ledgerViewProvider.notifier)
                          .setFilter(LedgerFilter.pending);
                      context.go(Routes.ledger);
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          HkAsyncView(
            value: spend,
            onRetry: () => ref.invalidate(categorySpendProvider(month)),
            data: (list) => list.isEmpty
                ? const _EmptyDashboard()
                : _CategoryCard(spend: list),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const new({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    return ExcludeSemantics(
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: hk.onPrimaryMuted,
          shape: BoxShape.circle,
          border: Border.all(color: hk.background, width: 2),
        ),
        child: Text(
          name.isEmpty ? '?' : name.characters.first.toUpperCase(),
          style: AppTextStyles.label.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: hk.primaryDark,
          ),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const new({required this.summary, required this.today});

  final MonthSummary summary;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    final muted = AppTextStyles.caption.copyWith(
      fontSize: 13,
      color: hk.onPrimaryMuted,
    );
    final used = summary.budgetUsed;
    final percent = used == null ? 0 : (used * 100).round();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: hk.primary,
        borderRadius: BorderRadius.circular(AppRadius.summaryCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.m,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(l10n.monthSpending(today.month), style: muted),
              Text(l10n.daysLeft(DateVi.daysLeftInMonth(today)), style: muted),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: HkMoneyText(
              summary.expense,
              style: AppTextStyles.display,
              color: hk.surface,
            ),
          ),
          HkBudgetBar(
            progress: used ?? 0,
            height: 8,
            color: hk.attention,
            trackColor: hk.surface.withValues(alpha: 0.22),
            semanticsLabel: l10n.budgetProgressSemantics(percent),
          ),
          if (used == null)
            InkWell(
              onTap: () => context.push(Routes.categories),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(l10n.budgetNotSet, style: muted),
                  Text(
                    l10n.setBudget,
                    style: muted.copyWith(
                      color: hk.surface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            )
          else
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(l10n.budgetPercent(percent), style: muted),
                Flexible(
                  child: Text(
                    l10n.budgetTotal(MoneyFormat.vnd(summary.budget)),
                    style: muted,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const new({required this.spend});

  final List<CategorySpend> spend;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    final top = spend.take(4).toList();
    final max = top.first.amount.vnd;
    return HkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.m,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                l10n.byCategory,
                style: AppTextStyles.heading.copyWith(color: hk.textPrimary),
              ),
              TextButton(
                onPressed: () => context.go(Routes.ledger),
                child: Text(l10n.seeAll),
              ),
            ],
          ),
          for (final s in top)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.xs,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        s.category.name,
                        style: AppTextStyles.caption.copyWith(
                          fontSize: 13,
                          color: hk.textPrimary,
                        ),
                      ),
                    ),
                    HkMoneyText(
                      s.amount,
                      style: AppTextStyles.caption.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                // Against the category budget when set, else vs. the largest.
                HkBudgetBar(
                  progress:
                      s.category.monthlyBudget != null &&
                          s.category.monthlyBudget!.vnd > 0
                      ? s.amount.vnd / s.category.monthlyBudget!.vnd
                      : s.amount.vnd / max,
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _EmptyDashboard extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    return HkCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          Text(
            l10n.dashboardEmpty,
            textAlign: TextAlign.center,
            style: AppTextStyles.body.copyWith(color: hk.textSecondary),
          ),
          const SizedBox(height: AppSpacing.l),
          HkPrimaryButton(
            label: l10n.addExpense,
            onPressed: () => context.push(Routes.newEntry),
          ),
        ],
      ),
    );
  }
}

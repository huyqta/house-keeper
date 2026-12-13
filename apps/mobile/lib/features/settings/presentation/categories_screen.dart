import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:housekeeper/app/providers.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/core/utils/money.dart';
import 'package:housekeeper/core/widgets/hk_async_view.dart';
import 'package:housekeeper/features/ledger/domain/ledger_models.dart';
import 'package:housekeeper/features/ledger/presentation/ledger_providers.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Danh mục & ngân sách: set a monthly budget per expense category.
class CategoriesScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: hk.background,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        leading: IconButton(
          tooltip: l10n.back,
          icon: const Icon(Icons.chevron_left),
          onPressed: () => context.pop(),
        ),
        title: Text(
          l10n.categoriesTitle,
          style: AppTextStyles.heading.copyWith(fontSize: 17),
        ),
      ),
      body: HkAsyncView(
        value: ref.watch(categoriesProvider),
        onRetry: () => ref.invalidate(categoriesProvider),
        data: (cats) {
          Widget section(String title, Iterable<Category> list) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xs,
                  AppSpacing.l,
                  0,
                  AppSpacing.s,
                ),
                child: Text(
                  title,
                  style: AppTextStyles.label.copyWith(
                    fontWeight: FontWeight.w600,
                    color: hk.textSecondary,
                  ),
                ),
              ),
              HkCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final c in list)
                      ListTile(
                        leading: _Tile(category: c),
                        title: Text(c.name, style: AppTextStyles.rowTitle),
                        subtitle: c.type == TxType.expense
                            ? Text(
                                c.monthlyBudget == null
                                    ? l10n.budgetNotSet
                                    : l10n.budgetPerMonth(
                                        MoneyFormat.vnd(c.monthlyBudget!),
                                      ),
                                style: AppTextStyles.caption.copyWith(
                                  color: hk.textSecondary,
                                ),
                              )
                            : null,
                        trailing: c.type == TxType.expense
                            ? const Icon(Icons.edit_outlined)
                            : null,
                        onTap: c.type == TxType.expense
                            ? () => _editBudget(context, ref, c)
                            : null,
                      ),
                  ],
                ),
              ),
            ],
          );
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.l,
              0,
              AppSpacing.l,
              AppSpacing.xxl,
            ),
            children: [
              section(
                l10n.expenseCategories,
                cats.where((c) => c.type == TxType.expense),
              ),
              section(
                l10n.incomeCategories,
                cats.where((c) => c.type == TxType.income),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _editBudget(
    BuildContext context,
    WidgetRef ref,
    Category c,
  ) async {
    final result = await showDialog<(Money?,)>(
      context: context,
      builder: (_) => _BudgetDialog(category: c),
    );
    if (result == null) return;
    await ref.read(ledgerRepositoryProvider).setCategoryBudget(c.id, result.$1);
  }
}

/// Returns `(budget,)` on save, where a null budget removes it.
class _BudgetDialog extends StatefulWidget {
  const new({required this.category});

  final Category category;

  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _controller = TextEditingController(
    text: widget.category.monthlyBudget == null
        ? ''
        : MoneyFormat.digits(widget.category.monthlyBudget!),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.budgetDialogTitle(widget.category.name)),
      content: Form(
        key: _formKey,
        child: TextFormField(
          key: const Key('budget-input'),
          controller: _controller,
          autofocus: true,
          decoration: InputDecoration(hintText: l10n.budgetHint),
          validator: (v) => (v == null || v.trim().isEmpty)
              ? null
              : (MoneyFormat.parse(v) == null ? l10n.amountInvalid : null),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            final text = _controller.text.trim();
            Navigator.pop(context, (
              text.isEmpty ? null : MoneyFormat.parse(text),
            ));
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const new({required this.category});

  final Category category;

  @override
  Widget build(BuildContext context) {
    final tone = context.hk.tone(category.tone);
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(AppRadius.iconTile),
      ),
      child: Text(
        category.initial,
        style: AppTextStyles.rowTitle.copyWith(
          fontWeight: FontWeight.w700,
          color: tone.foreground,
        ),
      ),
    );
  }
}

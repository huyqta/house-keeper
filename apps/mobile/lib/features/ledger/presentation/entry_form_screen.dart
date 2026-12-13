import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:go_router/go_router.dart';
import 'package:housekeeper/app/providers.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/core/utils/date_vi.dart';
import 'package:housekeeper/core/utils/money.dart';
import 'package:housekeeper/core/widgets/hk_async_view.dart';
import 'package:housekeeper/core/widgets/hk_buttons.dart';
import 'package:housekeeper/features/ledger/domain/ledger_models.dart';
import 'package:housekeeper/features/ledger/presentation/ledger_providers.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Loads an existing entry for editing.
final FutureProviderFamily<LedgerEntry?, String> _entryProvider = FutureProvider
    .autoDispose
    .family<LedgerEntry?, String>(
      (ref, id) => ref.watch(ledgerRepositoryProvider).getEntry(id),
    );

/// Add (entryId == null) or edit a manual entry.
class EntryFormScreen extends ConsumerWidget {
  const new({super.key, this.entryId});

  final String? entryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final id = entryId;
    final body = id == null
        ? const _EntryForm()
        : HkAsyncView(
            value: ref.watch(_entryProvider(id)),
            onRetry: () => ref.invalidate(_entryProvider(id)),
            data: (entry) => entry == null
                ? Center(child: Text(l10n.entryNotFound))
                : _EntryForm(initial: entry),
          );
    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.hk.background,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        leading: IconButton(
          tooltip: l10n.back,
          icon: const Icon(Icons.chevron_left),
          onPressed: () => context.pop(),
        ),
        title: Text(
          id == null ? l10n.entryNewTitle : l10n.entryEditTitle,
          style: AppTextStyles.heading.copyWith(fontSize: 17),
        ),
        actions: [
          if (id != null)
            IconButton(
              tooltip: l10n.delete,
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _confirmDelete(context, ref, id),
            ),
        ],
      ),
      body: body,
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    String id,
  ) async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteEntryTitle),
        content: Text(l10n.deleteEntryBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await ref.read(ledgerRepositoryProvider).deleteEntry(id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.deleted)));
    context.pop();
  }
}

class _EntryForm extends ConsumerStatefulWidget {
  const new({this.initial});

  final LedgerEntry? initial;

  @override
  ConsumerState<_EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends ConsumerState<_EntryForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _title;
  late final TextEditingController _note;
  late TxType _type;
  late DateTime _date;
  String? _categoryId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.initial;
    _amount = TextEditingController(
      text: e == null ? '' : MoneyFormat.digits(e.amount),
    )..addListener(() => setState(() {}));
    _title = TextEditingController(text: e?.title ?? '');
    _note = TextEditingController(text: e?.note ?? '');
    _type = e?.type ?? TxType.expense;
    _date = e?.date ?? DateVi.dateOnly(ref.read(clockProvider)());
    _categoryId = e?.category?.id;
  }

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Money? get _parsed => MoneyFormat.parse(_amount.text);

  Future<void> _pickDate() async {
    final now = ref.read(clockProvider)();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2015),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate() || _saving) return;
    setState(() => _saving = true);
    final l10n = AppLocalizations.of(context);
    final draft = EntryDraft(
      title: _title.text,
      amount: _parsed!,
      type: _type,
      date: _date,
      categoryId: _categoryId,
      note: _note.text,
    );
    final repo = ref.read(ledgerRepositoryProvider);
    try {
      final id = widget.initial?.id;
      if (id == null) {
        await repo.addEntry(draft);
      } else {
        await repo.updateEntry(id, draft);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.saved)));
      context.pop();
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.errorGeneric)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    final categories = ref.watch(categoriesProvider).value ?? const [];
    final visible = categories.where((c) => c.type == _type).toList();
    final parsed = _parsed;

    InputDecoration deco(String hint) => InputDecoration(hintText: hint);
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Text(
        text,
        style: AppTextStyles.label.copyWith(color: hk.textSecondary),
      ),
    );

    return Form(
      key: _formKey,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.l,
                AppSpacing.s,
                AppSpacing.l,
                AppSpacing.l,
              ),
              children: [
                SegmentedButton<TxType>(
                  segments: [
                    ButtonSegment(
                      value: TxType.expense,
                      label: Text(l10n.typeExpense),
                    ),
                    ButtonSegment(
                      value: TxType.income,
                      label: Text(l10n.typeIncome),
                    ),
                  ],
                  selected: {_type},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => setState(() {
                    _type = s.first;
                    // Category lists differ for income and expense.
                    if (!categories.any(
                      (c) => c.id == _categoryId && c.type == _type,
                    )) {
                      _categoryId = null;
                    }
                  }),
                ),
                const SizedBox(height: AppSpacing.l),
                HkCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      label(l10n.fieldAmount),
                      TextFormField(
                        key: const Key('entry-amount'),
                        controller: _amount,
                        autofocus: widget.initial == null,
                        keyboardType: TextInputType.text,
                        textInputAction: TextInputAction.next,
                        style: AppTextStyles.input.copyWith(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: _type == TxType.income
                              ? hk.income
                              : hk.textPrimary,
                        ),
                        decoration: deco(l10n.amountHint),
                        validator: (v) {
                          final m = MoneyFormat.parse(v ?? '');
                          return (m == null || m.vnd <= 0)
                              ? l10n.amountInvalid
                              : null;
                        },
                      ),
                      if (parsed != null && parsed.vnd > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            l10n.amountPreview(MoneyFormat.vnd(parsed)),
                            style: AppTextStyles.caption.copyWith(
                              color: hk.primaryDark,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      const SizedBox(height: AppSpacing.m),
                      label(l10n.fieldTitle),
                      TextFormField(
                        key: const Key('entry-title'),
                        controller: _title,
                        textCapitalization: TextCapitalization.sentences,
                        style: AppTextStyles.input,
                        decoration: deco(l10n.titleHint),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? l10n.titleRequired
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.m),
                      label(l10n.fieldDate),
                      InkWell(
                        key: const Key('entry-date'),
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(AppRadius.input),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            suffixIcon: Icon(Icons.calendar_today_outlined),
                          ),
                          child: Text(
                            DateVi.full(_date),
                            style: AppTextStyles.input,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.l),
                label(l10n.fieldCategory),
                Wrap(
                  spacing: AppSpacing.s,
                  runSpacing: AppSpacing.s,
                  children: [
                    for (final c in visible)
                      ChoiceChip(
                        label: Text(c.name),
                        selected: c.id == _categoryId,
                        showCheckmark: false,
                        selectedColor: hk.primarySoft,
                        labelStyle: AppTextStyles.label.copyWith(
                          fontSize: 13,
                          color: c.id == _categoryId
                              ? hk.primaryDark
                              : hk.textPrimary,
                        ),
                        side: BorderSide(
                          color: c.id == _categoryId ? hk.primary : hk.border,
                        ),
                        backgroundColor: hk.surface,
                        shape: const StadiumBorder(),
                        onSelected: (sel) =>
                            setState(() => _categoryId = sel ? c.id : null),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.l),
                label(l10n.fieldNote),
                TextFormField(
                  controller: _note,
                  maxLines: 3,
                  minLines: 1,
                  style: AppTextStyles.input,
                  decoration: deco(l10n.noteHint),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(
              AppSpacing.l,
              AppSpacing.s,
              AppSpacing.l,
              AppSpacing.l,
            ),
            child: HkPrimaryButton(
              label: l10n.save,
              onPressed: _saving ? null : _save,
            ),
          ),
        ],
      ),
    );
  }
}

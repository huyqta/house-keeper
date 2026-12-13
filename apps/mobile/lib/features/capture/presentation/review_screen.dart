import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:housekeeper/app/providers.dart';
import 'package:housekeeper/app/routes.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/core/utils/date_vi.dart';
import 'package:housekeeper/core/utils/money.dart';
import 'package:housekeeper/core/widgets/hk_ai_field.dart';
import 'package:housekeeper/core/widgets/hk_async_view.dart';
import 'package:housekeeper/core/widgets/hk_buttons.dart';
import 'package:housekeeper/features/capture/domain/extraction.dart';
import 'package:housekeeper/features/capture/domain/review.dart';
import 'package:housekeeper/features/capture/presentation/capture_labels.dart';
import 'package:housekeeper/features/capture/presentation/capture_providers.dart';
import 'package:housekeeper/features/ledger/domain/ledger_models.dart';
import 'package:housekeeper/features/ledger/presentation/ledger_providers.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Kiểm tra lại (/review): one captured photo at a time, "1 / 3".
/// Nothing is confirmed until the user taps Lưu (rule 4).
class ReviewScreen extends ConsumerStatefulWidget {
  const new({super.key, this.ids = const []});

  /// Entries to review in order; empty = every pending capture.
  final List<String> ids;

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  List<String>? _ids;
  var _index = 0;

  void _next() {
    final ids = _ids!;
    if (_index + 1 < ids.length) {
      setState(() => _index++);
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Freeze the list when the page opens so saving does not reshuffle it.
    _ids ??= widget.ids.isNotEmpty
        ? widget.ids
        : ref.watch(pendingCaptureIdsProvider).value;
    final ids = _ids;
    final hk = context.hk;

    return Scaffold(
      backgroundColor: hk.background,
      appBar: AppBar(
        backgroundColor: hk.background,
        centerTitle: true,
        title: Text(
          l10n.reviewTitle,
          style: AppTextStyles.heading.copyWith(fontSize: 17),
        ),
        actions: [
          if (ids != null && ids.length > 1)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.l),
              child: Center(
                child: Text(
                  l10n.reviewProgress(_index + 1, ids.length),
                  style: AppTextStyles.body.copyWith(
                    fontSize: 13,
                    color: hk.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: switch (ids) {
        null => const HkLoadingView(),
        [] => _StateMessage(icon: Icons.task_alt, title: l10n.reviewEmpty),
        _ => _ReviewPage(
          key: ValueKey(ids[_index]),
          entryId: ids[_index],
          remaining: ids.length - _index - 1,
          onDone: _next,
        ),
      },
    );
  }
}

class _ReviewPage extends ConsumerWidget {
  const new({
    required this.entryId,
    required this.remaining,
    required this.onDone,
    super.key,
  });

  final String entryId;
  final int remaining;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return HkAsyncView(
      value: ref.watch(reviewItemProvider(entryId)),
      onRetry: () => ref.invalidate(reviewItemProvider(entryId)),
      data: (item) {
        if (item == null) {
          return _StateMessage(icon: Icons.delete_outline, title: l10n.deleted);
        }
        if (item.confirmed) {
          return _StateMessage(
            icon: Icons.check_circle_outline,
            title: l10n.reviewSavedAlready,
            action: HkSecondaryButton(
              label: l10n.reviewOpenLedger,
              onPressed: () => context.push(Routes.entry(entryId)),
            ),
          );
        }
        return _ReviewForm(item: item, remaining: remaining, onDone: onDone);
      },
    );
  }
}

class _ReviewForm extends ConsumerStatefulWidget {
  const new({
    required this.item,
    required this.remaining,
    required this.onDone,
  });

  final ReviewItem item;
  final int remaining;
  final VoidCallback onDone;

  @override
  ConsumerState<_ReviewForm> createState() => _ReviewFormState();
}

enum _Field { amount, merchant, date, category, member, payment, type }

class _ReviewFormState extends ConsumerState<_ReviewForm> {
  final _amount = TextEditingController();
  final _merchant = TextEditingController();
  final _edited = <_Field>{};
  late TxType _type;
  late DateTime _date;
  String? _categoryId;
  String? _memberId;
  String? _payment;
  var _showAllLines = false;
  var _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fill(widget.item);
    _amount.addListener(() => _edited.add(_Field.amount));
    _merchant.addListener(() => _edited.add(_Field.merchant));
  }

  @override
  void didUpdateWidget(_ReviewForm old) {
    super.didUpdateWidget(old);
    // AI finished (or was retried) while the page was open: take its
    // values for every field the user has not touched.
    if (old.item.aiState != widget.item.aiState ||
        old.item.extraction != widget.item.extraction) {
      _fill(widget.item, keepEdited: true);
    }
  }

  void _fill(ReviewItem i, {bool keepEdited = false}) {
    bool take(_Field f) => !keepEdited || !_edited.contains(f);
    final edited = {..._edited};
    if (take(_Field.amount)) {
      _amount.text = i.amount.vnd == 0 ? '' : MoneyFormat.digits(i.amount);
    }
    if (take(_Field.merchant)) _merchant.text = i.merchant ?? '';
    if (take(_Field.type)) _type = i.type;
    if (take(_Field.date)) _date = i.date;
    if (take(_Field.category)) _categoryId = i.categoryId;
    if (take(_Field.member)) _memberId = i.memberId;
    if (take(_Field.payment)) _payment = i.paymentMethod;
    // Programmatic text changes are not user edits.
    _edited
      ..clear()
      ..addAll(edited);
  }

  @override
  void dispose() {
    _amount.dispose();
    _merchant.dispose();
    super.dispose();
  }

  /// AI confidence for a field the user has not edited.
  double? _conf(_Field f, AiValue<Object>? v) =>
      _edited.contains(f) || v == null ? null : v.confidence;

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final amount = MoneyFormat.parse(_amount.text);
    if (amount == null || amount.vnd <= 0) {
      setState(() => _error = l10n.amountInvalid);
      return;
    }
    if (_merchant.text.trim().isEmpty) {
      setState(() => _error = l10n.reviewMerchantRequired);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    await ref
        .read(captureRepositoryProvider)
        .confirm(
          widget.item.entryId,
          ReviewEdits(
            type: _type,
            amount: amount,
            merchant: _merchant.text,
            date: _date,
            categoryId: _categoryId,
            memberId: _memberId,
            paymentMethod: _payment,
          ),
        );
    if (mounted) widget.onDone();
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.reviewDeleteTitle),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(captureRepositoryProvider).discard(widget.item.entryId);
    if (mounted) widget.onDone();
  }

  Future<void> _pickDate() async {
    final now = ref.read(clockProvider)();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2015),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked != null) {
      setState(() {
        _date = picked;
        _edited.add(_Field.date);
      });
    }
  }

  Future<void> _choose<T>(
    String title,
    List<(T?, String)> options,
    T? current,
    void Function(T?) apply,
    _Field field,
  ) async {
    final picked = await showModalBottomSheet<(T?, String)>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(title, style: AppTextStyles.heading),
            ),
            for (final o in options)
              ListTile(
                title: Text(o.$2),
                trailing: o.$1 == current ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(c, o),
              ),
          ],
        ),
      ),
    );
    if (picked != null) {
      setState(() {
        apply(picked.$1);
        _edited.add(field);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hk = context.hk;
    final item = widget.item;
    final e = item.extraction;
    final categories = (ref.watch(categoriesProvider).value ?? const [])
        .where((c) => c.type == _type)
        .toList();
    final members = ref.watch(membersProvider).value ?? const [];
    String nameOf<T>(Iterable<(T, String)> all, T? id) => id == null
        ? l10n.noneOption
        : all
              .firstWhere(
                (x) => x.$1 == id,
                orElse: () => (id, l10n.noneOption),
              )
              .$2;
    final categoryOptions = [for (final c in categories) (c.id, c.name)];
    final memberOptions = [for (final m in members) (m.id, m.name)];
    final paymentOptions = [
      for (final m in paymentMethods) (m, l10n.paymentMethod(m)),
    ];

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              _HeaderCard(item: item),
              const SizedBox(height: AppSpacing.m),
              HkCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.m,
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
                      onSelectionChanged: (s) => setState(() {
                        _type = s.first;
                        _edited.add(_Field.type);
                        _categoryId = null;
                      }),
                    ),
                    HkAiField(
                      key: const Key('review-amount'),
                      label: l10n.fieldTotal,
                      controller: _amount,
                      large: true,
                      keyboardType: TextInputType.text,
                      confidence: _conf(_Field.amount, e?.total),
                      suffix: const Padding(
                        padding: EdgeInsets.only(right: 12, top: 14),
                        child: Text('₫'),
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 10,
                      children: [
                        Expanded(
                          child: HkAiField(
                            key: const Key('review-merchant'),
                            label: l10n.fieldMerchant,
                            controller: _merchant,
                            confidence: _conf(_Field.merchant, e?.merchant),
                          ),
                        ),
                        Expanded(
                          child: _ChoiceField(
                            key: const Key('review-date'),
                            label: l10n.fieldDate,
                            text: DateVi.full(_date),
                            onTap: _pickDate,
                            confidence: _conf(_Field.date, e?.date),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 10,
                      children: [
                        Expanded(
                          child: _ChoiceField(
                            key: const Key('review-category'),
                            label: l10n.fieldCategory,
                            text: nameOf(categoryOptions, _categoryId),
                            confidence: _conf(_Field.category, e?.category),
                            suffix: const Icon(Icons.arrow_drop_down),
                            onTap: () => _choose<String>(
                              l10n.fieldCategory,
                              [(null, l10n.noneOption), ...categoryOptions],
                              _categoryId,
                              (v) => _categoryId = v,
                              _Field.category,
                            ),
                          ),
                        ),
                        Expanded(
                          child: _ChoiceField(
                            key: const Key('review-member'),
                            label: l10n.fieldPayer,
                            text: nameOf(memberOptions, _memberId),
                            suffix: const Icon(Icons.arrow_drop_down),
                            onTap: () => _choose<String>(
                              l10n.fieldPayer,
                              memberOptions,
                              _memberId,
                              (v) => _memberId = v,
                              _Field.member,
                            ),
                          ),
                        ),
                      ],
                    ),
                    _ChoiceField(
                      key: const Key('review-payment'),
                      label: l10n.fieldPayment,
                      text: nameOf(paymentOptions, _payment),
                      confidence: _conf(_Field.payment, e?.paymentMethod),
                      suffix: const Icon(Icons.arrow_drop_down),
                      onTap: () => _choose<String>(
                        l10n.fieldPayment,
                        paymentOptions,
                        _payment,
                        (v) => _payment = v,
                        _Field.payment,
                      ),
                    ),
                  ],
                ),
              ),
              if (item.lines.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.m),
                _LinesCard(
                  item: item,
                  showAll: _showAllLines,
                  onToggle: () =>
                      setState(() => _showAllLines = !_showAllLines),
                ),
              ],
              const SizedBox(height: AppSpacing.l),
              Center(
                child: TextButton.icon(
                  onPressed: _saving ? null : _delete,
                  style: TextButton.styleFrom(
                    foregroundColor: hk.textSecondary,
                  ),
                  icon: const Icon(Icons.delete_outline),
                  label: Text(l10n.reviewDelete),
                ),
              ),
            ],
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: hk.surface,
            border: Border(top: BorderSide(color: hk.outline)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error case final error?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          error,
                          style: AppTextStyles.body.copyWith(
                            color: hk.attentionText,
                          ),
                        ),
                      ),
                    ),
                  Row(
                    spacing: 10,
                    children: [
                      Expanded(
                        child: HkSecondaryButton(
                          label: l10n.reviewSkip,
                          onPressed: _saving ? null : widget.onDone,
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: HkPrimaryButton(
                          key: const Key('review-save'),
                          label: widget.remaining > 0
                              ? l10n.reviewSaveNext(widget.remaining)
                              : l10n.reviewSave,
                          onPressed: _saving ? null : _save,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _HeaderCard extends ConsumerWidget {
  const new({required this.item});

  final ReviewItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final hk = context.hk;
    final hasKey = ref.watch(aiSettingsProvider).value?.isReady ?? false;
    final file = item.imageFile;

    final (
      Color bg,
      Color fg,
      Widget icon,
      String label,
    ) = switch (item.aiState) {
      AiState.done => (
        hk.primarySoft,
        hk.primaryDark,
        Icon(Icons.auto_awesome, size: 14, color: hk.primaryDark),
        l10n.reviewAiDone,
      ),
      AiState.queued => (
        hk.primarySoft,
        hk.primaryDark,
        hasKey
            ? SizedBox.square(
                dimension: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: hk.primaryDark,
                ),
              )
            : Icon(Icons.key_outlined, size: 14, color: hk.primaryDark),
        hasKey ? l10n.reviewAiQueued : l10n.reviewAiWaitingKey,
      ),
      AiState.failed => (
        hk.attentionSoft,
        hk.attentionText,
        Icon(Icons.error_outline, size: 14, color: hk.attentionText),
        l10n.reviewAiFailed,
      ),
    };
    final unsure = item.unsureCount;

    return HkCard(
      padding: const EdgeInsets.all(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.m,
        children: [
          Semantics(
            button: true,
            label: l10n.reviewZoomHint,
            child: GestureDetector(
              onTap: file == null ? null : () => _zoom(context, ref, file),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 64,
                  height: 84,
                  child: file == null
                      ? ColoredBox(color: hk.divider)
                      : _PhotoThumb(file: file),
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      icon,
                      Text(
                        label,
                        style: AppTextStyles.label.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  l10n.docType(item.extraction?.docType),
                  style: AppTextStyles.rowTitle.copyWith(color: hk.textPrimary),
                ),
                Text(
                  switch (item.aiState) {
                    AiState.failed => l10n.aiError(item.aiError),
                    AiState.queued when !hasKey => l10n.captureNoKey,
                    AiState.done when unsure > 0 =>
                      '${l10n.reviewZoomHint} · ${l10n.reviewUnsure(unsure)}',
                    AiState.done =>
                      '${l10n.reviewZoomHint} · ${l10n.reviewAllSure}',
                    _ => l10n.reviewZoomHint,
                  },
                  style: AppTextStyles.caption.copyWith(
                    color: hk.textSecondary,
                  ),
                ),
                if (item.aiState == AiState.failed)
                  TextButton.icon(
                    key: const Key('review-retry'),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () async {
                      await ref
                          .read(captureRepositoryProvider)
                          .requeue(item.entryId);
                      await ref.read(analysisRunnerProvider).run();
                    },
                    icon: const Icon(Icons.refresh, size: 18),
                    label: Text(l10n.reviewRetry),
                  )
                else if (item.aiState == AiState.queued && !hasKey)
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => context.push(Routes.aiSettings),
                    child: Text(l10n.captureAddKey),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _zoom(BuildContext context, WidgetRef ref, String file) =>
      showDialog<void>(
        context: context,
        builder: (c) => Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  maxScale: 6,
                  child: _PhotoThumb(file: file, fit: BoxFit.contain),
                ),
              ),
              SafeArea(
                child: IconButton(
                  color: Colors.white,
                  tooltip: AppLocalizations.of(c).close,
                  onPressed: () => Navigator.pop(c),
                  icon: const Icon(Icons.close),
                ),
              ),
            ],
          ),
        ),
      );
}

/// Shows a stored capture by file name.
class _PhotoThumb extends ConsumerWidget {
  const new({required this.file, this.fit = BoxFit.cover});

  final String file;
  final BoxFit fit;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FutureBuilder<File>(
    future: ref.read(photoFilesProvider).file(file),
    builder: (context, snap) => snap.data == null
        ? const SizedBox.shrink()
        : Image.file(
            snap.data!,
            fit: fit,
            cacheWidth: fit == BoxFit.cover ? 192 : null,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
  );
}

class _LinesCard extends StatelessWidget {
  const new({
    required this.item,
    required this.showAll,
    required this.onToggle,
  });

  final ReviewItem item;
  final bool showAll;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final hk = context.hk;
    final lines = showAll ? item.lines : item.lines.take(3);
    final match = item.linesMatchTotal;
    return HkCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.reviewLines(item.lines.length),
                  style: AppTextStyles.heading.copyWith(fontSize: 15),
                ),
              ),
              if (item.lines.length > 3)
                TextButton(
                  onPressed: onToggle,
                  child: Text(
                    showAll ? l10n.reviewShowLess : l10n.reviewShowAll,
                  ),
                ),
            ],
          ),
          for (final l in lines)
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: hk.divider)),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.qty == null || l.qty == 1
                            ? l.name
                            : '${l.name} × ${_qty(l.qty!)}',
                        style: AppTextStyles.body.copyWith(
                          color: hk.textPrimary,
                        ),
                      ),
                    ),
                    if (l.total != null)
                      Text(
                        MoneyFormat.digits(l.total!),
                        style: AppTextStyles.body.copyWith(
                          color: hk.textPrimary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (match != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                spacing: 6,
                children: [
                  Icon(
                    match ? Icons.check_circle_outline : Icons.error_outline,
                    size: 16,
                    color: match ? hk.primaryDark : hk.attentionText,
                  ),
                  Expanded(
                    child: Text(
                      match
                          ? l10n.reviewLinesMatch
                          : l10n.reviewLinesMismatch(
                              MoneyFormat.vnd(item.lineSum!),
                            ),
                      style: AppTextStyles.caption.copyWith(
                        color: match ? hk.primaryDark : hk.attentionText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static String _qty(double q) => q == q.roundToDouble()
      ? q.toInt().toString()
      : q.toString().replaceAll('.', ',');
}

/// Read-only AI field (date, category, member, payment) that owns its
/// controller.
class _ChoiceField extends StatefulWidget {
  const new({
    required this.label,
    required this.text,
    required this.onTap,
    super.key,
    this.confidence,
    this.suffix,
  });

  final String label;
  final String text;
  final VoidCallback onTap;
  final double? confidence;
  final Widget? suffix;

  @override
  State<_ChoiceField> createState() => _ChoiceFieldState();
}

class _ChoiceFieldState extends State<_ChoiceField> {
  late final _controller = TextEditingController(text: widget.text);

  @override
  void didUpdateWidget(_ChoiceField old) {
    super.didUpdateWidget(old);
    if (_controller.text != widget.text) _controller.text = widget.text;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => HkAiField(
    label: widget.label,
    controller: _controller,
    readOnly: true,
    onTap: widget.onTap,
    confidence: widget.confidence,
    suffix: widget.suffix,
  );
}

class _StateMessage extends StatelessWidget {
  const new({required this.icon, required this.title, this.action});

  final IconData icon;
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.l,
          children: [
            Icon(icon, size: 48, color: hk.primary),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.heading.copyWith(color: hk.textPrimary),
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}

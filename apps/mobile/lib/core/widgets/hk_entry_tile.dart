import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/core/utils/money.dart';
import 'package:housekeeper/core/widgets/hk_money_text.dart';
import 'package:material_ui/material_ui.dart';

/// A ledger row (mockup 4): 40×40 category tile, title, subtitle
/// ("Ăn uống · Minh · giọng nói") and a signed amount.
class HkEntryTile extends StatelessWidget {
  const new({
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.isIncome,
    required this.tone,
    required this.initial,
    super.key,
    this.pending = false,
    this.showDivider = true,
    this.onTap,
  });

  final String title;

  /// Already-localised secondary line.
  final String subtitle;
  final Money amount;
  final bool isIncome;

  /// Category colour family; pending rows use the attention tone.
  final CategoryToneKey tone;

  /// Letter shown in the category tile (e.g. "Ă" for Ăn uống).
  final String initial;

  /// Pending review: subtitle in attention colour, tile in attention tone.
  final bool pending;
  final bool showDivider;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final t = pending
        ? CategoryTone(
            background: hk.attentionSoft,
            foreground: hk.attentionText,
          )
        : hk.tone(tone);

    final row = Container(
      constraints: const BoxConstraints(minHeight: 60),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: showDivider
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: hk.divider)),
            )
          : null,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: t.background,
              borderRadius: BorderRadius.circular(AppRadius.iconTile),
            ),
            child: ExcludeSemantics(
              child: Text(
                initial,
                style: AppTextStyles.rowTitle.copyWith(
                  fontWeight: FontWeight.w700,
                  color: t.foreground,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.rowTitle.copyWith(color: hk.textPrimary),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    color: pending ? hk.attentionText : hk.textSecondary,
                    fontWeight: pending ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.m),
          HkMoneyText(
            amount,
            kind: isIncome ? MoneyKind.income : MoneyKind.expense,
            format: MoneyStyle.signed,
          ),
        ],
      ),
    );

    if (onTap == null) return row;
    return InkWell(onTap: onTap, child: row);
  }
}

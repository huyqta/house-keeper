import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/core/utils/money.dart';
import 'package:material_ui/material_ui.dart';

enum MoneyKind { expense, income, neutral }

enum MoneyStyle {
  /// `1.286.000 ₫`
  currency,

  /// `−350.000` / `+16.000.000` (ledger rows).
  signed,
}

/// Displays an integer VND amount with Vietnamese grouping.
///
/// Income is shown in `income` green; expense/neutral use the text colour.
class HkMoneyText extends StatelessWidget {
  const new(
    this.amount, {
    super.key,
    this.kind = MoneyKind.neutral,
    this.format = MoneyStyle.currency,
    this.style,
    this.color,
  });

  final Money amount;
  final MoneyKind kind;
  final MoneyStyle format;
  final TextStyle? style;

  /// Overrides the kind-based colour (e.g. white on the summary card).
  final Color? color;

  String get text => switch (format) {
    MoneyStyle.currency => MoneyFormat.vnd(amount),
    MoneyStyle.signed => MoneyFormat.signed(
      amount,
      isIncome: kind == MoneyKind.income,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final resolved =
        color ?? (kind == MoneyKind.income ? hk.income : hk.textPrimary);
    return Text(
      text,
      maxLines: 1,
      softWrap: false,
      style: (style ?? AppTextStyles.rowTitle).copyWith(
        color: resolved,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

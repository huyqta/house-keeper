import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:material_ui/material_ui.dart';

/// Ledger filter chip (mockup 4). Selected = dark fill; [attention] = amber.
class HkFilterChip extends StatelessWidget {
  const new({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
    this.attention = false,
  });

  final String label;
  final bool selected;
  final bool attention;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final (bg, fg, border) = switch ((selected, attention)) {
      (true, _) => (hk.textPrimary, hk.surface, hk.textPrimary),
      (false, true) => (hk.attentionSoft, hk.textPrimary, hk.attentionBorder),
      (false, false) => (hk.surface, hk.textPrimary, hk.border),
    };
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: bg,
        shape: StadiumBorder(side: BorderSide(color: border)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.m,
                vertical: 6,
              ),
              child: Text(
                label,
                style: AppTextStyles.label.copyWith(fontSize: 13, color: fg),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

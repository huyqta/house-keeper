import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Amber banner with the number of entries waiting for review (mockup 1).
class HkPendingBanner extends StatelessWidget {
  const new({required this.count, required this.onTap, super.key});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      hint: l10n.pendingBannerSemantics,
      child: Material(
        color: hk.attentionSoft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.button),
          side: BorderSide(color: hk.attentionBannerBorder),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.button),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: hk.attention,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$count',
                    style: AppTextStyles.rowTitle.copyWith(
                      fontWeight: FontWeight.w700,
                      color: hk.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.pendingCount(count),
                        style: AppTextStyles.rowTitle.copyWith(
                          color: hk.textPrimary,
                        ),
                      ),
                      Text(
                        l10n.pendingSubtitle(count),
                        style: AppTextStyles.caption.copyWith(
                          color: hk.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, size: 20, color: hk.textPrimary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

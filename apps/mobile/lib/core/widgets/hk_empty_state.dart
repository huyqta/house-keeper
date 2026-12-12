import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:material_ui/material_ui.dart';

/// Screen title + centred message, used for empty states and screens that
/// are not implemented yet.
class HkEmptyState extends StatelessWidget {
  const new({required this.title, required this.message, super.key});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.l,
          AppSpacing.screen,
          0,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                style: AppTextStyles.title.copyWith(color: hk.textPrimary),
              ),
            ),
            Expanded(
              child: Center(
                child: Text(
                  message,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body.copyWith(color: hk.textSecondary),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

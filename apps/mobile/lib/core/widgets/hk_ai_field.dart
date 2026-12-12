import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Below this confidence an AI-filled field is highlighted (AI_GUIDE).
const kAiConfidenceThreshold = 0.8;

/// Labelled input pre-filled by AI (mockup 3, "Kiểm tra lại").
///
/// When [confidence] < 0.8 the field gets the attention background and
/// border plus the "AI chưa chắc chắn" label so the user checks it.
class HkAiField extends StatelessWidget {
  const new({
    required this.label,
    required this.controller,
    super.key,
    this.confidence,
    this.large = false,
    this.keyboardType,
    this.readOnly = false,
    this.onTap,
    this.suffix,
  });

  final String label;
  final TextEditingController controller;

  /// AI confidence 0–1; `null` when the value was typed by the user.
  final double? confidence;

  /// Large variant for the total amount (22/700, 52 px high).
  final bool large;
  final TextInputType? keyboardType;
  final bool readOnly;
  final VoidCallback? onTap;
  final Widget? suffix;

  bool get needsAttention =>
      confidence != null && confidence! < kAiConfidenceThreshold;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    final attention = needsAttention;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.input),
      borderSide: BorderSide(color: attention ? hk.attentionBorder : hk.border),
    );
    final textStyle = large
        ? AppTextStyles.input.copyWith(
            fontSize: 22,
            fontWeight: FontWeight.w700,
          )
        : AppTextStyles.input;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.label.copyWith(color: hk.textSecondary),
              ),
            ),
            if (attention)
              Text(
                l10n.aiUncertain,
                style: AppTextStyles.label.copyWith(
                  color: hk.attentionText,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        SizedBox(
          height: large ? AppSizes.primaryButtonHeight : AppSizes.inputHeight,
          child: TextField(
            controller: controller,
            readOnly: readOnly,
            onTap: onTap,
            keyboardType: keyboardType,
            style: textStyle.copyWith(color: hk.textPrimary),
            textAlignVertical: TextAlignVertical.center,
            expands: true,
            maxLines: null,
            decoration: InputDecoration(
              filled: true,
              fillColor: attention ? hk.attentionSoft : hk.surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.m,
              ),
              border: border,
              enabledBorder: border,
              focusedBorder: border.copyWith(
                borderSide: BorderSide(
                  color: attention ? hk.attentionText : hk.primary,
                  width: 1.5,
                ),
              ),
              suffixIcon: suffix,
              semanticCounterText: attention ? l10n.aiUncertain : null,
            ),
          ),
        ),
      ],
    );
  }
}

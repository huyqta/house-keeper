import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Renders loading / error (with "Thử lại") / data for an [AsyncValue].
class HkAsyncView<T> extends StatelessWidget {
  const new({required this.value, required this.data, super.key, this.onRetry});

  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    // Keep showing the previous data while a provider reloads (no flicker).
    if (value.hasValue) return data(value.requireValue);
    if (value.hasError) return HkErrorView(onRetry: onRetry);
    return const HkLoadingView();
  }
}

class HkLoadingView extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Semantics(
        label: AppLocalizations.of(context).loading,
        child: CircularProgressIndicator(color: context.hk.primary),
      ),
    );
  }
}

class HkErrorView extends StatelessWidget {
  const new({super.key, this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.errorGeneric,
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(color: hk.textSecondary),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.m),
              TextButton(onPressed: onRetry, child: Text(l10n.retry)),
            ],
          ],
        ),
      ),
    );
  }
}

/// White rounded card used across screens (radius 16).
class HkCard extends StatelessWidget {
  const new({
    required this.child,
    super.key,
    this.padding = const EdgeInsets.all(AppSpacing.l),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    // Material (not a decorated box) so ListTile/InkWell ripples show.
    return Material(
      color: context.hk.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Padding(
        padding: padding,
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }
}

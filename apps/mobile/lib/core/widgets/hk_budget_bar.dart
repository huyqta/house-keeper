import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Rounded progress bar (mockup 1). [progress] is clamped to 0–1.
class HkBudgetBar extends StatelessWidget {
  const new({
    required this.progress,
    super.key,
    this.height = 6,
    this.color,
    this.trackColor,
    this.semanticsLabel,
  });

  final double progress;
  final double height;
  final Color? color;
  final Color? trackColor;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final radius = BorderRadius.circular(height / 2);
    return Semantics(
      label: semanticsLabel,
      child: ClipRRect(
        borderRadius: radius,
        child: SizedBox(
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: trackColor ?? hk.divider),
              FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: progress.clamp(0, 1),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color ?? hk.primary,
                    borderRadius: radius,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

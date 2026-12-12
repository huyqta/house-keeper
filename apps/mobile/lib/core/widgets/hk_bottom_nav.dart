import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_spacing.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The four tabs in shell order.
enum HkTab { home, ledger, ask, more }

/// Bottom navigation: 4 tabs with a raised 60 px Capture button in the
/// middle; 84 px high (mockups 1, 4, 6).
class HkBottomNav extends StatelessWidget {
  const new({
    required this.current,
    required this.onTabSelected,
    required this.onCapture,
    super.key,
  });

  final HkTab current;
  final ValueChanged<HkTab> onTabSelected;
  final VoidCallback onCapture;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    Widget tab(HkTab t, IconData icon, IconData activeIcon, String label) =>
        _NavTab(
          icon: current == t ? activeIcon : icon,
          label: label,
          selected: current == t,
          onTap: () => onTabSelected(t),
        );

    return Container(
      height: AppSizes.bottomNavHeight + bottomInset,
      padding: EdgeInsets.only(top: 10, bottom: bottomInset),
      decoration: BoxDecoration(
        color: hk.surface,
        border: Border(top: BorderSide(color: hk.outline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          tab(
            HkTab.home,
            Icons.home_outlined,
            Icons.home_outlined,
            l10n.navHome,
          ),
          tab(
            HkTab.ledger,
            Icons.format_list_bulleted,
            Icons.format_list_bulleted,
            l10n.navLedger,
          ),
          _CaptureButton(label: l10n.navCapture, onTap: onCapture),
          tab(
            HkTab.ask,
            Icons.chat_bubble_outline,
            Icons.chat_bubble_outline,
            l10n.navAsk,
          ),
          tab(HkTab.more, Icons.more_horiz, Icons.more_horiz, l10n.navMore),
        ],
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const new({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final color = selected ? hk.primary : hk.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 32,
        child: SizedBox(
          width: 64,
          height: AppSizes.minTouch + 8,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 24, color: color),
              const SizedBox(height: AppSpacing.xs),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.tabLabel.copyWith(color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CaptureButton extends StatelessWidget {
  const new({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    return Transform.translate(
      offset: const Offset(0, -28),
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: DecoratedBox(
          // box-shadow: 0 6px 16px rgba(15,107,92,0.35) from the mockup.
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: hk.primary.withValues(alpha: 0.35),
                offset: const Offset(0, 6),
                blurRadius: 16,
              ),
            ],
          ),
          child: Material(
            color: hk.primary,
            shape: const CircleBorder(),
            child: InkWell(
              key: const Key('hk-capture-button'),
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox.square(
                dimension: AppSizes.captureButton,
                child: Icon(
                  Icons.photo_camera_outlined,
                  size: 28,
                  color: hk.surface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

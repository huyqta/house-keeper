import 'package:housekeeper/core/widgets/hk_empty_state.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class DashboardScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return HkEmptyState(title: l10n.navHome, message: l10n.comingSoon);
  }
}

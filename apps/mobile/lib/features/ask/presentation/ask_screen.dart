import 'package:housekeeper/core/widgets/hk_empty_state.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Hỏi AI – needs sign-in and the server (task #12).
class AskScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return HkEmptyState(title: l10n.navAsk, message: l10n.askOffline);
  }
}

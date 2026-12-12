import 'package:go_router/go_router.dart';
import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/theme/app_text_styles.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Full-screen capture (mockup 2). Camera/scanner arrive in task #8.
class CaptureScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final hk = context.hk;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: hk.cameraBg,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: IconButton(
                tooltip: l10n.close,
                onPressed: () => context.pop(),
                icon: Icon(Icons.close, color: hk.surface),
              ),
            ),
            Expanded(
              child: Center(
                child: Text(
                  l10n.captureTitle,
                  style: AppTextStyles.title.copyWith(color: hk.surface),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

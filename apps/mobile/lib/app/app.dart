import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:housekeeper/app/providers.dart';
import 'package:housekeeper/app/router.dart';
import 'package:housekeeper/core/theme/app_theme.dart';
import 'package:housekeeper/core/widgets/hk_async_view.dart';
import 'package:housekeeper/features/update/presentation/update_screen.dart';
import 'package:housekeeper/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// App localisation: Vietnamese only for the MVP.
const appLocale = Locale('vi');

/// App strings + Material/Widgets/Cupertino delegates for [appLocale].
final List<LocalizationsDelegate<Object?>> appLocalizationsDelegates = [
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

class HouseKeeperApp extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      locale: appLocale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      routerConfig: ref.watch(routerProvider),
      // Support system text scaling up to 1.3× (AI_GUIDE accessibility).
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: mq.textScaler.clamp(maxScaleFactor: 1.3),
          ),
          // Update check first, then local data and sign-in.
          child: LaunchUpdateGate(child: _HouseholdGate(child: child!)),
        );
      },
    );
  }
}

/// Waits for the local database, household and sign-in state before
/// showing any screen.
class _HouseholdGate extends ConsumerWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final household = ref.watch(currentHouseholdProvider);
    final auth = ref.watch(authStateProvider);
    if (household.hasError || auth.hasError) {
      return Material(
        child: HkErrorView(
          onRetry: () {
            ref
              ..invalidate(currentHouseholdProvider)
              ..invalidate(authStateProvider);
          },
        ),
      );
    }
    if (household.hasValue && auth.hasValue) return child;
    return const Material(child: HkLoadingView());
  }
}

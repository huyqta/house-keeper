import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:housekeeper/app/providers.dart';
import 'package:housekeeper/app/routes.dart';
import 'package:housekeeper/app/shell_scaffold.dart';
import 'package:housekeeper/features/ai_settings/presentation/ai_settings_screen.dart';
import 'package:housekeeper/features/ask/presentation/ask_screen.dart';
import 'package:housekeeper/features/auth/domain/auth.dart';
import 'package:housekeeper/features/auth/presentation/login_screen.dart';
import 'package:housekeeper/features/auth/presentation/register_screen.dart';
import 'package:housekeeper/features/capture/presentation/capture_screen.dart';
import 'package:housekeeper/features/capture/presentation/review_screen.dart';
import 'package:housekeeper/features/dashboard/presentation/dashboard_screen.dart';
import 'package:housekeeper/features/ledger/presentation/entry_form_screen.dart';
import 'package:housekeeper/features/ledger/presentation/ledger_screen.dart';
import 'package:housekeeper/features/settings/presentation/categories_screen.dart';
import 'package:housekeeper/features/settings/presentation/more_screen.dart';
import 'package:housekeeper/features/update/presentation/update_screen.dart';
import 'package:material_ui/material_ui.dart';

export 'package:housekeeper/app/routes.dart';

/// Where to send the user for [auth]; `null` keeps the current location.
/// Signed-out users only see the sign-in pages, signed-in users never do.
String? authRedirect(AuthState? auth, String location) {
  if (auth == null) return null; // still loading: the app shows a spinner
  final onAuthPage = location == Routes.login || location == Routes.register;
  if (auth.signedIn) return onAuthPage ? Routes.home : null;
  if (!auth.hasAccounts) {
    return location == Routes.register ? null : Routes.register;
  }
  return onAuthPage ? null : Routes.login;
}

/// [auth] reads the current sign-in state; [refresh] fires when it changes.
/// Without them (some tests) every route is open.
GoRouter createRouter({
  String initialLocation = Routes.home,
  AuthState? Function()? auth,
  Listenable? refresh,
}) {
  final rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

  // Full-screen pages open above the shell (no bottom navigation).
  GoRoute fullScreen(String path, Widget Function(GoRouterState) build) =>
      GoRoute(
        path: path,
        parentNavigatorKey: rootKey,
        pageBuilder: (_, state) => MaterialPage(
          key: state.pageKey,
          fullscreenDialog: true,
          child: build(state),
        ),
      );

  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: initialLocation,
    refreshListenable: refresh,
    redirect: auth == null
        ? null
        : (_, state) => authRedirect(auth(), state.matchedLocation),
    routes: [
      GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: Routes.register, builder: (_, _) => const RegisterScreen()),
      // Four tabs keep their own navigation stacks.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => ShellScaffold(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.home,
                builder: (_, _) => const DashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.ledger,
                builder: (_, _) => const LedgerScreen(),
                routes: [
                  GoRoute(
                    path: ':entryId',
                    parentNavigatorKey: rootKey,
                    builder: (_, state) => EntryFormScreen(
                      entryId: state.pathParameters['entryId'],
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.ask, builder: (_, _) => const AskScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.more,
                builder: (_, _) => const MoreScreen(),
                routes: [
                  GoRoute(
                    path: 'categories',
                    parentNavigatorKey: rootKey,
                    builder: (_, _) => const CategoriesScreen(),
                  ),
                  GoRoute(
                    path: 'ai',
                    parentNavigatorKey: rootKey,
                    builder: (_, _) => const AiSettingsScreen(),
                  ),
                  GoRoute(
                    path: 'update',
                    parentNavigatorKey: rootKey,
                    builder: (_, _) => const UpdateCheckScreen(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      fullScreen(Routes.newEntry, (_) => const EntryFormScreen()),
      fullScreen(Routes.capture, (_) => const CaptureScreen()),
      GoRoute(
        path: Routes.reviewPath,
        parentNavigatorKey: rootKey,
        builder: (_, state) => ReviewScreen(
          ids: [
            for (final id in (state.uri.queryParameters['ids'] ?? '').split(
              ',',
            ))
              if (id.isNotEmpty) id,
          ],
        ),
      ),
    ],
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  // A notifier (not ref.watch) so sign-in changes redirect without
  // rebuilding the router and losing its navigation state.
  final auth = ValueNotifier<AuthState?>(ref.read(authStateProvider).value);
  ref.listen(authStateProvider, (_, next) {
    if (next.value case final value?) auth.value = value;
  });
  final router = createRouter(auth: () => auth.value, refresh: auth);
  ref.onDispose(() {
    router.dispose();
    auth.dispose();
  });
  return router;
});

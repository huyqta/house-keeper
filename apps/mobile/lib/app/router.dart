import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:housekeeper/app/routes.dart';
import 'package:housekeeper/app/shell_scaffold.dart';
import 'package:housekeeper/features/ask/presentation/ask_screen.dart';
import 'package:housekeeper/features/dashboard/presentation/dashboard_screen.dart';
import 'package:housekeeper/features/ledger/presentation/entry_form_screen.dart';
import 'package:housekeeper/features/ledger/presentation/ledger_screen.dart';
import 'package:housekeeper/features/settings/presentation/categories_screen.dart';
import 'package:housekeeper/features/settings/presentation/more_screen.dart';
import 'package:material_ui/material_ui.dart';

export 'package:housekeeper/app/routes.dart';

GoRouter createRouter({String initialLocation = Routes.home}) {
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
    routes: [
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
                ],
              ),
            ],
          ),
        ],
      ),
      fullScreen(Routes.newEntry, (_) => const EntryFormScreen()),
    ],
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  final router = createRouter();
  ref.onDispose(router.dispose);
  return router;
});
